#!/usr/bin/env python3
"""Asserts on tools/monitor.py: coverage math, local collector end to end, kill + resume, graceful
stop, and a push race. Hermetic: a temp repo + local bare 'origin' + a fake truth_logger.py that
writes synthetic rows (every chunk also writes one shared row that must be merged only once).
  python tools/test_monitor.py        -> prints 'ok N tests', exits 1 on failure (~1-2 min)"""
import csv, importlib.util, io, os, shutil, signal, subprocess, sys, tempfile, time, traceback
from pathlib import Path

TOOLS = Path(__file__).resolve().parent
PY = sys.executable
FAKE_LOGGER = r'''
import argparse, os, sys, time
from pathlib import Path
sys.path.insert(0, str(Path(__file__).resolve().parent))
from arrivals_lib import COLUMNS
ap = argparse.ArgumentParser(); ap.add_argument("--duration", type=float, default=5); ap.add_argument("--out")
a = ap.parse_known_args()[0]
def row(trip, ep, veh="V1"):
    r = {c: "" for c in COLUMNS}
    r.update(epoch=str(ep), vehicle_id=veh, trip_id=trip, stop_id="A", stop_index="0", source="transition")
    return ",".join(r[c] for c in COLUMNS) + "\n"
out = Path(a.out); new = not out.exists()
with open(out, "a") as f:
    if new: f.write(",".join(COLUMNS) + "\n")
    f.write(row("SHARED", 1791400000))
end, k = time.time() + a.duration, 0
while time.time() < end:
    k += 1      # one bus per chunk, 400 s apart: the same bus at the same stop within 300 s is one arrival
    with open(out, "a") as f: f.write(row(f"T{os.getpid()}_{k}", 1791400000 + k * 400, f"V{os.getpid()}"))
    time.sleep(0.4)
'''


def sh(*args, cwd=None):
    r = subprocess.run(list(args), cwd=cwd, capture_output=True, text=True)
    assert r.returncode == 0, f"{args}: {r.stderr}"
    return r.stdout


def make_env():
    d = Path(tempfile.mkdtemp(prefix="sb-mon-"))
    bare, repo = d / "origin.git", d / "repo"
    sh("git", "init", "-q", "--bare", "-b", "main", str(bare))
    sh("git", "init", "-q", "-b", "main", str(repo))
    (repo / "tools").mkdir()
    for f in ("monitor.py", "merge_arrivals.py", "arrivals_lib.py"):
        shutil.copy(TOOLS / f, repo / "tools" / f)
    (repo / "tools" / "truth_logger.py").write_text(FAKE_LOGGER, encoding="utf-8")
    (repo / ".gitignore").write_text("data/monitor/\n__pycache__/\n", encoding="utf-8")
    for k, v in (("user.name", "t"), ("user.email", "t@t"), ("core.autocrlf", "false")):
        sh("git", "config", k, v, cwd=repo)
    sh("git", "add", "-A", cwd=repo)
    sh("git", "commit", "-qm", "init", cwd=repo)
    sh("git", "remote", "add", "origin", str(bare), cwd=repo)
    sh("git", "push", "-q", "origin", "main", cwd=repo)
    return d, bare, repo


def monitor(repo, *args, timeout=180):
    return subprocess.run([PY, str(repo / "tools" / "monitor.py"), *args, "--no-model", "--no-gate"] if args[0] in ("local", "resume")
                          else [PY, str(repo / "tools" / "monitor.py"), *args],
                          cwd=repo, capture_output=True, text=True, timeout=timeout)


def spawn(repo, *args):
    kw = {"creationflags": subprocess.CREATE_NEW_PROCESS_GROUP} if os.name == "nt" else {"start_new_session": True}
    return subprocess.Popen([PY, str(repo / "tools" / "monitor.py"), *args, "--no-model", "--no-gate"], cwd=repo,
                            stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL, **kw)


def hard_kill(p):
    if os.name == "nt":
        subprocess.run(["taskkill", "/PID", str(p.pid), "/T", "/F"], capture_output=True)
    else:
        os.killpg(p.pid, signal.SIGKILL)
    p.wait(timeout=30)


def trips_in(text):
    return [r["trip_id"] for r in csv.DictReader(io.StringIO(text))]


def remote_trips(bare):
    return trips_in(sh("git", "--git-dir", str(bare), "show", "data:data/ground_truth/arrivals.csv"))


def collected_trips(repo):
    out = set()
    for f in (repo / "data" / "monitor" / "merged").glob("run-*.csv"):
        out |= set(trips_in(f.read_text(encoding="utf-8")))
    return out


def wait_rows(repo, n, timeout=40):
    t = time.time() + timeout
    while time.time() < t:
        for f in (repo / "data" / "monitor" / "runs").glob("run-*.csv"):
            if f.read_text(encoding="utf-8").count("\n") > n:
                return True
        time.sleep(0.5)
    return False


def check_remote(bare, repo):
    got = remote_trips(bare)
    assert len(got) == len(set(got)), "duplicate rows on the data branch"
    assert got.count("SHARED") == 1, got.count("SHARED")
    want = collected_trips(repo)
    assert want and set(got) == want, (len(set(got)), len(want), want ^ set(got))
    assert not list((repo / "data" / "monitor" / "runs").glob("run-*.csv")), "unmerged run files left"


def load_monitor(repo):
    spec = importlib.util.spec_from_file_location("monitor_under_test", repo / "tools" / "monitor.py")
    m = importlib.util.module_from_spec(spec)
    spec.loader.exec_module(m)
    return m


def test_seed_falls_back_to_the_newest_archive_after_a_rotation():
    """Right after merge_arrivals rotated arrivals.csv to archive/, the data branch's arrivals.csv is only the header:
    the next chunk seeds from the newest archive file (collect.yml does the same)."""
    d, bare, repo = make_env()
    try:
        dd = d / "databranch"                       # build the data branch in its own repo, push it to the remote
        sh("git", "init", "-q", "-b", "data", str(dd))
        for k, v in (("user.name", "t"), ("user.email", "t@t"), ("core.autocrlf", "false")):
            sh("git", "config", k, v, cwd=dd)
        gt = dd / "data" / "ground_truth"
        (gt / "archive").mkdir(parents=True)
        sys.path.insert(0, str(TOOLS))
        from arrivals_lib import COLUMNS
        head = ",".join(COLUMNS) + "\n"
        line = lambda trip, ep: ",".join({"epoch": str(ep), "vehicle_id": "V1", "trip_id": trip, "stop_id": "A",
                                          "stop_index": "0", "source": "transition"}.get(c, "") for c in COLUMNS) + "\n"
        (gt / "arrivals.csv").write_text(head, encoding="utf-8")
        (gt / "archive" / "arrivals-20261101-0100.csv").write_text(head + line("OLD", 1000), encoding="utf-8")
        (gt / "archive" / "arrivals-20261201-0100.csv").write_text(head + line("NEWEST", 2000), encoding="utf-8")
        sh("git", "add", "-A", cwd=dd)
        sh("git", "commit", "-qm", "data", cwd=dd)
        sh("git", "push", "-q", str(bare), "data", cwd=dd)
        m = load_monitor(repo)
        ctx = m.Ctx(repo)
        ctx.seed.parent.mkdir(parents=True, exist_ok=True)
        m.refresh_seed(ctx)
        text = ctx.seed.read_text(encoding="utf-8")
        assert "NEWEST" in text and "OLD" not in text, text
    finally:
        shutil.rmtree(d, ignore_errors=True)


def test_tail_of_the_data_csv_uses_explicit_byte_ranges():
    """DC-023 (2026-11-06): raw.githubusercontent.com answers a suffix range ("bytes=-65536") with 501 Unsupported
    client range; status then showed "arrivals.csv 0.00 MB, 0 rows" and its 3-hour no-new-arrivals check was off."""
    import contextlib, urllib.error
    m = load_monitor(TOOLS.parent)
    data = ("epoch,ts\n" + "".join(f"{1793900000 + k},x{k:04d}\n" for k in range(5000))).encode()
    asked = []

    def cdn(url, headers=None, **kw):                  # GitHub's raw CDN as of Nov 2026
        rng = (headers or {}).get("Range", "")
        asked.append(rng)
        a, b = rng[6:].split("-")
        if not a:
            raise urllib.error.HTTPError(url, 501, "Unsupported client range", {}, None)
        a, b = int(a), min(int(b) if b else len(data) - 1, len(data) - 1)
        r = io.BytesIO(data[a:b + 1])
        r.headers = {"Content-Range": f"bytes {a}-{b}/{len(data)}"}
        return contextlib.closing(r)
    text, size, partial = m.fetch_tail("u", 1000, opener=cdn)
    assert size == len(data) and partial and len(text.encode()) == 1000, (size, partial, len(text))
    assert text.splitlines()[-1] == "1793904999,x4999" and all(not r.startswith("bytes=-") for r in asked), asked
    text, size, partial = m.fetch_tail("u", 10 ** 6, opener=cdn)          # small file: all of it, exact
    assert not partial and text.encode() == data

    def plain(url, headers=None, **kw):                # a server without range support sends the whole file
        r = io.BytesIO(data)
        r.headers = {}
        return contextlib.closing(r)
    text, size, partial = m.fetch_tail("u", 1000, opener=plain)
    assert not partial and size == len(data) and text.encode() == data


def test_status_counts_the_rotated_arrivals_parts():
    """After arrivals.csv's first rotation (Dec 8, DC-033) the live file holds only the newest rows: status names the
    archive parts too, from the data branch's archive/ listing (only arrivals-*.csv; an unreadable listing = none)."""
    m = load_monitor(TOOLS.parent)
    real = m.gh
    m.gh = lambda path, token=None: [{"name": "arrivals-20261208-1449.csv", "size": 40_000_000},
                                     {"name": "predictions-20261120-0536.csv", "size": 9}, {"name": "x.txt", "size": 1},
                                     {"name": "arrivals-20270201-0900.csv", "size": 2_000_000}]
    try:
        parts = m.archive_parts(None)
        assert parts == [("arrivals-20261208-1449.csv", 40_000_000), ("arrivals-20270201-0900.csv", 2_000_000)], parts
        m.gh = lambda path, token=None: (_ for _ in ()).throw(OSError("offline"))
        assert m.archive_parts(None) == []
    finally:
        m.gh = real
    assert m.parts_text(parts, 210) == " + 2 rotated parts (42.0 MB, ~200,000 rows)", m.parts_text(parts, 210)
    assert m.parts_text([("arrivals-1.csv", 21_000)], 210) == " + 1 rotated part (0.0 MB, ~100 rows)"
    assert m.parts_text([], 210) == ""


def test_status_names_the_weekly_posted_schedule_check():
    """The University's posted schedule page is checked every Monday (posted-check.yml): status says when and whether it
    matched; a failed check (the page changed) is a warning with what to do; a cancelled run is not a page change."""
    m = load_monitor(TOOLS.parent)
    now = m.epoch("2026-12-15T15:00:00Z")
    run = lambda c, at="2026-12-14T14:23:00Z", s="completed": {"status": s, "conclusion": c, "run_started_at": at,
                                                               "created_at": at, "html_url": "https://x/1"}
    line, issue = m.posted_check([run("success")], now)
    assert line.endswith("matched") and "2026-12-14" in line and issue is None, line
    line, issue = m.posted_check([run(None, s="in_progress"), run("failure")], now)
    assert line.endswith("CHANGED") and issue[0] == 1 and "data/posted_schedule.json" in issue[2] and "https://x/1" in issue[2], issue
    assert m.posted_check([run("cancelled")], now)[1] is None
    line, issue = m.posted_check([run("success", at="2026-12-01T14:23:00Z")], now)
    assert issue and issue[0] == 1 and "no check" in issue[1], issue
    assert m.posted_check([], now)[1] is None and m.posted_check(None, now)[0].startswith("posted    no check")


def test_coverage_math():
    m = load_monitor(TOOLS.parent)
    iso = lambda t: time.strftime("%Y-%m-%dT%H:%M:%SZ", time.gmtime(t))
    now = 1_800_000_000
    runs = [dict(run_started_at=iso(now - 600), created_at=iso(now - 600), updated_at=iso(now), status="in_progress", conclusion=None),
            dict(run_started_at=iso(now - 2400), created_at=iso(now - 2400), updated_at=iso(now - 2400 + 4300), status="completed", conclusion="success"),
            dict(run_started_at=iso(now - 7200), created_at=iso(now - 7200), updated_at=iso(now - 7100), status="completed", conclusion="failure")]
    start, frac, gaps = m.coverage(runs, now, complete=True)
    assert start == now - 7200, start
    assert abs(frac - 2400 / 7200) < 1e-6, frac          # only the last 40 min are covered
    assert gaps == [(now - 7200, now - 2400)], gaps
    start, frac, gaps = m.coverage(runs[:2], now, complete=False)
    assert start == now - 86400 and gaps[0][0] == now - 86400
    # a run parked behind another in its concurrency slot: created 2.5 h ago, logged 1.5 h to 20 min ago
    held = dict(run_started_at=iso(now - 9000), created_at=iso(now - 9000), updated_at=iso(now - 1000),
                status="completed", conclusion="success")
    assert m.parked(held, now) and not m.parked(runs[1], now) and not m.parked(runs[0], now)
    held["log_window"] = (now - 5400, now - 1200)
    start, frac, gaps = m.coverage([held], now, complete=True)
    assert abs(frac - 4200 / 9000) < 1e-6 and gaps == [(now - 9000, now - 5400), (now - 1200, now)], (frac, gaps)


def test_logging_holes_come_from_the_logging_windows():
    m = load_monitor(TOOLS.parent)
    T = 1_800_000_000
    # Nov 13, 2026 (DC-027 item 9): two runs logged side by side 4:16 to 5:26:46, the next began at 5:28:15
    logs = [(T, T + 4191), (T + 26, T + 4217), (T + 4306, T + 8506)]
    assert m.logging_holes(logs, [], T, T + 8506) == [(T + 4217, T + 4306, "runs")]
    # an idle run covers its stretch (no bus ran); the setup next to it is a hand-over, not a real gap
    idle = [(T + 8540, T + 20000)]
    assert m.logging_holes(logs, idle, T, T + 20000) == [(T + 4217, T + 4306, "runs"), (T + 8506, T + 8540, "hand-over")]
    assert m.logging_holes(logs, [(T - 900, T - 21)], T - 900, T + 8506)[0] == (T - 21, T, "hand-over")
    # a gap under min_s is no hole; the span's ends are 'edge'; a window inside another does not move the edge back
    assert m.logging_holes([(T, T + 100), (T + 115, T + 200)], [], T, T + 200) == []
    assert m.logging_holes([(T, T + 100)], [], T - 50, T + 300) == [(T - 50, T, "edge"), (T + 100, T + 300, "edge")]
    assert m.logging_holes([(T, T + 500), (T + 10, T + 100), (T + 530, T + 600)], [], T, T + 600) == [(T + 500, T + 530, "runs")]
    assert m.logging_holes([], [], T, T + 10) == []


def test_idle_runs_count_as_covered_and_are_never_parked():
    """2026-10-18: while no bus runs, one idle run (collect.yml mode sleep) watches the feed for up to 5 h 40 min."""
    m = load_monitor(TOOLS.parent)
    iso = lambda t: time.strftime("%Y-%m-%dT%H:%M:%SZ", time.gmtime(t))
    now = 1_800_000_000
    idle = dict(run_started_at=iso(now - 3 * 3600), created_at=iso(now - 3 * 3600), updated_at=iso(now), status="in_progress",
                conclusion=None, display_title="Collector idle: no buses running (checks the feed every 2 min)")
    coll = dict(run_started_at=iso(now - 4 * 3600), created_at=iso(now - 4 * 3600), updated_at=iso(now - 3 * 3600),
                status="completed", conclusion="success", display_title="Collect ground truth")
    auto = dict(coll, display_title="Collect ground truth (backstop: collect or idle)")
    assert m.idle_run(idle) and not m.idle_run(coll) and not m.idle_run(auto)
    assert m.auto_run(auto) and not m.auto_run(idle) and m.idle_run(dict(auto, idle=True))   # an auto run that idled
    assert not m.parked(idle, now)
    start, frac, gaps = m.coverage([idle, coll], now, complete=True)
    assert abs(frac - 1.0) < 1e-6 and not gaps, (frac, gaps)
    _, frac_c, _ = m.coverage([idle, coll], now, complete=True, idle=False)
    assert abs(frac_c - 0.25) < 1e-6, frac_c                 # collected 1 of the 4 h


def test_last_start_queued_run():
    """2026-10-14: the newest run was created 79 min ago but waited in its slot and began logging 12 min ago."""
    m = load_monitor(TOOLS.parent)
    iso = lambda t: time.strftime("%Y-%m-%dT%H:%M:%SZ", time.gmtime(t))
    now = 1_800_000_000
    mk = lambda c, st: dict(id=c, run_started_at=iso(now - c), created_at=iso(now - c), updated_at=iso(now), status=st, conclusion=None)
    queued, older = mk(79 * 60, "in_progress"), mk(101 * 60, "in_progress")
    calls = []
    def win(r):
        calls.append(r["id"])
        return {queued["id"]: (now - 12 * 60, now), older["id"]: (now - 52 * 60, now)}[r["id"]]
    assert m.last_start([queued, older], now, win) == now - 12 * 60
    assert queued["log_window"] == (now - 12 * 60, now) and calls == [queued["id"], older["id"]]
    # a fresh newest run needs no API call; a genuinely stalled chain still reads old
    fresh = mk(10 * 60, "in_progress")
    assert m.last_start([fresh, queued], now, lambda r: 1 / 0) == now - 600
    done = dict(mk(90 * 60, "completed"), conclusion="success")
    assert m.last_start([done], now, lambda r: 1 / 0) == now - 90 * 60
    assert m.last_start([mk(95 * 60, "in_progress")], now, lambda r: None) == now - 95 * 60


def test_first_merge_due_after_an_idle_pause():
    """2026-11-07: buses started at 4 PM after the Saturday-morning idle runs; at 4:11 PM the newest arrival was last
    night's because the stretch's first run (started 3:17 PM) merges only at its end. No warning until that merge is due;
    a chain that has collected for hours gets none of this grace."""
    m = load_monitor(TOOLS.parent)
    iso = lambda t: time.strftime("%Y-%m-%dT%H:%M:%SZ", time.gmtime(t))
    now = 1_800_000_000
    def run(start_min, end_min=None, idle=False):
        st = "in_progress" if end_min is None else "completed"
        return dict(run_started_at=iso(now - start_min * 60), created_at=iso(now - start_min * 60),
                    updated_at=iso(now - (end_min or 0) * 60), status=st, conclusion=None if end_min is None else "success",
                    display_title="Collector idle: no buses running" if idle else "Collect ground truth")
    sat = [run(14), run(54), run(73, 54, idle=True), run(170, 73, idle=True)]
    assert m.first_merge_due(sat, now) == now - 54 * 60 + m.RUN_S + 15 * 60
    assert m.first_merge_due(sat, now + 40 * 60) is None              # 94 min in: the merge is overdue, warn again
    steady = [run(10), run(50), run(90, 20), run(130, 60), run(170, 100), run(210, 140)]
    assert m.first_merge_due(steady, now) is None                      # collecting for 3.5 h
    gap = [run(20), run(60), run(300, 230)]                            # a 2.8-hour hole before the current stretch
    assert m.first_merge_due(gap, now) == now - 60 * 60 + m.RUN_S + 15 * 60
    assert m.first_merge_due([run(30, idle=True), run(200, 30)], now) is None   # only an idle run: no grace
    assert m.first_merge_due([], now) is None and m.first_merge_due(None, now) is None


def test_local_end_to_end():
    d, bare, repo = make_env()
    r = monitor(repo, "local", "--hours", "0.005", "--chunk-min", "0.1")
    assert r.returncode == 0, r.stdout + r.stderr
    st = load_monitor(repo).load_state(load_monitor(repo).Ctx(root=repo))
    assert st["chunks_started"] >= 3 and st["files_merged"] >= 3, st
    assert not (repo / "data" / "monitor" / "monitor.pid").exists()
    check_remote(bare, repo)
    r = monitor(repo, "local", "--hours", "0.002", "--chunk-min", "0.05")   # second session appends
    assert r.returncode == 0, r.stdout + r.stderr
    check_remote(bare, repo)
    log = sh("git", "--git-dir", str(bare), "log", "--format=%s", "data")
    assert "local monitor" in log


def test_kill_and_resume():
    d, bare, repo = make_env()
    p = spawn(repo, "local", "--chunk-min", "0.5")
    assert wait_rows(repo, 4), "logger never wrote rows"
    hard_kill(p)
    mon = repo / "data" / "monitor"
    assert (mon / "monitor.pid").exists() and list((mon / "runs").glob("run-*.csv"))
    r = monitor(repo, "status")
    assert "unmerged run file" in r.stdout, r.stdout
    r = monitor(repo, "resume", "--hours", "0.002", "--chunk-min", "0.05")
    assert r.returncode == 0, r.stdout + r.stderr
    assert "recovering: 1 unmerged" in r.stdout and "was interrupted" in r.stdout, r.stdout
    check_remote(bare, repo)


def test_graceful_stop():
    d, bare, repo = make_env()
    p = spawn(repo, "local", "--chunk-min", "0.5")
    assert wait_rows(repo, 3)
    r = monitor(repo, "stop", "--wait", "40")
    assert "cleanly" in r.stdout, r.stdout
    p.wait(timeout=30)
    check_remote(bare, repo)
    r = monitor(repo, "stop")
    assert "not running" in r.stdout


def test_already_running_is_noop():
    d, bare, repo = make_env()
    p = spawn(repo, "local", "--chunk-min", "0.5")
    try:
        assert wait_rows(repo, 1)
        r = monitor(repo, "local", "--hours", "0.001")
        assert "already running" in r.stdout, r.stdout
    finally:
        monitor(repo, "stop", "--wait", "40")
        p.wait(timeout=30)


def test_push_race_remerges():
    d, bare, repo = make_env()
    m = load_monitor(repo)
    ctx = m.Ctx(root=repo)
    for x in (ctx.dir, ctx.runs, ctx.merged):
        x.mkdir(parents=True, exist_ok=True)
    hdr = sh(PY, "-c", "import sys; sys.path.insert(0, r'%s'); from arrivals_lib import COLUMNS; print(','.join(COLUMNS))" % (repo / "tools")).strip()
    blank = lambda trip, ep: f"{ep}" + "," * 8 + f"{trip},V1,A" + "," * 5 + "0" + "," * 9 + "transition"
    assert len(blank("X", 1).split(",")) == len(hdr.split(","))
    first = ctx.runs / "run-1.csv"
    first.write_text(hdr + "\n" + blank("MINE0", 1791400000) + "\n", encoding="utf-8")
    ok, added, msg = m.publish(ctx, [first], model=False)
    assert ok and added == 1, msg
    other = d / "other"
    sh("git", "clone", "-q", "-b", "data", str(bare), str(other))
    mine = ctx.runs / "run-2.csv"
    mine.write_text(hdr + "\n" + blank("MINE1", 1791401000) + "\n", encoding="utf-8")
    real, calls = m._push, []

    def racing_push(c):
        if not calls:                                         # someone else pushes first
            f = other / "data" / "ground_truth" / "arrivals.csv"
            with open(f, "a", encoding="utf-8", newline="") as fh:
                fh.write(blank("THEIRS", 1791402000) + "\n")
            sh("git", "-c", "user.name=o", "-c", "user.email=o@o", "commit", "-qam", "theirs", cwd=other)
            sh("git", "push", "-q", "origin", "HEAD:data", cwd=other)
        calls.append(1)
        return real(c)

    m._push, real_sleep = racing_push, m.time.sleep
    m.time.sleep = lambda s: None                             # time is shared: restore it below
    try:
        ok, added, msg = m.publish(ctx, [mine], model=False)
    finally:
        m.time.sleep = real_sleep
    assert ok and len(calls) == 2 and "attempt 2" in msg, (ok, calls, msg)
    assert sorted(remote_trips(bare)) == ["MINE0", "MINE1", "THEIRS"], remote_trips(bare)


def test_a_run_github_keeps_queued_is_reported():
    """DC-028: on 2026-11-16 GitHub kept dispatched run 43919278638 'queued' 75 min (status listed it, no warning).
    A run parked behind its own slot is 'pending', not queued, and a run queued a few minutes is normal."""
    m = load_monitor(TOOLS.parent)
    iso = lambda t: time.strftime("%Y-%m-%dT%H:%M:%SZ", time.gmtime(t))
    now = 1_800_000_000
    mk = lambda i, ago, st: dict(id=i, created_at=iso(now - ago), run_started_at=iso(now - ago), status=st)
    runs = [mk(3, 31 * 60, "queued"), mk(2, 5 * 60, "queued"), mk(1, 60 * 60, "pending"), mk(0, 80 * 60, "in_progress")]
    got = m.stuck_queued(runs, now)
    assert [(r["id"], int(s)) for r, s in got] == [(3, 31 * 60)], got
    assert m.stuck_queued(runs, now, limit=40 * 60) == []
    # the run before it holds past its 70 min (collect_chain.py rule 7): its logging step still runs, so an old newest
    # start is not 'no run started' (DOWN) but a warning
    hold = dict(mk(9, 130 * 60, "in_progress"), log_window=(now - 129 * 60, now))
    done = dict(mk(10, 200 * 60, "in_progress"), log_window=(now - 199 * 60, now - 125 * 60))   # merging, not logging
    assert m.still_logging([runs[0], done, hold], now)["id"] == 9
    assert m.still_logging([runs[0], done], now) is None and m.still_logging([dict(hold, status="completed")], now) is None
    # status lists runs that held (logging step longer than 70 min + 2): run 9 held 59 min so far, run 10 74 min
    got = [(r["id"], int(s)) for r, s in m.held_runs([runs[0], done, hold, dict(mk(11, 99 * 60, "completed"),
                                                     log_window=(now - 98 * 60, now - 28 * 60 + 90))])]
    assert got == [(10, 4 * 60), (9, 59 * 60)], got                  # run 11: 71.5 min, within the slack


TESTS = [v for k, v in dict(globals()).items() if k.startswith("test_")]


def main():
    fails = 0
    for fn in TESTS:
        t0 = time.time()
        try:
            fn()
            print(f"pass {fn.__name__} ({time.time() - t0:.0f}s)")
        except Exception:
            fails += 1
            print("FAIL", fn.__name__)
            traceback.print_exc()
    print(f"{'ok' if not fails else 'FAILED'} {len(TESTS) - fails}/{len(TESTS)} tests")
    sys.exit(1 if fails else 0)


if __name__ == "__main__":
    main()
