#!/usr/bin/env python3
"""Self-chaining for .github/workflows/collect.yml. GitHub drops most scheduled runs (about 4 of 48 a day
fired on 2026-10-09), so each run starts its own successor; the :07/:37 cron stays as a backstop.

  python tools/collect_chain.py watch --slot a --state "$RUNNER_TEMP/chain.json"   # background, at job start
  python tools/collect_chain.py wait --state "$RUNNER_TEMP/chain.json"             # last step of the job

`watch` sleeps --after seconds (40 min), then runs `gh workflow run collect.yml --ref main -f slot=<other>`,
so a 70-min run overlaps its successor by ~30 min and never more than 2 runs exist. Why it can't explode:
  1. collect.yml runs in one of two concurrency groups (slot a / b, cancel-in-progress: false). GitHub never
     runs two runs of one group at once, so at most 2 collect runs execute, whatever started them.
  2. A run dispatches at most once, and only while it is the ONLY queued / in-progress collect run (runs
     parked by a concurrency group are 'pending' and don't count, nor does a run still 'queued' GHOST_S = 3 h after it
     was created, which GitHub left behind: DC-032). Each run adds at most one run, no
     sooner than 40 min after it started: a chain, never a tree.
  3. If a newer run is active, that run leads the chain; this one only keeps watching in case it vanishes.
  4. Any GitHub API error means "don't dispatch". Gives up --until seconds (85 min) after it started.
     A dispatch call that fails is tried again up to DISPATCH_TRIES times, 1, 2, 4, then 5 min apart, with the
     run list read again before each try (GitHub's API answered 500 / 502 for minutes on 2026-11-05 and three
     tries one minute apart all failed: a 2-hour gap, docs/DATA-COLLECTION-LOG.md DC-023).
     A dispatch that went through is then followed in the run list (state 'confirming', up to CONFIRM_S) until the
     new run's job starts: a new run that GitHub ends without running it (conclusion startup_failure, or failure
     with no job: the data repo's sync chain stopped 2 h 35 min on 2026-11-09 and 5 h 12 min on 2026-11-11 so,
     DC-025 / DC-027) counts as a failed try and is dispatched again, after the same back-off and the same run-list
     check. Not seen starting within CONFIRM_S = done as before.
  5. A cron backstop (mode auto) that would collect next to a collect run whose job started less than LOCKSTEP_S
     ago stands down (mode none): two runs that start together end together, and their successor can start only
     after them, which left 49 to 148 s without a logger at seven morning starts since Oct 28 (DC-027 item 9). Next to
     another backstop that started that recently, the later of the two stands down (98 s on Nov 28, DC-032).
  6. Kill switches: repo variable COLLECT_CHAIN=off (runs that start afterwards never dispatch), or
     disable the workflow in the Actions tab (checked before every dispatch; the keepalive step respects it).
  7. Hold (`watch --hold-after`, DC-028): from 65 min on the watcher asks every minute whether another collect.yml run's
     job has been running for HOLD_MARGIN_S; if none has (the run it started is still queued, a dispatch failed, or
     the API answers errors: when unsure, collect), it sets "hold" in its state file, and the logger (truth_logger.py
     --hold-file) keeps polling past its 70 min while the hold is set, at most --hold-max (90 min: a dispatch as late
     as 85 min in, then 75 min in GitHub's queue).
     On 2026-11-16 GitHub kept a dispatched run queued 75 min and nothing logged 12:02 to 12:47 PM. Any other RUNNING
     run releases the hold, not only one that logs: a collect run logs within seconds of its start, and an idle run
     (a cron backstop that found no bus) waits for this older run to end before it starts a collect run (rule 3), so
     holding next to it would deadlock the two until the idle run gave up (the week simulation found it). The hold
     never dispatches anything, so rules 1 to 3 are unchanged.
`wait` keeps the job alive while the watcher still has a duty (state 'sleeping' or 'leader'), then prints the
outcome and a ::warning:: if the chain did not continue. Stdlib + the gh CLI (GH_TOKEN). Tests: test_chain.py.

Only while buses run (since 2026-10-18; the rule is tools/service_gate.py): every run is a collect run or an
idle run (input mode = collect / sleep; auto = decide at start, the cron backstop and manual runs).
  python tools/collect_chain.py gate --mode auto --slot a     # first step: collect, or hand over to an idle run
  python tools/collect_chain.py sleep --slot b                 # the idle run itself (foreground, up to 5 h 40 min)
A collect run's logger stops once no bus has run for 30 min (truth_logger.py --stop-when-idle); its watcher
then starts the next run at once, and the next run is an idle run whenever service_gate says so (`watch --live`).
An idle run logs nothing: every 2 min it reads the vehicle feed (up to 3 tries), every 10 min the service
alerts, and it starts a collect run as soon as a bus reports, an alert changes, or a scheduled route start is
45 min away; at 5 h 40 min it hands over to the next idle run. The same rules 1 to 5 apply to it.
"""
import argparse, json, os, subprocess, sys, time
from datetime import datetime, timezone
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent))
import service_gate as G

WORKFLOW = "collect.yml"
MODES = ("collect", "sleep")
ACTIVE = {"queued", "in_progress", "requested", "waiting"}   # 'pending' = parked behind its slot's running run
WAITING = {"sleeping", "leader", "confirming"}                # states in which the job must stay alive
DISPATCH_TRIES = 10       # a failed dispatch call is tried this often in all (DC-023: 3 tries in 2 min were too few)
DISPATCH_BACKOFF = 300    # longest wait between two tries (s)
CONFIRM_S = 600           # after a dispatch, look this long for the new run in the run list (DC-027)
NEVER_RAN = {"startup_failure", "failure"}    # a new run that ended so within minutes never ran its job
LOCKSTEP_S = 300          # a backstop stands down next to a collect run whose job started this recently (DC-027)
COLLECT_TITLE = "Collect ground truth"        # collect.yml's run-name for mode collect (the chain, idle runs, by hand)
BACKSTOP_TITLE = "Collect ground truth (backstop: collect or idle)"   # the :07/:37 cron (mode auto)
HOLD_MARGIN_S = 60        # another run's job must have run this long before a holding logger lets go (DC-028)
HOLD_STALE_S = 180        # truth_logger.py ignores a hold that was not renewed this long (the watcher died)
GHOST_S = 3 * 3600        # a run still queued (no job) this long after it was created is one GitHub left behind (DC-032)


def retry_in(failures, every):
    """Seconds to wait after the failures-th failed dispatch: every, doubling, at most DISPATCH_BACKOFF (a collect run:
    tries 40, 41, 43, 47, 52 ... 77 min after it started, all before its 85-min deadline)."""
    return min(every * 2 ** max(0, failures - 1), max(every, DISPATCH_BACKOFF))


def _start_key(r):
    """When the run's job really started (a run parked by concurrency starts long after it was created);
    not started yet = newest."""
    return (r.get("jobStartedAt") or "~", r.get("createdAt") or "", int(r.get("databaseId") or 0))


def _epoch(iso):
    try:
        return datetime.strptime(iso, "%Y-%m-%dT%H:%M:%SZ").replace(tzinfo=timezone.utc).timestamp()
    except (TypeError, ValueError):
        return None


def confirm(runs, me, since, job_started=None, skew=60):
    """After a dispatch at `since` (epoch s), over the runs created since then (not me): 'started' if one has a
    running job (job_started(run id) says when; without it, in_progress counts), is parked behind its slot's
    running run (pending: GitHub starts it when the slot frees) or ended in any other way than never running;
    'failed' if every one ended without running its job (NEVER_RAN: GitHub's startup_failure, or failure with no
    job; DC-025, DC-027; the one of 2026-11-11 took 5 min to be marked so); None if none is listed or the new run is
    only queued so far (look again)."""
    new = [r for r in runs if int(r.get("databaseId") or 0) != me and (_epoch(r.get("createdAt")) or 0) >= since - skew]
    for r in new:
        st = r.get("status")
        if st == "pending" or (st == "completed" and r.get("conclusion") not in NEVER_RAN):
            return "started"
        if st == "in_progress" and (job_started is None or job_started(int(r["databaseId"]))):
            return "started"
    if new and all(r.get("status") == "completed" for r in new):
        return "failed"
    return None


def collect_twin(api, me, now, within=LOCKSTEP_S, mine=None):
    """A collect run (not me) whose job started at most `within` s ago -> (run id, seconds ago), else None. Runs named
    COLLECT_TITLE count (mode collect: started by the chain, an idle run or by hand). Another cron backstop counts only
    when its job started before mine (the same second: the lower run id), so of two backstops that start together
    exactly one stands down: on Nov 28, 2026 a backstop parked 2.5 h behind an idle run started at 3:15 PM next to the
    3:15 PM backstop, and nothing logged for 98 s 70 min later (DC-032). mine: my job's start (epoch; None = other
    backstops do not count). Such a backstop may be idling (mode sleep): it then starts a collect run itself within 2
    min once buses run. Any API error: None (when unsure, collect)."""
    try:
        for r in api.list_runs():
            rid, title = int(r.get("databaseId") or 0), r.get("displayTitle")
            if rid == me or r.get("status") != "in_progress":
                continue
            if title != COLLECT_TITLE and not (mine is not None and title == BACKSTOP_TITLE):
                continue
            t = _epoch(api.job_started(rid))
            if t is None or not 0 <= now - t <= within:
                continue
            if title == BACKSTOP_TITLE and (t, rid) >= (mine, me):
                continue                    # it started after me: that one stands down
            return rid, now - t
    except Exception:
        return None
    return None


def other_running(api, me, now, margin=HOLD_MARGIN_S):
    """Another in-progress collect.yml run (not me) whose job has been running for at least `margin` s -> (run id,
    seconds), else None: it carries the chain (a collect run logs; an idle run starts one once this run ends). A run
    GitHub keeps queued has no started job. Raises on an API error (the caller then holds: when unsure, collect)."""
    for r in api.list_runs():
        rid = int(r.get("databaseId") or 0)
        if rid == me or r.get("status") != "in_progress":
            continue
        t = _epoch(api.job_started(rid))
        if t is not None and now - t >= margin:
            return rid, now - t
    return None


class Hold:
    """Rule 7: should this run's logger keep going past its planned end? step(now), every `every` s from t0 + after
    until t0 + until: hold = no other collect.yml run's job has run HOLD_MARGIN_S yet, or the API failed.
    `t` = when it was last decided (the logger ignores a hold older than HOLD_STALE_S)."""

    def __init__(self, api, me, t0, after=3900, until=10200, every=60):
        self.api, self.me, self.t0, self.after, self.until, self.every = api, me, t0, after, until, every
        self.hold, self.why, self.t, self.next_at = False, "not checked yet", None, t0 + after

    def over(self, now):
        return now >= self.t0 + self.until

    def step(self, now):
        if now < self.next_at or self.over(now):
            return
        self.next_at = now + self.every
        try:
            other = other_running(self.api, self.me, now)
        except Exception as ex:
            self.hold, self.why = True, f"GitHub API error, holding to be safe: {str(ex)[:160]}"
        else:
            if other:
                self.hold, self.why = False, f"run {other[0]} has been running for {other[1] / 60:.0f} min"
            else:
                self.hold, self.why = True, "no other collect run is running yet (the next run may still be queued)"
        self.t = now


class _Confirm:
    """'confirming' after a dispatch call that went through (shared by Watcher and Sleeper; RETRY_STATE is the state
    a failed try waits in)."""

    def _sent(self, now, why):
        self.sent_at, self.sent_why = now, why
        self.next_at = now + self.every
        self._set("confirming", why)

    def _confirm(self, now):
        if now < self.next_at:
            return
        self.next_at = now + self.every
        try:
            got = confirm(self.api.list_runs(), self.me, self.sent_at, self.api.job_started)
        except Exception:                        # an API error: look again at the next check
            got = None
        if got == "started":
            return self._set("done:dispatched", self.sent_why)
        if got == "failed":
            self.failures += 1
            why = (f"the run it started never ran (GitHub ended it without a job); "
                   f"dispatch failed ({self.failures}/{DISPATCH_TRIES})")
            if self.failures >= DISPATCH_TRIES:
                return self._set("done:error", why)
            self.next_at = now + retry_in(self.failures, self.every)
            return self._set(self.RETRY_STATE, why)
        if now - self.sent_at >= CONFIRM_S or now >= self.deadline:
            return self._set("done:dispatched", f"{self.sent_why} (not seen starting yet)")


def ghost(r, now):
    """A run GitHub left behind: still 'queued' (never given a job; 'pending' = parked behind its slot, which is real)
    GHOST_S after it was created. The data repo's sync chain stopped for 5 days on one (dispatched 2026-11-25 8:39 AM,
    queued since, DC-032); here a never-started run counts as the newest (_start_key), so it would make every later run
    a follower and stop the chain. A real queued run starts within the hold's 90 min (DC-028: 75 min the longest)."""
    created = _epoch(r.get("createdAt"))
    return (now is not None and r.get("status") == "queued" and not r.get("jobStartedAt") and created is not None
            and now - created >= GHOST_S)


def decide(runs, me, now=None):
    """runs: gh run list JSON (databaseId, status, createdAt; jobStartedAt when > 1 run is active).
    -> (verdict, why). dispatch: I am the only active collect run. follower: a newer run is active and leads.
    leader: only older runs are active; wait for them to end. unknown: I am not listed (stale API): do nothing.
    now: runs queued GHOST_S without a job are left out (ghost)."""
    active = [r for r in runs if r.get("status") in ACTIVE and not ghost(r, now)]
    mine = next((r for r in active if int(r.get("databaseId") or 0) == me), None)
    if mine is None:
        return "unknown", f"run {me} is not listed as active ({len(active)} active)"
    others = [r for r in active if r is not mine]
    if not others:
        return "dispatch", "this is the only active collect run"
    ids = ", ".join(str(r.get("databaseId")) for r in others)
    if any(_start_key(r) > _start_key(mine) for r in others):
        return "follower", f"a newer run leads the chain (active: {ids})"
    return "leader", f"waiting for older run(s) {ids} to end before starting the next"


def check(api, me, now=None):
    """Workflow state + the run list + decide(). -> (verdict, why); verdict 'off' = the workflow is not active,
    'unknown' = an API error (never dispatch on it)."""
    try:
        wf = api.workflow_state()
        if wf != "active":
            return "off", f"workflow is {wf}"
        runs = api.list_runs()
        active = [r for r in runs if r.get("status") in ACTIVE]
        if len(active) > 1:
            for r in active:
                r["jobStartedAt"] = api.job_started(int(r["databaseId"]))
        return decide(runs, me, time.time() if now is None else now)
    except Exception as ex:
        return "unknown", f"GitHub API error, not dispatching: {str(ex)[:200]}"


class Watcher(_Confirm):
    """The chain rules for one run as a step function (the CLI drives it with the real clock, tests with a fake).
    choose(now) -> (mode, why): what the next run does ('collect' / 'sleep'; default collect). early(now) -> True
    once this run's logger stopped because no bus runs: the first check is then at once, not `after` s in."""

    def __init__(self, api, me, slot, t0, after=2400, until=5100, every=60, enabled=True, dry_run=False,
                 choose=None, early=None):
        self.api, self.me, self.next_slot = api, me, "b" if slot == "a" else "a"
        self.t0, self.until, self.every, self.dry_run = t0, until, every, dry_run
        self.choose, self.early = choose, early
        self.next_at, self.failures = t0 + after, 0
        self.state, self.why = "sleeping", f"first check {after / 60:.0f} min after the job started"
        if not enabled:
            self.state, self.why = "done:off", "repo variable COLLECT_CHAIN is 'off'"

    @property
    def done(self):
        return self.state.startswith("done:")

    @property
    def deadline(self):
        return self.t0 + self.until

    def _set(self, state, why):
        self.state, self.why = state, why

    RETRY_STATE = "leader"

    def step(self, now):
        if self.done:
            return
        if self.state == "confirming":
            return self._confirm(now)
        if now < self.next_at:
            if not (self.state == "sleeping" and self.early and self.early(now)):
                return
        self.next_at = now + self.every
        if now >= self.deadline:
            return self._set("done:gave-up", f"no dispatch within {self.until / 60:.0f} min; last: {self.why}")
        verdict, why = check(self.api, self.me, now)
        if verdict == "off":
            return self._set("done:off", why)
        if verdict == "dispatch":
            mode, mwhy = self.choose(now) if self.choose else ("collect", "")
            what = f"{'an idle' if mode == 'sleep' else 'the next'} run in slot {self.next_slot}"
            what += f" ({mwhy}; {why})" if mwhy else f" ({why})"
            if self.dry_run:
                return self._set("done:dry-run", f"would start {what}")
            try:
                self.api.dispatch(self.next_slot, mode)
                return self._sent(now, f"started {what}")
            except Exception as ex:          # if it did start a run anyway, the next check sees 2 and stops
                self.failures += 1
                verdict, why = "leader", f"dispatch failed ({self.failures}/{DISPATCH_TRIES}): {str(ex)[:200]}"
                if self.failures >= DISPATCH_TRIES:
                    return self._set("done:error", why)
                self.next_at = now + retry_in(self.failures, self.every)
        self._set(verdict, why)


class Sleeper(_Confirm):
    """An idle run as a step function: no logging; it starts a collect run as soon as gate(now) says buses run
    (gate(now) -> (mode, why), e.g. live_gate()), and before its own time limit it starts the next idle run.
    It dispatches under the chain rules (only while it is the only active run; dispatch at most once), and
    ends when a newer run leads. GitHub's API is read only when it wants to dispatch, or every check_every s."""

    def __init__(self, api, me, slot, t0, gate, until=20400, hard=20880, every=120, check_every=600,
                 enabled=True, dry_run=False):
        self.api, self.me, self.next_slot, self.gate = api, me, "b" if slot == "a" else "a", gate
        self.t0, self.until, self.hard, self.every, self.check_every = t0, until, hard, every, check_every
        self.dry_run, self.next_at, self.next_check, self.failures = dry_run, t0, t0 + check_every, 0
        self.state, self.why, self.woke = "idle", "no bus is running", None
        if not enabled:
            self.state, self.why = "done:off", "repo variable COLLECT_CHAIN is 'off'"

    @property
    def done(self):
        return self.state.startswith("done:")

    @property
    def deadline(self):
        return self.t0 + self.hard

    def _set(self, state, why):
        self.state, self.why = state, why

    RETRY_STATE = "waking"

    def step(self, now):
        if self.done or now < self.next_at:
            return
        if self.state == "confirming":
            return self._confirm(now)
        self.next_at = now + self.every
        if now >= self.t0 + self.hard:
            return self._set("done:gave-up", f"no dispatch within {self.hard / 60:.0f} min; last: {self.why}")
        try:
            mode, mwhy = self.gate(now)
        except Exception as ex:              # a gate bug: hand over to a collect run (when unsure, collect)
            mode, mwhy = "collect", f"gate error {type(ex).__name__}: {str(ex)[:120]}"
        if mode == "collect" and self.woke is None:
            self.woke = (now, mwhy)
        due = now >= self.t0 + self.until
        if mode != "collect" and not due:
            if now < self.next_check:
                return self._set("idle", mwhy)
            self.next_check = now + self.check_every
            verdict, why = check(self.api, self.me, now)
            if verdict == "off":
                return self._set("done:off", why)
            if verdict == "follower":
                return self._set("done:follower", why)
            return self._set("idle", mwhy)
        verdict, why = check(self.api, self.me, now)
        if verdict == "off":
            return self._set("done:off", why)
        if verdict == "follower":
            return self._set("done:follower", why)
        nxt = "collect" if mode == "collect" else "sleep"
        what = (f"a collect run in slot {self.next_slot} ({mwhy})" if nxt == "collect"
                else f"the next idle run in slot {self.next_slot} (time limit; {mwhy})")
        if verdict != "dispatch":
            return self._set("leader" if verdict == "leader" else "waking", f"to start {what}: {why}")
        if self.dry_run:
            return self._set("done:dry-run", f"would start {what}")
        try:
            self.api.dispatch(self.next_slot, nxt)
            return self._sent(now, f"started {what}")
        except Exception as ex:
            self.failures += 1
            self._set("waking", f"dispatch failed ({self.failures}/{DISPATCH_TRIES}): {str(ex)[:200]}")
            if self.failures >= DISPATCH_TRIES:
                return self._set("done:error", self.why)
            self.next_at = now + retry_in(self.failures, self.every)


def live_gate(service, names=None, probe=G.probe, alerts=None, every_alerts=600):
    """gate(now) for a Sleeper: probe the vehicle feed (up to 3 reads) + the schedule (service_gate.decide);
    with alerts() -> signature, also 'collect' when Passio's service alerts change (read every every_alerts s)."""
    st = {"sig": None, "next": 0.0}

    def gate(now):
        ok, buses = probe()
        v = G.decide(now, G.spans_around(service, now), None, ok, buses, names)
        if v.mode == "collect" or alerts is None or now < st["next"]:
            return v.mode, v.why
        st["next"] = now + every_alerts
        try:
            sig = alerts()
        except Exception:
            return v.mode, v.why
        if st["sig"] is None:
            st["sig"] = sig
        elif sig != st["sig"]:
            return "collect", "Passio's service alerts changed (recording the new version)"
        return v.mode, v.why
    return gate


class GhApi:
    def __init__(self, repo, ref="main"):
        self.repo, self.ref = repo, ref

    def _gh(self, *args):
        r = subprocess.run(["gh", *args], capture_output=True, text=True, timeout=60)
        if r.returncode:
            raise RuntimeError(f"gh {' '.join(args[:2])}: {(r.stderr or r.stdout).strip()[:300]}")
        return r.stdout

    def workflow_state(self):
        return self._gh("api", f"repos/{self.repo}/actions/workflows/{WORKFLOW}", "--jq", ".state").strip()

    def list_runs(self):
        return json.loads(self._gh("run", "list", "-R", self.repo, "-w", WORKFLOW, "-L", "40",
                                   "--json", "databaseId,status,conclusion,createdAt,event,displayTitle"))

    def job_started(self, run_id):
        out = self._gh("api", f"repos/{self.repo}/actions/runs/{run_id}/jobs", "--jq",
                       '[.jobs[] | select(.status == "in_progress" or .status == "completed") | .started_at] | min // ""')
        return out.strip() or None

    def dispatch(self, slot, mode="collect"):
        self._gh("workflow", "run", WORKFLOW, "-R", self.repo, "--ref", self.ref, "-f", f"slot={slot}",
                 "-f", f"mode={mode}")


def stamp():
    return datetime.now(timezone.utc).strftime("%H:%M:%SZ")


def save(path, w, hold=None):
    """The state file 'wait' reads; with a Hold also hold / hold_why / hold_t for truth_logger.py --hold-file."""
    if path:
        s = {"state": w.state, "why": w.why, "deadline": w.deadline, "pid": os.getpid(), "updated": int(time.time())}
        if hold is not None and hold.t is not None:
            s.update(hold=hold.hold, hold_why=hold.why, hold_t=int(hold.t))
        tmp = Path(str(path) + ".tmp")
        tmp.write_text(json.dumps(s), encoding="utf-8")
        os.replace(tmp, path)


def load(path):
    try:
        return json.loads(Path(path).read_text(encoding="utf-8"))
    except (OSError, ValueError):
        return None


def alive(pid):
    if os.name == "nt":                     # os.kill(pid, 0) would terminate it on Windows
        return True
    try:
        os.kill(int(pid), 0)
        return True
    except (OSError, ValueError, TypeError):
        return False


def chain_enabled():
    return os.environ.get("COLLECT_CHAIN", "").strip().lower() != "off"


def live_choice(live_path, service, names=None, stale_s=180, done_path=None):
    """(choose, early) for a collect run's Watcher from its logger's --live-file (and its --status-file, written
    when the logger exits). The logger stopping because no bus runs, or ending early for any other reason (a
    crash), means: start the next run now. A missing or stale file means 'collect': when unsure, collect."""
    def ended():
        return bool(done_path) and Path(done_path).exists()

    def choose(now):
        live = G.load_json(live_path)
        if not live:
            return "collect", "no logger status (collecting to be safe)"
        if not live.get("idle_stop") and ended():
            return "collect", "the logger ended early (a crash?), so a new collect run takes over"
        if not live.get("idle_stop") and now - float(live.get("t") or 0) > stale_s:
            return "collect", "the logger's status is stale (collecting to be safe)"
        svc = service() if callable(service) else service        # read late: the job refreshes web/data first
        v = G.from_live(live, now, G.spans_around(svc, now), names)
        return (v.mode, v.why) if v else ("collect", "unreadable logger status (collecting to be safe)")

    def early(now):
        return bool((G.load_json(live_path) or {}).get("idle_stop")) or ended()
    return choose, early


def cmd_watch(a):
    me = int(a.run_id or os.environ.get("GITHUB_RUN_ID") or 0)
    choose = early = None
    if a.live:
        choose, early = live_choice(a.live, lambda: G.load_json(a.service), G.route_names(), done_path=a.logger_status)
    api, t0 = GhApi(a.repo, a.ref), time.time()
    w = Watcher(api, me, a.slot, t0, a.after, a.until, a.every, chain_enabled(), a.dry_run, choose, early)
    # rule 7: decided every minute from --hold-after on, until the logger has exited (its --status-file exists)
    h = Hold(api, me, t0, a.hold_after, a.hold_until, a.every) if a.hold_after is not None else None
    ended = lambda: bool(a.logger_status) and Path(a.logger_status).exists()
    last, last_t, last_h = None, None, None
    try:
        while True:
            now = time.time()
            w.step(now)
            if h is not None and not ended():
                h.step(now)
            if (w.state, w.why) != last or (h is not None and h.t != last_t):
                if (w.state, w.why) != last:
                    print(f"{stamp()} chain {w.state}: {w.why}", flush=True)
                if h is not None and h.t is not None and h.t != last_t and (last_t is None or h.hold != last_h):
                    print(f"{stamp()} hold {'on' if h.hold else 'off'}: {h.why}", flush=True)
                last, last_t, last_h = (w.state, w.why), (h.t if h is not None else None), (h.hold if h else None)
                save(a.state, w, h)
            if w.done and (h is None or h.over(now) or ended()):
                return 0
            wake = [time.time() + 30] if early or h is not None else []
            wake += [w.deadline, w.next_at] if not w.done else []
            wake += [h.next_at] if h is not None and not h.over(now) and not ended() else []   # else no 1-s spin
            time.sleep(max(1.0, min(wake) - time.time()))
    except BaseException as ex:
        w.state, w.why = "done:crash", repr(ex)[:300]
        if h is not None:                       # a crashed watcher holds nobody: the logger stops at its own end
            h.hold, h.why = False, "the watcher crashed"
        save(a.state, w, h)
        print(f"{stamp()} chain crashed: {ex!r}", flush=True)
        raise


def cmd_wait(a):
    cap = time.time() + a.max_wait
    s = load(a.state)
    while s and s.get("state") in WAITING and time.time() < min(s.get("deadline", 0), cap) and alive(s.get("pid")):
        time.sleep(a.poll)
        s = load(a.state) or s
    if not s:
        msg = "the chain watcher never wrote its state; the next run depends on the cron backstop"
        print(f"::warning title=Collect chain::{msg}")
        return 0
    state, why = s.get("state"), s.get("why", "")
    line = f"chain {state}: {why}"
    print(line)
    if state in ("done:dispatched", "confirming"):     # confirming: dispatched, not in the run list yet at the end
        print(f"::notice title=Collect chain::{why}")
    elif state == "follower" or state == "done:off" or state == "done:dry-run":
        pass                                # another run leads / switched off on purpose
    else:                                   # gave up, error, crash, unknown, or still waiting at the deadline
        print(f"::warning title=Collect chain did not start the next run::{state}: {why} "
              "(the :07/:37 cron is the backstop; see monitoring.md)")
    summary(f"**Self-chain:** {state}: {why}")
    return 0


def summary(line):
    path = os.environ.get("GITHUB_STEP_SUMMARY")
    if path:
        with open(path, "a", encoding="utf-8") as f:
            print(line, file=f)
            print("", file=f)


def cmd_gate(a):
    """First step of every run: prints and writes mode=collect|sleep|none to $GITHUB_OUTPUT. An explicit mode
    (set by the run that started this one) is kept. auto (cron backstop, manual runs, runs started by a collector
    of before 2026-10-18): probe + schedule; idle = this run becomes a short idle run itself (collect.yml passes
    --until 4500: it has a collect run's job limit, 185 min since DC-028), so it carries the chain on whether or not an older run still has to;
    a newer run makes it a follower and it ends. 'none' with COLLECT_CHAIN=off, or when it would collect next to a
    collect run that started less than LOCKSTEP_S ago (collect_twin: that run carries the chain; rule 5)."""
    def emit(mode, why):
        print(f"mode {mode}: {why}", flush=True)
        out = os.environ.get("GITHUB_OUTPUT")
        if out:
            with open(out, "a", encoding="utf-8") as f:
                print(f"mode={mode}", file=f)
        label = {"collect": "collecting", "sleep": "idle run", "none": "nothing to do"}[mode]
        summary(f"**Mode:** {label}: {why}")
        return 0
    if a.mode in MODES:
        return emit(a.mode, "set by the run that started this one")
    service, names, now = G.load_json(a.service), G.route_names(), time.time()
    ok, buses = G.probe()
    v = G.decide(now, G.spans_around(service, now), None, ok, buses, names)
    if v.mode == "collect":
        me = int(a.run_id or os.environ.get("GITHUB_RUN_ID") or 0)
        if me and chain_enabled():
            api = GhApi(a.repo, a.ref)
            try:
                mine = _epoch(api.job_started(me))
            except Exception:
                mine = None
            twin = collect_twin(api, me, now, mine=mine)
        else:
            twin = None
        if twin:
            return emit("none", f"{v.why}; but collect run {twin[0]} started {twin[1]:.0f} s ago and carries the chain "
                                "(two runs started together end together and leave a gap: DC-027)")
        return emit("collect", v.why)
    if not chain_enabled():
        return emit("none", f"{v.why}; COLLECT_CHAIN is off, so no idle run either")
    return emit("sleep", f"{v.why}; this run waits as an idle run")


def cmd_sleep(a):
    me = int(a.run_id or os.environ.get("GITHUB_RUN_ID") or 0)
    service, names = G.load_json(a.service), G.route_names()
    alerts = lambda: G.alerts_signature(G.fetch("serviceAlerts", timeout=10))
    s = Sleeper(GhApi(a.repo, a.ref), me, a.slot, time.time(), live_gate(service, names, alerts=alerts), a.until,
                a.hard, a.every, a.check_every, chain_enabled(), a.dry_run)
    t0, last, beat = time.time(), None, 0.0
    while True:
        s.step(time.time())
        if s.state != last or time.time() - beat > 1800:
            last, beat = s.state, time.time()
            print(f"{stamp()} idle run {s.state}: {s.why}", flush=True)
        if s.done:
            break
        time.sleep(max(1.0, min(s.next_at, s.deadline) - time.time()))
    mins = (time.time() - t0) / 60
    woke = f"; buses or a start found at {datetime.fromtimestamp(s.woke[0], G.CT):%I:%M %p} ({s.woke[1]})" if s.woke else ""
    summary(f"**Idle run:** {mins:.0f} min, {s.state}: {s.why}{woke}")
    if s.state == "done:dispatched":
        print(f"::notice title=Collect chain::{s.why}")
    elif s.state not in ("done:follower", "done:off", "done:dry-run"):
        print(f"::warning title=Idle run did not start the next run::{s.state}: {s.why} "
              "(the :07/:37 cron is the backstop; see monitoring.md)")
    return 0


def main(argv=None):
    ap = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    sub = ap.add_subparsers(dest="cmd", required=True)
    w = sub.add_parser("watch", help="background: dispatch the next run when the rules allow")
    w.add_argument("--slot", choices=["a", "b"], required=True, help="this run's concurrency slot")
    w.add_argument("--state", help="JSON state file shared with 'wait'")
    w.add_argument("--repo", default=os.environ.get("GITHUB_REPOSITORY", "blobberus/straight-bussing"))
    w.add_argument("--ref", default="main")
    w.add_argument("--run-id", type=int, help="this run's id (default $GITHUB_RUN_ID)")
    w.add_argument("--after", type=float, default=2400, help="seconds before the first check (default 40 min)")
    w.add_argument("--until", type=float, default=5100, help="give up this many seconds after start (85 min)")
    w.add_argument("--every", type=float, default=60, help="seconds between checks")
    w.add_argument("--dry-run", action="store_true", help="decide but never dispatch")
    w.add_argument("--live", help="the logger's --live-file: the next run is collect or idle by service_gate")
    w.add_argument("--logger-status", help="the logger's --status-file (exists once it exited): hand over at once")
    w.add_argument("--service", default=str(G.SERVICE))
    w.add_argument("--hold-after", type=float, help="rule 7: from this many seconds after start, decide every --every s "
                   "whether the logger must keep going (no other collect.yml run running); written to --state")
    w.add_argument("--hold-until", type=float, default=10200, help="stop deciding the hold this many seconds after start")
    t = sub.add_parser("wait", help="end of job: wait while the watcher still has a duty, then report")
    t.add_argument("--state", required=True)
    t.add_argument("--poll", type=float, default=15)
    t.add_argument("--max-wait", type=float, default=5400, help="hard cap in seconds")
    g = sub.add_parser("gate", help="first step: collect, idle, or nothing (writes mode= to $GITHUB_OUTPUT)")
    s = sub.add_parser("sleep", help="the idle run: wait for buses, then start a collect run")
    for p in (g, s):
        p.add_argument("--slot", choices=["a", "b"], required=True)
        p.add_argument("--repo", default=os.environ.get("GITHUB_REPOSITORY", "blobberus/straight-bussing"))
        p.add_argument("--ref", default="main")
        p.add_argument("--run-id", type=int)
        p.add_argument("--service", default=str(G.SERVICE))
        p.add_argument("--dry-run", action="store_true")
    g.add_argument("--mode", default="auto", help="collect / sleep (kept as is) or auto (decide now)")
    s.add_argument("--until", type=float, default=20400, help="hand over to the next idle run after this (5 h 40 min)")
    s.add_argument("--hard", type=float, default=20880, help="give up this many seconds after start (5 h 48 min)")
    s.add_argument("--every", type=float, default=120, help="seconds between feed checks")
    s.add_argument("--check-every", type=float, default=600, help="seconds between GitHub run-list checks while idle")
    a = ap.parse_args(argv)
    return {"watch": cmd_watch, "wait": cmd_wait, "gate": cmd_gate, "sleep": cmd_sleep}[a.cmd](a)


if __name__ == "__main__":
    sys.exit(main())
