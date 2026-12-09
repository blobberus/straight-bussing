#!/usr/bin/env python3
"""Health check and local fallback for the constant ground-truth collector. Runbook: monitoring.md.

  python tools/monitor.py status              # read-only; exit 0 HEALTHY, 1 DEGRADED, 2 DOWN
  python tools/monitor.py local [--hours H]   # also collect on this machine (0 = until stopped)
  python tools/monitor.py resume [--hours H]  # same, first merges what an interrupted session left
  python tools/monitor.py stop                # stop the local collector (graceful, then forced)
  python tools/monitor.py dispatch            # start a CI run now (GITHUB_TOKEN, or a logged-in gh CLI)

The local collector mirrors .github/workflows/collect.yml: overlapping truth_logger.py chunks seeded
from the data branch CSV, each merged with tools/merge_arrivals.py into a worktree of the 'data'
branch and pushed (re-merge + retry on races). Merging dedupes, so it is safe to run next to CI.
Files live in data/monitor/ (runs/ = not yet pushed, merged/ = pushed, state.json, monitor.log).
Stdlib only; Windows and Linux.
"""
import argparse, json, os, random, shutil, signal, subprocess, sys, time, urllib.error, urllib.request
from datetime import datetime, timezone
from pathlib import Path

try:                                             # when to collect (only while buses run); optional for status
    sys.path.insert(0, str(Path(__file__).resolve().parent))
    import service_gate as G
except Exception:
    G = None

REPO = os.environ.get("SB_REPO", "blobberus/straight-bussing")
WORKFLOW = "collect.yml"
CSV = "data/ground_truth/arrivals.csv"
PRED_CSV = "data/ground_truth/predictions.csv"   # Passio's prediction 1-30 min ahead per arrival (merge_predictions.py)
ALERTS_CSV = "data/ground_truth/alerts.csv"     # Passio's service alerts, one row per version (merge_alerts.py)
CHANGES_CSV = "data/ground_truth/bus_changes.csv"   # bus count changes per route (bus_changes.py merge)
PRED_SEED_S = 3600 + 600                        # reload prediction logs this recent into a new chunk (--pred-seed)
LOG_KEEP_S = 14 * 86400                         # local prediction logs + raw polls: long enough to archive a day CI missed
FEED = "https://passio3.com/chicago/passioTransit/gtfs/realtime/vehiclePositions.json"
RUN_S = 70 * 60                  # one CI run logs this long (collect.yml --duration 4200)
UA = "StraightBussing-monitor (student project)"
BRANCH = "monitor-data"          # local branch for the worktree; pushes go to <remote>/data


def github_token():
    """$GITHUB_TOKEN, else the logged-in gh CLI's token, else None (unauthenticated: 60 API calls/h, no dispatch)."""
    if os.environ.get("GITHUB_TOKEN"):
        return os.environ["GITHUB_TOKEN"]
    try:
        r = subprocess.run(["gh", "auth", "token"], capture_output=True, text=True, timeout=20)
        return (r.stdout.strip() or None) if r.returncode == 0 else None
    except (OSError, subprocess.SubprocessError):
        return None


class Ctx:
    def __init__(self, root=None, remote="origin"):
        self.root = Path(root or Path(__file__).resolve().parent.parent)
        self.remote = remote
        d = self.dir = self.root / "data" / "monitor"
        self.runs, self.merged, self.wt = d / "runs", d / "merged", d / "databranch"
        self.pid, self.state, self.log, self.seed, self.stop = (d / "monitor.pid", d / "state.json",
                                                               d / "monitor.log", d / "seed.csv", d / "STOP")
        self.predlog = d / "predlog"          # each chunk's Passio prediction updates; the next chunk reloads them
        self.raw = d / "raw"                  # each chunk's position polls (tools/archive_day.py --local)


def pred_partner(run_file):
    """runs/run-<stamp>.csv -> runs/pred-<stamp>.csv (the same chunk's predictions.csv rows)."""
    p = Path(run_file)
    return p.with_name("pred-" + p.name[len("run-"):]) if p.name.startswith("run-") else None


def alerts_partner(run_file):
    """runs/run-<stamp>.csv -> runs/alerts-<stamp>.csv (the same chunk's service alert versions)."""
    p = Path(run_file)
    return p.with_name("alerts-" + p.name[len("run-"):]) if p.name.startswith("run-") else None


def changes_partner(run_file):
    """runs/run-<stamp>.csv -> runs/changes-<stamp>.csv (the same chunk's bus count changes)."""
    p = Path(run_file)
    return p.with_name("changes-" + p.name[len("run-"):]) if p.name.startswith("run-") else None


# ---------------------------------------------------------------- helpers
def ts(t=None):
    return time.strftime("%Y-%m-%d %H:%M:%S", time.localtime(t or time.time()))


def epoch(iso):
    return datetime.fromisoformat(iso.replace("Z", "+00:00")).timestamp()


def age(s):
    s = int(max(0, s))
    return f"{s}s" if s < 120 else f"{s // 60} min" if s < 7200 else f"{s / 3600:.1f} h"


def http(url, token=None, method="GET", data=None, headers=None, timeout=20):
    h = {"User-Agent": UA, **(headers or {})}
    if token and "api.github.com" in url:
        h["Authorization"] = "Bearer " + token
    if "api.github.com" in url:
        h["Accept"] = "application/vnd.github+json"
    req = urllib.request.Request(url, data=data, method=method, headers=h)
    return urllib.request.urlopen(req, timeout=timeout)


def gh(path, token=None):
    with http("https://api.github.com" + path, token) as r:
        return json.loads(r.read().decode("utf-8"))


def git(ctx, *args, cwd=None, check=True):
    r = subprocess.run(["git", "-c", "core.autocrlf=false", *args], cwd=cwd or ctx.root,
                       capture_output=True, text=True, encoding="utf-8", errors="replace")
    if check and r.returncode:
        raise RuntimeError(f"git {' '.join(args)}: {(r.stderr or r.stdout).strip()[:300]}")
    return r


def alive(pid):
    if not pid or pid <= 0:
        return False
    if os.name == "nt":
        import ctypes
        k = ctypes.windll.kernel32
        h = k.OpenProcess(0x1000, False, int(pid))          # PROCESS_QUERY_LIMITED_INFORMATION
        if not h:
            return False
        code = ctypes.c_ulong()
        ok = k.GetExitCodeProcess(h, ctypes.byref(code))
        k.CloseHandle(h)
        return bool(ok) and code.value == 259                # STILL_ACTIVE
    try:
        os.kill(pid, 0)
    except ProcessLookupError:
        return False
    except PermissionError:
        return True
    try:                                    # Linux: a process that exited but was not reaped yet answers kill(0)
        with open(f"/proc/{int(pid)}/stat", encoding="utf-8") as f:
            return f.read().rsplit(")", 1)[1].split()[0] != "Z"
    except (OSError, IndexError):
        return True


def kill_tree(pid):
    if os.name == "nt":
        subprocess.run(["taskkill", "/PID", str(pid), "/T", "/F"], capture_output=True)
    else:
        try:
            os.kill(pid, signal.SIGKILL)
        except OSError:
            pass


def read_pid(ctx):
    try:
        return int(ctx.pid.read_text().split()[0])
    except (OSError, ValueError, IndexError):
        return 0


def load_state(ctx):
    try:
        return json.loads(ctx.state.read_text(encoding="utf-8"))
    except (OSError, ValueError):
        return {}


def save_state(ctx, st):
    tmp = ctx.state.with_suffix(".tmp")
    tmp.write_text(json.dumps(st, indent=1), encoding="utf-8")
    os.replace(tmp, ctx.state)


def has_rows(p, header="epoch,"):
    try:
        with open(p, encoding="utf-8", errors="replace") as f:
            return any(ln.strip() and not ln.startswith(header) for ln in f)
    except (OSError, TypeError):
        return False


def has_alerts(run_file):
    return has_rows(alerts_partner(run_file), "alert_id,")


# ---------------------------------------------------------------- status
def idle_run(r):
    """An idle run (collect.yml mode sleep, since 2026-10-18): no bus runs, it logs nothing and starts a collect
    run when buses report or a scheduled start is near. Its run-name says 'idle'; it may last 5 h 40 min. An auto
    run (cron backstop, manual: "collect or idle") that found no bus idles too: r["idle"] (auto_idle) says so."""
    return bool(r.get("idle")) or str(r.get("display_title") or r.get("displayTitle") or "").lower().startswith("collector idle")


def auto_run(r):
    """A run that decided at start whether to collect or idle (its name ends 'collect or idle')."""
    return "collect or idle" in str(r.get("display_title") or r.get("displayTitle") or "").lower()


def auto_idle(run_id, token):
    """True when an auto run went idle: its 'Idle until buses run' step ran (jobs API), else False."""
    try:
        for j in gh(f"/repos/{REPO}/actions/runs/{run_id}/jobs", token).get("jobs", []):
            for st in j.get("steps") or []:
                if str(st.get("name", "")).startswith("Idle until buses run") and st.get("started_at"):
                    return True
    except Exception:
        pass
    return False


def parked(r, now):
    """True when a run's timestamps can't be its logging window: it waited in its concurrency slot behind
    another run (GitHub reports run_started_at = creation time) or its job ran far longer than a normal run."""
    if idle_run(r):
        return False
    s = epoch(r.get("run_started_at") or r["created_at"])
    if r["status"] == "in_progress":
        return now - s > RUN_S + 600
    return r["status"] == "completed" and r["conclusion"] == "success" and epoch(r["updated_at"]) - s > RUN_S + 600


def stuck_queued(runs, now, limit=600):
    """[(run, seconds)] for runs GitHub has kept 'queued' (waiting for a runner, not 'pending' behind their own slot)
    longer than `limit`: on 2026-11-16 a dispatched run waited 75 min so (DC-028); the hold of collect_chain.py rule 7
    keeps the old run logging meanwhile."""
    return [(r, now - epoch(r["created_at"])) for r in runs
            if r.get("status") == "queued" and now - epoch(r["created_at"]) > limit]


def log_window(run_id, token, now):
    """(start, end) of the run's 'Log arrivals' step from the jobs API (end = now while it runs), or None."""
    try:
        for j in gh(f"/repos/{REPO}/actions/runs/{run_id}/jobs", token).get("jobs", []):
            for st in j.get("steps") or []:
                if str(st.get("name", "")).startswith("Log arrivals") and st.get("started_at"):
                    return epoch(st["started_at"]), epoch(st["completed_at"]) if st.get("completed_at") else now
    except Exception:
        pass
    return None


def step_windows(run_id, token, now):
    """{'log': (start, end) of the 'Log arrivals' step, 'idle': the same of 'Idle until buses run'} from the jobs API
    (end = now while it runs; None for a step that did not run), or None on an API error."""
    out = {"log": None, "idle": None}
    try:
        for j in gh(f"/repos/{REPO}/actions/runs/{run_id}/jobs", token).get("jobs", []):
            for st in j.get("steps") or []:
                name = str(st.get("name", ""))
                key = "log" if name.startswith("Log arrivals") else "idle" if name.startswith("Idle until buses run") else None
                if key and st.get("started_at") and st.get("conclusion") != "skipped":
                    out[key] = (epoch(st["started_at"]), epoch(st["completed_at"]) if st.get("completed_at") else now)
    except Exception:
        return None
    return out


def logging_holes(logs, idle, start, end, min_s=20):
    """[(from, to, kind)] of at least min_s in [start, end] with no run logging (logs: [(start, end)] of 'Log
    arrivals' steps) and no run idling (idle: the same; no bus ran, nothing to log). kind 'runs' = between two
    logging runs: a real gap; 'hand-over' = next to an idle run (a run's 20 to 50 s of setup while no bus runs);
    'edge' = at the start or end of the span. A run's job lasts longer than its logging (setup before, merge after),
    so only the logging windows show the seconds between two runs: DC-027 item 9, 49 to 148 s at seven morning starts
    that the job windows (and status's 2-min gap rule) never showed."""
    iv = sorted([(s, e, "log") for s, e in logs] + [(s, e, "idle") for s, e in idle])
    iv = [x for x in iv if x[1] > start and x[0] < end]
    holes, cur, prev = [], start, None
    for s, e, kind in iv:
        if s - cur >= min_s:
            holes.append((cur, s, "edge" if prev is None else "runs" if prev == kind == "log" else "hand-over"))
        if e >= cur:
            cur, prev = e, kind
    if end - cur >= min_s:
        holes.append((cur, end, "edge"))
    return holes


def holes(ctx, a):
    """Every stretch of the last --days with no run logging and no idle run (one jobs API call per run). Exit 1 if
    one lies between two logging runs (a real gap); hand-overs next to an idle run are listed, not counted."""
    token, now = github_token(), time.time()
    since = now - a.days * 86400
    runs, page = [], 1
    while page <= 20:
        rs = gh(f"/repos/{REPO}/actions/workflows/{WORKFLOW}/runs?per_page=100&page={page}", token)["workflow_runs"]
        runs += rs
        if not rs or epoch(rs[-1]["created_at"]) < since - 6 * 3600:
            break
        page += 1
    logs, idle, unread = [], [], 0
    for r in runs:
        if r["status"] not in ("in_progress", "completed") or r.get("conclusion") not in (None, "success"):
            continue
        if epoch(r.get("updated_at") or r["created_at"]) < since:
            continue
        w = step_windows(r["id"], token, now)
        if w is None:
            unread += 1
            continue
        logs += [w["log"]] if w["log"] else []
        idle += [w["idle"]] if w["idle"] else []
    found = logging_holes(logs, idle, since, now)
    real = [h for h in found if h[2] == "runs"]
    print(f"holes since {ts(since)[:16]}: {len(real)} between two logging runs, {len(found) - len(real)} at a hand-over "
          f"with an idle run or the span's edge (20 s or more with no run logging or idling; logging windows of "
          f"{len(logs)} runs, {len(idle)} idle; {unread} run(s) not readable)")
    for g0, g1, kind in found:
        print(f"  {time.strftime('%a %m-%d', time.localtime(g0))} {ts(g0)[11:19]} - {ts(g1)[11:19]} ({age(g1 - g0)}) {kind}")
    return 1 if real else 0


def last_start(runs, now, window_of):
    """Newest real logging start. A run that waited in its concurrency slot keeps its creation time as
    run_started_at, so on 2026-10-14 the newest run read 79 min old while it had started logging 12 min before
    (a false 'no run started'). When the newest start looks late (> 50 min), the in-progress runs' 'Log arrivals'
    steps decide (window_of(run) -> (start, end) or None; at most 4 API calls, only then). Sets r["log_window"]."""
    last = epoch(runs[0].get("run_started_at") or runs[0]["created_at"])
    if now - last <= 50 * 60:
        return last
    for r in [r for r in runs[:4] if r["status"] == "in_progress"]:
        w = r.get("log_window") or window_of(r)
        if w:
            r["log_window"] = w
            last = max(last, w[0])
    return last


def still_logging(runs, now, slack=120):
    """An in-progress run whose 'Log arrivals' step is running right now (r["log_window"] as last_start() set it: end =
    now while it runs), else None. A run that holds past its 70 min (collect_chain.py rule 7, DC-028) while GitHub keeps
    the next run queued is still collecting, so an old newest start then is a warning, not DOWN."""
    return next((r for r in runs if r.get("status") == "in_progress" and r.get("log_window")
                 and r["log_window"][1] >= now - slack), None)


def held_runs(runs, slack=120):
    """[(run, seconds past its 70 min)] for runs whose 'Log arrivals' step (r["log_window"]) ran longer than RUN_S +
    slack: they held (collect_chain.py rule 7) because no other run was running, which means GitHub kept the next run
    queued or a dispatch failed (DC-028). The data is whole; status prints them so a checkup sees the near miss."""
    return [(r, (w[1] - w[0]) - RUN_S) for r in runs if (w := r.get("log_window")) and w[1] - w[0] > RUN_S + slack]


def first_merge_due(runs, now):
    """When buses started again after an idle pause and the current stretch of collect runs has not merged yet: the
    time its first merge is due (its first run's start + RUN_S + 15 min), else None. Each run merges its rows only at
    its end, so for the first ~80 min of service the newest arrival is still last night's (2026-11-07: Saturday buses
    from 4 PM, the first run of the stretch started 3:17 PM and merged at 4:27 PM, and status said "no new arrivals
    merged for 3 h" at 4:11 PM). runs: newest first. A stretch ends going back at an idle run or a gap of 10 min."""
    since = None
    for r in runs or []:
        if idle_run(r):
            break
        s = epoch(r.get("run_started_at") or r["created_at"])
        e = epoch(r["updated_at"]) if r["status"] == "completed" else now
        if since is not None and e < since - 600:
            break
        since = s if since is None else min(since, s)
    if since is None or not any(not idle_run(r) and r["status"] in ("in_progress", "queued") for r in (runs or [])[:6]):
        return None
    due = since + RUN_S + 15 * 60
    return due if now < due else None


def coverage(runs, now, complete, window=86400, idle=True):
    """-> (window_start, fraction covered, [(gap_start, gap_end)]) from successful/in-progress runs.
    A run with r["log_window"] = (start, end) (from log_window(), set for parked runs) uses it as is.
    idle=True: idle runs count as covered (the chain was alive and no bus ran); False: collecting time only."""
    iv = []
    for r in runs:
        s = epoch(r.get("run_started_at") or r["created_at"])
        if idle_run(r):
            if idle and r["status"] == "in_progress":
                iv.append((s, now))
            elif idle and r["status"] == "completed" and r.get("conclusion") == "success":
                iv.append((s, epoch(r["updated_at"])))
            continue
        if r.get("log_window") and r["status"] in ("in_progress", "completed") and r.get("conclusion") in (None, "success"):
            iv.append(tuple(r["log_window"]))
            continue
        if r["status"] == "in_progress":
            e = min(now, s + RUN_S)
        elif r["status"] == "completed" and r["conclusion"] == "success":
            e = min(epoch(r["updated_at"]), s + RUN_S + 300)
        else:
            continue
        iv.append((s, e))
    start = now - window
    if runs and complete:                      # the whole history fits: start at the first run
        start = max(start, min(epoch(r.get("run_started_at") or r["created_at"]) for r in runs))
    covered, gaps, cur = 0.0, [], start
    for s, e in sorted(iv):
        s, e = max(s, start), min(e, now)
        if e <= cur:
            continue
        if s > cur:
            if s - cur > 120:
                gaps.append((cur, s))
            covered += e - s
        else:
            covered += e - cur
        cur = e
    if now - cur > 120:
        gaps.append((cur, now))
    span = now - start
    return start, (covered / span if span > 0 else 1.0), gaps


def fetch_tail(url, n=65536, opener=None):
    """The last n bytes of a file on raw.githubusercontent.com -> (text, size, partial). Explicit byte ranges only:
    since about Nov 5, 2026 the raw CDN answers a suffix range ("bytes=-65536") with 501 Unsupported client range
    (DC-023), so ask for byte 0 first (Content-Range carries the size), then for the tail. A server that ignores
    Range sends the whole file (partial False)."""
    opener = opener or http
    with opener(url, headers={"Range": "bytes=0-0"}) as r:
        cr, body = r.headers.get("Content-Range") or "", r.read()
    if "/" not in cr:                                  # no range support: that was the whole file
        return body.decode("utf-8", "replace"), len(body), False
    size = int(cr.rsplit("/", 1)[1])
    if size <= 1:
        return body.decode("utf-8", "replace"), size, False
    start = max(0, size - n)
    with opener(url, headers={"Range": f"bytes={start}-{size - 1}"}) as r:
        cr, body = r.headers.get("Content-Range") or "", r.read()
    return body.decode("utf-8", "replace"), size, bool(cr) and start > 0


def archive_parts(token):
    """arrivals.csv's rotated parts on the data branch (merge_arrivals.py --rotate-mb 40: archive/arrivals-<stamp>.csv,
    DC-033) -> [(name, size bytes)], oldest first; [] when there is none or the listing cannot be read."""
    try:
        items = gh(f"/repos/{REPO}/contents/{CSV.rsplit('/', 1)[0]}/archive?ref=data", token)
    except (urllib.error.URLError, OSError, ValueError):
        return []
    return sorted((x["name"], int(x.get("size") or 0)) for x in items if isinstance(x, dict)
                  and str(x.get("name", "")).startswith("arrivals-") and str(x.get("name", "")).endswith(".csv"))


def parts_text(parts, avg_row_bytes):
    """' + 1 rotated part (40.0 MB, ~186,000 rows)' for the status line (rows estimated from the live file's average row),
    '' without parts."""
    if not parts:
        return ""
    size = sum(s for _, s in parts)
    rows = int(size / max(1, avg_row_bytes))
    return f" + {len(parts)} rotated part{'s' if len(parts) > 1 else ''} ({size / 1e6:.1f} MB, ~{rows:,} rows)"


POSTED_CHECK = "posted-check.yml"


def posted_check(runs, now):
    """The weekly check of the University's posted schedule page (tools/check_posted.py, Mondays) -> (line, issue or
    None); runs = that workflow's runs, newest first. A failed check means the page changed: the app still shows the
    old posted schedule until data/posted_schedule.json is updated."""
    done = [r for r in runs or [] if r.get("status") == "completed"]
    if not done:
        return "posted    no check of the University's schedule page yet (posted-check.yml, Mondays)", None
    r = done[0]
    when = epoch(r.get("run_started_at") or r["created_at"])
    line = f"posted    University's schedule page checked {ts(when)[:10]} ({age(now - when)} ago): "
    if r.get("conclusion") == "failure":
        return (line + "CHANGED", (1, "the University's posted shuttle schedule changed (posted-check.yml)",
                f"read run {r['html_url']}'s summary, update data/posted_schedule.json (docs/POSTED-SCHEDULE.md), "
                "python tools/build_gtfs.py --posted, commit web/data"))
    if r.get("conclusion") != "success":
        return line + f"{r.get('conclusion') or 'unknown'} (not a page change)", None
    if now - when > 9 * 86400:
        return (line + "matched",
                (1, f"no check of the posted schedule page for {age(now - when)}", "Actions -> Posted schedule check -> Run workflow"))
    return line + "matched", None


def data_branch(token):
    """-> dict(commit_age, msg, size, rows, rows_exact, newest, parts, avg) or None if the branch is missing."""
    try:
        b = gh(f"/repos/{REPO}/branches/data", token)
    except urllib.error.HTTPError as e:
        if e.code == 404:
            return None
        raise
    c = b["commit"]["commit"]
    out = {"commit_age": time.time() - epoch(c["committer"]["date"]), "msg": c["message"].splitlines()[0]}
    try:
        body, size, partial = fetch_tail(f"https://raw.githubusercontent.com/{REPO}/data/{CSV}")
        lines = body.splitlines()
        exact = not partial
        if not exact:
            lines = lines[1:]
        rows = [ln for ln in lines if ln and not ln.startswith("epoch,")]
        eps = [int(ln.split(",", 1)[0]) for ln in rows if ln.split(",", 1)[0].isdigit()]
        avg = max(1, sum(len(ln) + 1 for ln in rows) / max(1, len(rows)))
        out.update(size=size, rows=len(rows) if exact else int(size / avg), rows_exact=exact,
                   newest=max(eps) if eps else None, avg=avg if rows else 210)
    except urllib.error.HTTPError as e:
        out.update(size=0, rows=0, rows_exact=True, newest=None, csv_error=f"http {e.code}")
    out["parts"] = archive_parts(token)   # after a rotation the live file holds only the newest rows (DC-033)
    return out


def status(ctx, a):
    token, now, issues = github_token(), time.time(), []   # issues: (level, reason, action)
    DISPATCH = "python tools/monitor.py dispatch (or Actions tab -> Collect ground truth -> Run workflow)"
    print(f"Straight Bussing collector status  {ts(now)}  ({REPO})")
    wf = runs = None
    try:
        wf = gh(f"/repos/{REPO}/actions/workflows/{WORKFLOW}", token)
        d = gh(f"/repos/{REPO}/actions/workflows/{WORKFLOW}/runs?per_page=100", token)
        runs, total = d["workflow_runs"], d["total_count"]
    except Exception as e:
        issues.append((1, f"GitHub API unavailable ({e})", "retry later or set GITHUB_TOKEN (rate limit is 60/h)"))
    if wf:
        print(f"workflow  {WORKFLOW}: {wf['state']}")
        if wf["state"] != "active":
            issues.append((2, f"workflow is {wf['state']}", "Actions tab -> Collect ground truth -> Enable workflow, then dispatch"))
    if runs is not None:
        if not runs:
            reg = max(epoch(wf["created_at"]), epoch(wf["updated_at"])) if wf else now
            lvl = 2 if now - reg > 3 * 3600 else 1
            print(f"runs      none yet (workflow registered {age(now - reg)} ago)")
            issues.append((lvl, "no scheduled run has fired yet", DISPATCH))
        else:
            last = last_start(runs, now, lambda r: log_window(r["id"], token, now))
            print(f"runs      {total} total, newest started {age(now - last)} ago")
            for r in runs[:a.n]:
                s = epoch(r.get("run_started_at") or r["created_at"])
                kind = "idle (no bus)" if idle_run(r) else r["event"]
                print(f"  {ts(s)[:16]}  {kind:<17} {r['status']:<11} {r['conclusion'] or '':<9} {r['html_url']}")
            idle_now = next((r for r in runs[:6] if idle_run(r) and r["status"] == "in_progress"
                             and now - epoch(r.get("run_started_at") or r["created_at"]) < 6 * 3600), None)
            collecting = [r for r in runs[:6] if not idle_run(r) and r["status"] == "in_progress"]
            if idle_now and not collecting:
                since = epoch(idle_now.get("run_started_at") or idle_now["created_at"])
                print(f"idle      no bus running: an idle run has been watching the feed since {ts(since)[11:16]} "
                      f"(it starts a collect run when buses report or a scheduled start is 45 min away)")
            elif now - last > 50 * 60 and (held := still_logging(runs[:4], now)) is not None:
                issues.append((1, f"no run started for {age(now - last)}, but run {held['id']} is still logging (held past "
                                  "its 70 min while the next run waits in GitHub's queue, DC-028)",
                               "nothing while it logs (at most 90 min past its 70); see the queued-run line; "
                               + DISPATCH + " only if no run is queued"))
            elif now - last > 2 * 3600:
                issues.append((2, f"no run started for {age(now - last)}", DISPATCH + "; if it keeps happening, take over locally"))
            elif now - last > 50 * 60:
                issues.append((1, f"no run started for {age(now - last)} (self-chained runs start about every 40 min)",
                               DISPATCH))
            done = [r for r in runs if r["status"] == "completed"]
            if len(done) >= 3 and all(r["conclusion"] == "failure" for r in done[:3]):
                issues.append((2, "the last 3 runs failed", "read the failing step log (see monitoring.md 'Runs failing')"))
            elif any(r["conclusion"] == "failure" and now - epoch(r["created_at"]) < 86400 for r in done):
                issues.append((1, "a run failed in the last 24 h", "read its log (monitoring.md 'Runs failing')"))
            for r, waited in stuck_queued(runs[:20], now):
                issues.append((1, f"run {r['id']} has waited {age(waited)} in GitHub's queue (created "
                                  f"{ts(epoch(r['created_at']))[11:16]})",
                               "nothing if a run is logging (the older run holds past its 70 min, DC-028); check "
                               "https://www.githubstatus.com; over 90 min: cancel it, then " + DISPATCH))
            for r in [r for r in runs if now - epoch(r["created_at"]) < 86400 + 2 * RUN_S and auto_run(r)][:16]:
                r["idle"] = auto_idle(r["id"], token)               # a few a day (the cron backstop); bounded API use
            for r in [r for r in runs if now - epoch(r["created_at"]) < 86400 + 2 * RUN_S and parked(r, now)
                      and not r.get("log_window")][:12]:
                r["log_window"] = log_window(r["id"], token, now)   # a few per day; bounded API use
            start, frac, gaps = coverage(runs, now, total <= len(runs))
            _, frac_c, _ = coverage(runs, now, total <= len(runs), idle=False)
            print(f"coverage  {frac:.0%} of the time since {ts(start)[:16]} (approx; successful + running runs: "
                  f"collecting {frac_c:.0%}, idle with no bus {max(0.0, frac - frac_c):.0%})")
            for g0, g1 in gaps[-5:]:
                print(f"  gap {ts(g0)[11:16]} - {ts(g1)[11:16]} ({age(g1 - g0)})")
            for r, past in held_runs(runs)[:5]:                      # near misses: GitHub queued the next run
                w = r["log_window"]
                print(f"held      run {r['id']} logged {ts(w[0])[11:16]} - {ts(w[1])[11:16]}, {age(past)} past its 70 min "
                      "(no other run was running: GitHub queued the next one or a dispatch failed; data whole, DC-028)")
            if now - start > 2 * 3600 and frac < 0.95:
                issues.append((1, f"coverage {frac:.0%} < 95%", "check failures/gaps above; consider python tools/monitor.py local"))
    vehicles = None
    try:
        with http(FEED + f"?_={int(now)}", timeout=15) as r:
            f = json.loads(r.read().decode("utf-8"))
        vehicles = len(f.get("entity", []))
        fa = now - (f.get("header", {}).get("timestamp") or now)
        print(f"feed      Passio: {vehicles} vehicles, feed {age(fa)} old")
        if G is not None:
            live = G.fresh_buses(f, now)
            v = G.decide(now, G.spans_around(G.load_json(G.SERVICE), now), None, True, live, G.route_names())
            print(f"plan      {'collect' if v.mode == 'collect' else 'idle'} now: {v.why} (tools/service_gate.py; one "
                  f"empty read proves nothing, Passio sends empty lists often)")
            idle_only = runs and any(idle_run(r) and r["status"] == "in_progress" for r in runs[:6]) and not any(
                not idle_run(r) and r["status"] in ("in_progress", "queued") for r in runs[:6])
            if live and idle_only:
                issues.append((1, f"{live} bus(es) reporting live but only an idle run is active",
                               "the idle run reads the feed every 2 min and starts a collect run; if this persists "
                               "10 min: " + DISPATCH))
    except Exception as e:
        print(f"feed      Passio unreachable: {e}")
        issues.append((1, "Passio feed unreachable (nothing to collect)", "wait; check https://passio3.com is up"))
    try:
        db = data_branch(token)
        if db is None:
            print("data      no 'data' branch yet (created by the first run that sees buses)")
            if runs and any(r["conclusion"] == "success" for r in runs) and vehicles:
                issues.append((1, "buses are running but no data branch exists", "read the last run's 'Merge' step log"))
        else:
            nw = f", newest arrival {ts(db['newest'])[:16]} ({age(now - db['newest'])} ago)" if db.get("newest") else ""
            csv_txt = (f"could not be read ({db['csv_error']}), so the 3-hour no-new-arrivals check is off" if db.get("csv_error")
                       else f"{db['size'] / 1e6:.2f} MB, {'' if db['rows_exact'] else '~'}{db['rows']:,} rows{nw}"
                       + parts_text(db.get("parts") or [], db.get("avg") or 210))
            print(f"data      last commit {age(db['commit_age'])} ago ({db['msg']}); arrivals.csv {csv_txt}")
            if vehicles and db.get("newest") and now - db["newest"] > 3 * 3600:
                due = first_merge_due(runs, now)
                if due:
                    print(f"          buses started after an idle pause; this stretch's first merge is due by {ts(due)[11:16]}")
                else:
                    issues.append((1, "buses are running but no new arrivals merged for 3 h", "read the last runs' logs"))
    except Exception as e:
        print(f"data      could not read the data branch: {e}")
    try:
        line, issue = posted_check(gh(f"/repos/{REPO}/actions/workflows/{POSTED_CHECK}/runs?per_page=5", token)["workflow_runs"], now)
        print(line)
        if issue:
            issues.append(issue)
    except Exception as e:
        print(f"posted    could not read the posted schedule checks: {e}")
    pid, st = read_pid(ctx), load_state(ctx)
    left = sorted(ctx.runs.glob("run-*.csv")) if ctx.runs.exists() else []
    if alive(pid):
        print(f"local     RUNNING pid {pid}; {st.get('files_merged', 0)} files merged, {st.get('rows_added', 0)} rows added, "
              f"last push {ts(st['last_publish'])[:16] if st.get('last_publish') else 'none yet'}"
              f"{'; last error: ' + st['last_error'] if st.get('last_error') else ''}")
    else:
        print(f"local     not running{'; ' + str(len(left)) + ' unmerged run file(s)' if left else ''}")
        if left:
            issues.append((1, f"{len(left)} local run file(s) were never pushed", "python tools/monitor.py resume --hours 0.01"))
    level = max([i[0] for i in issues], default=0)
    print(f"VERDICT   {['HEALTHY', 'DEGRADED', 'DOWN'][level]}")
    for lvl, why, act in sorted(issues, key=lambda i: -i[0]):
        print(f"  [{['ok', 'warn', 'DOWN'][lvl]}] {why}\n         -> {act}")
    if not issues:
        print("  nothing to do")
    return level


# ---------------------------------------------------------------- local collector
def log(ctx, msg):
    line = f"{ts()} {msg}"
    print(line, flush=True)
    with open(ctx.log, "a", encoding="utf-8") as f:
        f.write(line + "\n")


def remote_has_data(ctx):
    return git(ctx, "ls-remote", "--exit-code", "--heads", ctx.remote, "data", check=False).returncode == 0


def fetch_data(ctx):
    git(ctx, "fetch", "--no-tags", "-q", ctx.remote, f"+refs/heads/data:refs/remotes/{ctx.remote}/data")


def refresh_seed(ctx):
    """The data branch's arrivals.csv as the next chunk's seed. Right after merge_arrivals rotated it to archive/
    it holds only the header, so the newest archive file seeds instead (truth_logger reads only its tail): without
    rows the first chunks after a rotation would start with no recent visits (same rule as collect.yml)."""
    try:
        if remote_has_data(ctx):
            fetch_data(ctx)
            with open(ctx.seed, "wb") as f:
                subprocess.run(["git", "show", f"{ctx.remote}/data:{CSV}"], cwd=ctx.root, stdout=f,
                               stderr=subprocess.DEVNULL)
            if ctx.seed.read_bytes().count(b"\n") <= 1:
                names = subprocess.run(["git", "ls-tree", "--name-only", f"{ctx.remote}/data", "data/ground_truth/archive/"],
                                       cwd=ctx.root, capture_output=True, text=True).stdout.split()
                arch = sorted(n for n in names if Path(n).name.startswith("arrivals-") and n.endswith(".csv"))
                if arch:
                    with open(ctx.seed, "wb") as f:
                        subprocess.run(["git", "show", f"{ctx.remote}/data:{arch[-1]}"], cwd=ctx.root, stdout=f,
                                       stderr=subprocess.DEVNULL)
        elif not ctx.seed.exists():
            ctx.seed.write_text("", encoding="utf-8")
    except Exception as e:
        log(ctx, f"seed refresh failed (keeping the old seed): {e}")


def _rmtree(path):
    """shutil.rmtree that also clears Windows read-only flags (some PCs mark every folder read-only)."""
    def clear_and_retry(func, p, _exc):
        os.chmod(p, 0o700)
        func(p)
    shutil.rmtree(path, onerror=clear_and_retry)


def prepare_worktree(ctx):
    if ctx.wt.exists():
        git(ctx, "worktree", "remove", "--force", str(ctx.wt), check=False)
        if ctx.wt.exists():
            _rmtree(ctx.wt)
    meta = ctx.root / ".git" / "worktrees" / ctx.wt.name   # git can't prune it when it is read-only
    if meta.exists():
        _rmtree(meta)
    git(ctx, "worktree", "prune")
    git(ctx, "branch", "-D", BRANCH, check=False)
    if remote_has_data(ctx):
        fetch_data(ctx)
        git(ctx, "worktree", "add", "-f", "-B", BRANCH, str(ctx.wt), f"{ctx.remote}/data")
        return
    if git(ctx, "worktree", "add", "--orphan", "-b", BRANCH, str(ctx.wt), check=False).returncode:
        git(ctx, "worktree", "add", "--detach", str(ctx.wt))
        git(ctx, "checkout", "--orphan", BRANCH, cwd=ctx.wt)
        git(ctx, "rm", "-rfq", ".", cwd=ctx.wt, check=False)
    (ctx.wt / "README.md").write_text("# data branch\nAutomated ground-truth data. See docs/DATA.md on main.\n",
                                      encoding="utf-8")


def _push(ctx):
    """Push the worktree's commit to <remote>/data. Separate function so tests can inject a race."""
    return git(ctx, "push", "-q", ctx.remote, "HEAD:refs/heads/data", cwd=ctx.wt, check=False).returncode == 0


def guard_snapshot(ctx):
    """tools/check_merge.py's row counts of the freshly checked-out data branch (risk review 2026-11-01, DC-021: the same
    no-rows-lost guard as collect.yml), or None if the guard is unavailable."""
    try:
        sys.path.insert(0, str(ctx.root / "tools"))
        import check_merge
        return check_merge.snapshot(ctx.wt / "data" / "ground_truth")
    except Exception as e:
        log(ctx, f"no-rows-lost guard unavailable ({type(e).__name__}: {e}); pushing without it")
        return None


def guard_verify(ctx, before):
    """-> list of problems (empty = safe to push)."""
    if before is None:
        return []
    import check_merge
    return check_merge.verify(ctx.wt / "data" / "ground_truth", before)


def publish(ctx, files, model=True):
    """Merge run files into the data branch and push. -> (ok, rows_added, message). A chunk without arrivals still
    counts when it saw service alerts (they run overnight too); an alerts merge failure never stops the push."""
    files = [f for f in files if has_rows(f) or has_alerts(f)]
    if not files:
        return True, 0, "no rows"
    ident = [] if git(ctx, "config", "user.email", check=False).stdout.strip() else \
        ["-c", "user.name=straight-bussing-monitor", "-c", "user.email=monitor@localhost"]
    last = ""
    for attempt in range(1, 6):
        try:
            prepare_worktree(ctx)
            before = guard_snapshot(ctx)
            into, added = ctx.wt / CSV, 0
            mp = ctx.root / "tools" / "merge_predictions.py"
            for f in files:
                r = subprocess.run([sys.executable, str(ctx.root / "tools" / "merge_arrivals.py"), "--into", str(into),
                                    "--add", str(f), "--rotate-mb", "40"], capture_output=True, text=True, cwd=ctx.root)
                if r.returncode:
                    raise RuntimeError("merge_arrivals failed: " + (r.stderr or r.stdout)[-300:])
                for tok in r.stdout.split():
                    if tok.startswith("added="):
                        added += int(tok[6:])
                pf = pred_partner(f)
                if pf is not None and mp.exists() and has_rows(pf):
                    r = subprocess.run([sys.executable, str(mp), "--into", str(ctx.wt / PRED_CSV), "--add", str(pf),
                                        "--rotate-mb", "40"], capture_output=True, text=True, cwd=ctx.root)
                    if r.returncode:
                        raise RuntimeError("merge_predictions failed: " + (r.stderr or r.stdout)[-300:])
            ma, al = ctx.root / "tools" / "merge_alerts.py", [str(alerts_partner(f)) for f in files if has_alerts(f)]
            if ma.exists() and al:
                try:
                    r = subprocess.run([sys.executable, str(ma), "--into", str(ctx.wt / ALERTS_CSV), "--add", *al],
                                       capture_output=True, text=True, cwd=ctx.root, timeout=120)
                    if r.returncode:
                        log(ctx, "alerts merge failed (arrivals are still pushed): " + (r.stderr or r.stdout)[-300:])
                except Exception as e:
                    log(ctx, f"alerts merge failed (arrivals are still pushed): {e}")
            bc = ctx.root / "tools" / "bus_changes.py"
            ch = [str(changes_partner(f)) for f in files if has_rows(changes_partner(f), "route_id,")]
            if bc.exists() and (ch or (ctx.wt / CHANGES_CSV).exists()):
                try:                       # merge + classify with arrivals.csv; never stops the push (as collect.yml)
                    r = subprocess.run([sys.executable, str(bc), "merge", "--into", str(ctx.wt / CHANGES_CSV),
                                        "--add", *(ch or [str(ctx.wt / CHANGES_CSV)]), "--arrivals", str(into)],
                                       capture_output=True, text=True, cwd=ctx.root, timeout=180)
                    if r.returncode:
                        log(ctx, "bus changes merge failed (arrivals are still pushed): " + (r.stderr or r.stdout)[-300:])
                except Exception as e:
                    log(ctx, f"bus changes merge failed (arrivals are still pushed): {e}")
            rm = ctx.root / "tools" / "refresh_model.py"
            if model and rm.exists():
                subprocess.run([sys.executable, str(rm), "--data", str(into), "--out", str(ctx.wt / "web/data/learned.json")],
                               capture_output=True, cwd=ctx.root)
            lost = guard_verify(ctx, before)
            if lost:                        # never push a merge that loses rows; the run files stay for a retry
                return False, 0, "the no-rows-lost guard stopped the push: " + "; ".join(lost)[:300]
            git(ctx, "add", "-A", "data", cwd=ctx.wt)
            for extra in ("README.md", "web/data/learned.json"):
                if (ctx.wt / extra).exists():
                    git(ctx, "add", extra, cwd=ctx.wt)
            if git(ctx, "diff", "--cached", "--quiet", cwd=ctx.wt, check=False).returncode == 0:
                return True, 0, "nothing new (all duplicates)"
            git(ctx, *ident, "commit", "-qm", f"data: arrivals {datetime.now(timezone.utc):%Y-%m-%dT%H:%MZ} "
                f"(local monitor, {len(files)} file(s))", cwd=ctx.wt)
            if _push(ctx):
                return True, added, f"pushed +{added} rows (attempt {attempt})"
            last = f"push rejected (attempt {attempt})"
        except Exception as e:
            last = f"attempt {attempt}: {e}"
        log(ctx, last + "; re-merging on top of the remote")
        time.sleep(min(30, random.uniform(2, 6) * attempt))
    return False, 0, "gave up after 5 attempts: " + last


def publish_pending(ctx, st, active, model):
    busy = {str(p) for p in active}
    files = [f for f in sorted(ctx.runs.glob("run-*.csv")) if str(f) not in busy]
    if not files:
        return
    ok, added, msg = publish(ctx, files, model)
    log(ctx, f"publish {len(files)} file(s): {msg}")
    if ok:
        for f in files:
            os.replace(f, ctx.merged / f.name)
            for pf in (pred_partner(f), alerts_partner(f), changes_partner(f)):
                if pf is not None and pf.exists():
                    os.replace(pf, ctx.merged / pf.name)
        st["files_merged"] = st.get("files_merged", 0) + len(files)
        st["rows_added"] = st.get("rows_added", 0) + added
        st["last_publish"], st["last_error"] = time.time(), ""
    else:
        st["last_error"] = msg
    for old in [*ctx.merged.glob("run-*.csv"), *ctx.merged.glob("pred-*.csv"), *ctx.merged.glob("alerts-*.csv"),
                *ctx.merged.glob("changes-*.csv")]:
        if time.time() - old.stat().st_mtime > 7 * 86400:
            old.unlink(missing_ok=True)
    for d in (ctx.predlog, ctx.raw):
        for old in d.glob("*.jsonl") if d.exists() else ():
            if time.time() - old.stat().st_mtime > LOG_KEEP_S:
                old.unlink(missing_ok=True)
    save_state(ctx, st)


def lock(ctx):
    for _ in range(2):
        try:
            fd = os.open(ctx.pid, os.O_CREAT | os.O_EXCL | os.O_WRONLY)
            os.write(fd, f"{os.getpid()} {ts()}\n".encode())
            os.close(fd)
            return True
        except FileExistsError:
            if alive(read_pid(ctx)):
                return False
            ctx.pid.unlink(missing_ok=True)                   # stale: previous session died
    return False


def local(ctx, a, resume=False):
    for d in (ctx.dir, ctx.runs, ctx.merged, ctx.predlog, ctx.raw):
        d.mkdir(parents=True, exist_ok=True)
    if not lock(ctx):
        print(f"already running (pid {read_pid(ctx)}); nothing to do")
        return 0
    stopping = []
    for sig in ("SIGINT", "SIGTERM", "SIGBREAK"):
        if hasattr(signal, sig):
            signal.signal(getattr(signal, sig), lambda *_: stopping.append(1))
    ctx.stop.unlink(missing_ok=True)
    st = load_state(ctx)
    prev = st.get("stopped_at"), st.get("pid")
    st.update(pid=os.getpid(), started=time.time(), stopped_at=None, hours=a.hours, chunk_min=a.chunk_min)
    save_state(ctx, st)
    left = sorted(ctx.runs.glob("run-*.csv"))
    clean = prev[0] is not None or not prev[1]
    log(ctx, f"local collector start (pid {os.getpid()}, remote {ctx.remote}, chunks {a.chunk_min} min, "
             f"{'until stopped' if a.hours <= 0 else str(a.hours) + ' h'})")
    if resume or left:
        log(ctx, f"recovering: {len(left)} unmerged run file(s) "
                 f"({', '.join(f.name for f in left) or 'none'}); last session "
                 f"{'ended cleanly' if clean else 'was interrupted'}; totals so far {st.get('files_merged', 0)} files, "
                 f"{st.get('rows_added', 0)} rows")
    publish_pending(ctx, st, [], not a.no_model)
    D = a.chunk_min * 60
    overlap = min(120.0, max(D * 0.1, 1.5 * a.interval), D / 2)   # truth_logger stops up to one poll early
    end = time.time() + a.hours * 3600 if a.hours > 0 else None
    active, next_start, beat = [], time.time(), 0
    gate = G is not None and not a.no_gate        # only while buses run: same rule as CI (collect.yml)
    idle_why = None
    try:
        while True:
            now = time.time()
            if ctx.stop.exists():
                stopping.append(1)
            if gate and not stopping and now >= next_start and (end is None or now < end - 2):
                ok, buses = G.probe()
                v = G.decide(now, G.spans_around(G.load_json(G.SERVICE), now), None, ok, buses, G.route_names())
                if v.mode == "sleep":
                    if idle_why is None:
                        log(ctx, f"idle (not collecting): {v.why}; checking the feed every 2 min")
                    idle_why, next_start = v.why, now + 120
                elif idle_why is not None:
                    log(ctx, f"collecting again: {v.why}")
                    idle_why = None
            if not stopping and now >= next_start and (end is None or now < end - 2):
                dur = D if end is None else min(D, end - now)
                path = ctx.runs / f"run-{datetime.now():%Y%m%d-%H%M%S}.csv"
                refresh_seed(ctx)
                # chunks are 30 min with a short overlap: each new logger reloads the last hour of Passio's
                # prediction updates (the older chunks' logs), so 30-min-ahead predictions are never cut off
                seeds = [str(f) for f in sorted(ctx.predlog.glob("*.jsonl")) if now - f.stat().st_mtime < PRED_SEED_S]
                logf = open(ctx.dir / "logger.log", "ab")
                p = subprocess.Popen([sys.executable, str(ctx.root / "tools" / "truth_logger.py"), "--duration",
                                      f"{dur:.0f}", "--seed", str(ctx.seed), "--out", str(path),
                                      "--interval", str(a.interval), "--pred-out", str(pred_partner(path)),
                                      "--pred-log", str(ctx.predlog / (path.stem + ".jsonl")),
                                      "--raw-out", str(ctx.raw / (path.stem + ".jsonl")),
                                      "--alerts-out", str(alerts_partner(path)),
                                      "--changes-out", str(changes_partner(path)),
                                      *([] if a.no_gate else ["--stop-when-idle"]), "--pred-seed", *seeds],
                                     cwd=ctx.root, stdout=logf, stderr=subprocess.STDOUT)
                logf.close()
                active.append((p, path))
                next_start = now + max(1.0, dur - overlap)
                st["chunks_started"] = st.get("chunks_started", 0) + 1
                log(ctx, f"chunk {st['chunks_started']} started: {path.name} for {dur:.0f} s (logger pid {p.pid})")
            if stopping:
                for p, _ in active:
                    p.terminate()
                    p.wait(timeout=30)
            if any(p.poll() is not None for p, _ in active):
                active = [x for x in active if x[0].poll() is None]
                publish_pending(ctx, st, [x[1] for x in active], not a.no_model)
            if not active and (stopping or (end is not None and time.time() >= end - 2)):
                break
            if now - beat > 60:
                st["heartbeat"], st["active"], beat = now, [[x[0].pid, x[1].name] for x in active], now
                save_state(ctx, st)
            time.sleep(min(5.0, max(0.5, D / 8)))
        publish_pending(ctx, st, [], not a.no_model)
    finally:
        for p, _ in active:
            if p.poll() is None:
                p.kill()
        st.update(stopped_at=time.time(), active=[])
        save_state(ctx, st)
        ctx.pid.unlink(missing_ok=True)
        ctx.stop.unlink(missing_ok=True)
        log(ctx, f"local collector stopped; totals {st.get('files_merged', 0)} files, {st.get('rows_added', 0)} rows; "
                 f"unmerged left: {len(list(ctx.runs.glob('run-*.csv')))}")
    return 0


def stop(ctx, a):
    pid = read_pid(ctx)
    if not alive(pid):
        print("local collector is not running" + (" (removed a stale pid file)" if ctx.pid.exists() else ""))
        ctx.pid.unlink(missing_ok=True)
        return 0
    ctx.stop.write_text(ts(), encoding="utf-8")
    t_end = time.time() + a.wait
    while time.time() < t_end and alive(pid):
        time.sleep(1)
    if alive(pid):
        kill_tree(pid)
        for cp, _ in load_state(ctx).get("active") or []:
            if alive(cp):
                kill_tree(cp)
        ctx.pid.unlink(missing_ok=True)
        print(f"forced stop of pid {pid}; unmerged files stay in data/monitor/runs/ for 'resume'")
    else:
        print(f"stopped pid {pid} cleanly")
    return 0


def dispatch(ctx, a):
    token = github_token()
    steps = (f"Manual: open https://github.com/{REPO}/actions/workflows/{WORKFLOW} -> 'Run workflow' -> "
             "branch main -> Run workflow.")
    if not token:
        print("GITHUB_TOKEN not set and gh CLI not logged in. " + steps)
        return 1
    try:
        with http(f"https://api.github.com/repos/{REPO}/actions/workflows/{WORKFLOW}/dispatches", token, "POST",
                  json.dumps({"ref": "main"}).encode(), {"Content-Type": "application/json"}) as r:
            print(f"dispatched ({r.status}); check with: python tools/monitor.py status")
            return 0
    except Exception as e:
        print(f"dispatch failed: {e}. {steps}")
        return 1


def main():
    ap = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    ap.add_argument("cmd", choices=["status", "local", "resume", "stop", "dispatch", "holes"])
    ap.add_argument("--hours", type=float, default=0, help="local/resume: run this long (0 = until stopped)")
    ap.add_argument("--chunk-min", type=float, default=30, help="local: minutes per logger chunk")
    ap.add_argument("--interval", type=float, default=10, help="local: seconds between polls")
    ap.add_argument("--remote", default="origin", help="git remote holding the data branch")
    ap.add_argument("--no-model", action="store_true", help="local: skip refresh_model.py")
    ap.add_argument("--no-gate", action="store_true",
                    help="local: collect all the time (default: only while buses run, tools/service_gate.py)")
    ap.add_argument("-n", type=int, default=8, help="status: runs to list")
    ap.add_argument("--wait", type=float, default=90, help="stop: seconds to wait before forcing")
    ap.add_argument("--days", type=float, default=2, help="holes: how far back (one API call per run)")
    a = ap.parse_args()
    ctx = Ctx(remote=a.remote)
    if a.cmd == "status":
        return status(ctx, a)
    if a.cmd == "holes":
        return holes(ctx, a)
    if a.cmd in ("local", "resume"):
        return local(ctx, a, resume=a.cmd == "resume")
    return {"stop": stop, "dispatch": dispatch}[a.cmd](ctx, a)


if __name__ == "__main__":
    sys.exit(main())
