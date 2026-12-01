#!/usr/bin/env python3
"""Asserts on tools/collect_chain.py (self-chaining of collect.yml): the decision rule, the watcher's
single dispatch / waiting / kill switches / API failures, and a multi-day simulation of GitHub (two
concurrency slots, dropped and late crons, queue latency, slow merges, crashed loggers) showing that
runs never exceed 2, never multiply, and keep the collection gap-free.
  python tools/test_chain.py        -> prints 'ok N tests', exits 1 on failure (hermetic, ~5 s)"""
import json, os, random, sys, tempfile, time, traceback
from datetime import datetime, timezone
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent))
import collect_chain as C

TESTS = []


def test(fn):
    TESTS.append(fn)
    return fn


def iso(t):
    return datetime.fromtimestamp(t, timezone.utc).strftime("%Y-%m-%dT%H:%M:%SZ")


def run(i, status, created, job=None):
    r = {"databaseId": i, "status": status, "createdAt": iso(created)}
    if job is not None:
        r["jobStartedAt"] = iso(job)
    return r


@test
def decide_rules():
    T = 1_800_000_000
    assert C.decide([run(5, "in_progress", T)], 5)[0] == "dispatch"
    assert C.decide([run(5, "in_progress", T), run(4, "completed", T - 99), run(6, "pending", T + 9)], 5)[0] == "dispatch"
    assert C.decide([run(4, "in_progress", T - 60, T - 60), run(5, "in_progress", T, T)], 5)[0] == "leader"
    assert C.decide([run(4, "in_progress", T - 60, T - 60), run(5, "in_progress", T, T)], 4)[0] == "follower"
    assert C.decide([run(5, "in_progress", T, T), run(6, "queued", T + 5)], 5)[0] == "follower"   # not started = newest
    # created earlier but parked by concurrency, so its job started later: it is the newer run
    assert C.decide([run(4, "in_progress", T - 900, T + 600), run(5, "in_progress", T, T)], 5)[0] == "follower"
    assert C.decide([run(4, "in_progress", T - 900, T + 600), run(5, "in_progress", T, T)], 4)[0] == "leader"
    assert C.decide([run(4, "in_progress", T)], 5)[0] == "unknown"                       # I am not listed
    assert C.decide([], 5)[0] == "unknown"


class FakeApi:
    """GitHub for one run. A dispatch that goes through lists a new queued run (created at self.now, which drive()
    sets), as GitHub does; listed=False: never listed (an API that lags)."""

    def __init__(self, runs, state="active", listed=True):
        self.runs, self.state, self.dispatched, self.fail_list, self.fail_dispatch = runs, state, [], 0, 0
        self.modes, self.listed, self.now = [], listed, None

    def workflow_state(self):
        return self.state

    def list_runs(self):
        if self.fail_list:
            self.fail_list -= 1
            raise RuntimeError("HTTP 502")
        return [dict(r) for r in self.runs]

    def job_started(self, rid):
        return next((r.get("job") for r in self.runs if r["databaseId"] == rid), None)

    def dispatch(self, slot, mode="collect"):
        if self.fail_dispatch:
            self.fail_dispatch -= 1
            raise RuntimeError("HTTP 500")
        self.dispatched.append(slot)
        self.modes.append(mode)
        if self.listed and self.now is not None:     # its job starts at once
            self.runs.append(dict(run(max(int(r["databaseId"]) for r in self.runs) + 1, "in_progress", self.now),
                                  job=iso(self.now)))


def drive(w, t0, t1, step=10):
    t = t0
    while t <= t1 and not w.done:
        if isinstance(w.api, FakeApi):
            w.api.now = t
        w.step(t)
        t += step
    return t


@test
def alone_dispatches_once_into_the_other_slot_after_40_min():
    T = 1_800_000_000
    api = FakeApi([run(7, "in_progress", T)])
    w = C.Watcher(api, 7, "a", T)
    drive(w, T, T + 2390)
    assert not api.dispatched and w.state == "sleeping"
    drive(w, T + 2400, T + 9000)
    assert api.dispatched == ["b"] and w.state == "done:dispatched", (api.dispatched, w.state)
    w.step(T + 9999)
    assert api.dispatched == ["b"]
    api = FakeApi([run(8, "in_progress", T)])
    w = C.Watcher(api, 8, "b", T)
    drive(w, T, T + 9000)
    assert api.dispatched == ["a"]


@test
def leader_waits_for_the_older_run_then_dispatches():
    T = 1_800_000_000
    older = dict(run(6, "in_progress", T - 2400), job=iso(T - 2400))
    me = dict(run(7, "in_progress", T), job=iso(T))
    api = FakeApi([older, me])
    w = C.Watcher(api, 7, "a", T)
    drive(w, T, T + 2700)
    assert w.state == "leader" and not api.dispatched, w.state
    older["status"] = "completed"
    drive(w, T + 2710, T + 9000)
    assert api.dispatched == ["b"], api.dispatched


@test
def follower_never_dispatches_while_a_newer_run_is_active():
    T = 1_800_000_000
    api = FakeApi([dict(run(7, "in_progress", T), job=iso(T)), dict(run(9, "in_progress", T + 60), job=iso(T + 60))])
    w = C.Watcher(api, 7, "a", T)
    drive(w, T, T + 6000)
    assert not api.dispatched and w.state == "done:gave-up", w.state


@test
def a_run_github_left_queued_for_hours_does_not_stop_the_chain():
    """DC-032: a run that never gets a job (still 'queued' 3 h on) counted as the newest active run, so every later run
    became its follower and dispatched nothing (the data repo's sync chain stopped 5 days on one)."""
    T = 1_800_000_000
    me = run(9, "in_progress", T, T)
    assert C.decide([me, run(6, "queued", T - C.GHOST_S)], 9, T)[0] == "dispatch"
    assert C.decide([me, run(6, "queued", T - C.GHOST_S + 60)], 9, T)[0] == "follower"       # may still start
    assert C.decide([me, run(6, "queued", T - C.GHOST_S)], 9)[0] == "follower"               # no clock: as before
    assert C.decide([me, run(6, "pending", T - 99999)], 9, T)[0] == "dispatch"                # parked: never active
    assert C.decide([me, run(6, "in_progress", T - 99999, T + 60)], 9, T)[0] == "follower"    # running: never a ghost
    assert C.ghost(run(6, "queued", T - C.GHOST_S), T) and not C.ghost(run(6, "in_progress", T - C.GHOST_S), T)
    ghost_run = run(6, "queued", T - 2 * 86400)                   # dispatched two days ago, never ran
    api = FakeApi([ghost_run, dict(run(9, "in_progress", T), job=iso(T))])
    w = C.Watcher(api, 9, "a", T)
    drive(w, T, T + 9000)
    assert api.dispatched == ["b"] and w.state == "done:dispatched", (api.dispatched, w.state)
    fresh = run(10, "queued", T + 2300)                           # queued minutes ago (DC-028): it leads, no dispatch
    api = FakeApi([dict(run(9, "in_progress", T), job=iso(T)), fresh])
    w = C.Watcher(api, 9, "a", T)
    drive(w, T, T + 9000)
    assert not api.dispatched, api.dispatched


@test
def kill_switches_and_api_errors_mean_no_dispatch():
    T = 1_800_000_000
    api = FakeApi([run(7, "in_progress", T)])
    w = C.Watcher(api, 7, "a", T, enabled=False)
    drive(w, T, T + 9000)
    assert w.state == "done:off" and not api.dispatched
    api = FakeApi([run(7, "in_progress", T)], state="disabled_manually")
    w = C.Watcher(api, 7, "a", T)
    drive(w, T, T + 9000)
    assert w.state == "done:off" and not api.dispatched
    api = FakeApi([run(7, "in_progress", T)])
    api.fail_list = 10 ** 6
    w = C.Watcher(api, 7, "a", T)
    drive(w, T, T + 9000)
    assert w.state == "done:gave-up" and not api.dispatched, w.state
    api = FakeApi([run(7, "in_progress", T)])                         # transient errors: dispatches after
    api.fail_list = 3
    w = C.Watcher(api, 7, "a", T)
    drive(w, T, T + 9000)
    assert api.dispatched == ["b"]
    api = FakeApi([run(7, "in_progress", T)])                         # dispatch keeps failing: DISPATCH_TRIES max
    api.fail_dispatch = 99
    w = C.Watcher(api, 7, "a", T)
    drive(w, T, T + 9000)
    assert w.state == "done:error" and api.fail_dispatch == 99 - C.DISPATCH_TRIES, (w.state, api.fail_dispatch)
    w = C.Watcher(FakeApi([run(7, "in_progress", T)]), 7, "a", T, dry_run=True)
    drive(w, T, T + 9000)
    assert w.state == "done:dry-run"


@test
def a_few_minutes_of_github_errors_do_not_stop_the_chain():
    # 2026-11-05 (DC-023): the dispatch API answered 502, 500, 500 at 40, 41 and 42 min; with 3 tries one minute apart
    # the chain stopped and nothing collected for 2 hours. Now the tries back off (1, 2, 4, then 5 min) and go on.
    T = 1_800_000_000
    tries = []

    class Flaky(FakeApi):
        def dispatch(self, slot, mode="collect"):
            tries.append(self.now)
            super().dispatch(slot, mode)
    api = Flaky([run(7, "in_progress", T)])
    api.fail_dispatch = 4                                              # down for about 7 minutes
    w = C.Watcher(api, 7, "a", T)
    t = T
    while t <= T + 9000 and not w.done:
        api.now = t
        w.step(t)
        t += 10
    assert w.state == "done:dispatched" and api.dispatched == ["b"], (w.state, w.why)
    gaps = [b - a for a, b in zip(tries, tries[1:])]
    assert tries[0] == T + 2400 and gaps == [60, 120, 240, 300], gaps
    assert tries[-1] < T + 5100                                       # before the watcher's deadline
    # every try re-reads the run list first: a run GitHub created despite an error is never doubled
    assert C.retry_in(1, 60) == 60 and C.retry_in(3, 60) == 240 and C.retry_in(9, 60) == 300
    assert C.retry_in(1, 600) == 600                                   # never sooner than the check interval
    # all tries fit before the deadline: the last one is at 77 min
    total = 2400 + sum(C.retry_in(k, 60) for k in range(1, C.DISPATCH_TRIES))
    assert total < 5100, total


@test
def sleeper_retries_a_failed_dispatch_with_backoff():
    T = 1_800_000_000
    api = FakeApi([run(7, "in_progress", T)])
    api.fail_dispatch = 3
    s = C.Sleeper(api, 7, "a", T, lambda now: ("collect", "2 buses reporting live"))
    drive_sleeper(s, T, T + 1200)
    assert s.state == "done:dispatched" and api.modes == ["collect"], (s.state, s.why)
    api = FakeApi([run(7, "in_progress", T)])
    api.fail_dispatch = 99
    s = C.Sleeper(api, 7, "a", T, lambda now: ("collect", "bus"))
    drive_sleeper(s, T, T + 20000)
    assert s.state == "done:error" and api.fail_dispatch == 99 - C.DISPATCH_TRIES, (s.state, api.fail_dispatch)


@test
def failed_dispatch_that_still_started_a_run_is_not_repeated():
    T = 1_800_000_000
    runs = [dict(run(7, "in_progress", T), job=iso(T))]
    api = FakeApi(runs)

    def flaky(slot, mode="collect"):  # GitHub created the run but the call timed out
        runs.append(run(8, "queued", T + 2400))
        raise RuntimeError("timeout")
    api.dispatch = flaky
    w = C.Watcher(api, 7, "a", T)
    drive(w, T, T + 9000)
    assert len(runs) == 2 and w.state == "done:gave-up", (len(runs), w.state)


class NeverRan(FakeApi):
    """GitHub accepts the dispatch call, but the first `bad` runs it creates stay queued for `after` s and then end
    without a job (2026-11-11 in the data repo: startup_failure after 5 min 25 s; 2026-11-09: failure with no job
    after 53 s; DC-027)."""

    def __init__(self, runs, bad=1, conclusion="startup_failure", after=0):
        super().__init__(runs)
        self.bad, self.conclusion, self.after, self.at, self.doomed = bad, conclusion, after, [], []

    def dispatch(self, slot, mode="collect"):
        self.at.append(self.now)
        super().dispatch(slot, mode)
        if self.bad:
            self.bad -= 1
            r = self.runs[-1]
            r.update(status="queued")
            r.pop("job", None)
            self.doomed.append((r, self.now + self.after))

    def list_runs(self):
        for r, at in self.doomed:
            if self.now >= at:
                r.update(status="completed", conclusion=self.conclusion)
        return super().list_runs()


@test
def confirm_rules():
    T = 1_800_000_000
    me = run(7, "in_progress", T)
    def got(*others, since=T + 2400):
        return C.confirm([me, *others], 7, since)
    assert got() is None                                                         # not listed yet
    assert got(run(6, "completed", T - 3000)) is None                            # older runs do not count
    assert got(run(8, "pending", T + 2401)) == "started"                         # parked: starts when the slot frees
    assert got(run(8, "in_progress", T + 2401)) == "started"                     # no job lookup given
    for st in ("queued", "requested", "waiting"):                                # not started yet: look again
        assert got(run(8, st, T + 2401)) is None, st
    jobs = {8: None, 9: "2027-01-15T08:40:00Z"}
    assert C.confirm([me, run(8, "in_progress", T + 2401)], 7, T + 2400, jobs.get) is None    # no job yet
    assert C.confirm([me, run(9, "in_progress", T + 2401)], 7, T + 2400, jobs.get) == "started"
    assert got(dict(run(8, "completed", T + 2401), conclusion="success")) == "started"
    assert got(dict(run(8, "completed", T + 2401), conclusion="cancelled")) == "started"   # someone's decision
    assert got(dict(run(8, "completed", T + 2401))) == "started"                 # no conclusion field: not a failure
    assert got(dict(run(8, "completed", T + 2401), conclusion="startup_failure")) == "failed"
    assert got(dict(run(8, "completed", T + 2401), conclusion="failure")) == "failed"
    assert got(dict(run(8, "completed", T + 2401), conclusion="startup_failure"), run(9, "pending", T + 2405)) == "started"
    assert got(dict(run(8, "completed", T + 2401), conclusion="startup_failure"), run(9, "queued", T + 2405)) is None
    assert got(run(8, "pending", T + 2350)) == "started"                         # clock skew: up to 60 s before
    assert got(run(8, "pending", T + 2300)) is None
    assert C.confirm([me], 7, T + 2400) is None and "confirming" in C.WAITING


@test
def a_dispatched_run_that_never_starts_is_dispatched_again():
    T = 1_800_000_000
    for conclusion, after, seen in (("startup_failure", 0, 60), ("failure", 53, 60), ("startup_failure", 325, 360)):
        api = NeverRan([run(7, "in_progress", T)], bad=1, conclusion=conclusion, after=after)
        w = C.Watcher(api, 7, "a", T)
        drive(w, T, T + 9000)
        assert w.state == "done:dispatched" and api.dispatched == ["b", "b"], (conclusion, w.state, w.why, api.dispatched)
        assert api.at == [T + 2400, T + 2400 + seen + C.retry_in(1, 60)], api.at   # seen failed at a check, then backed off
    # GitHub keeps failing to start them: every try counts, the chain ends with an error (the cron backstop remains)
    api = NeverRan([run(7, "in_progress", T)], bad=99)
    w = C.Watcher(api, 7, "a", T)
    drive(w, T, T + 9000)
    assert w.state in ("done:error", "done:gave-up") and len(api.dispatched) >= 3, (w.state, len(api.dispatched))
    assert len(api.dispatched) <= C.DISPATCH_TRIES
    # an idle run confirms its dispatch the same way
    api = NeverRan([run(7, "in_progress", T)], bad=1)
    s = C.Sleeper(api, 7, "a", T, lambda now: ("collect", "2 buses reporting live"))
    drive_sleeper(s, T, T + 3000)
    assert s.state == "done:dispatched" and api.modes == ["collect", "collect"], (s.state, s.why, api.modes)


@test
def a_dispatch_the_run_list_does_not_show_yet_is_not_repeated():
    T = 1_800_000_000
    api = FakeApi([run(7, "in_progress", T)], listed=False)
    w = C.Watcher(api, 7, "a", T)
    drive(w, T, T + 2400 + C.CONFIRM_S - 10)
    assert w.state == "confirming" and api.dispatched == ["b"], w.state
    drive(w, T + 2400 + C.CONFIRM_S, T + 9000)
    assert w.state == "done:dispatched" and "not seen starting yet" in w.why and api.dispatched == ["b"], w.why
    api = FakeApi([run(7, "in_progress", T)])
    api.fail_list = 3                                                            # API errors while confirming: look again
    w = C.Watcher(api, 7, "a", T)
    drive(w, T, T + 2399)
    drive(w, T + 2400, T + 9000)
    assert w.state == "done:dispatched" and api.dispatched == ["b"], (w.state, w.why)


@test
def wait_reports_and_returns():
    d = Path(tempfile.mkdtemp(prefix="sb-chain-"))
    p = d / "chain.json"
    for state, warn in (("done:dispatched", False), ("follower", False), ("done:gave-up", True), ("leader", True),
                        ("confirming", False)):
        p.write_text(json.dumps({"state": state, "why": "x", "deadline": 0, "pid": os.getpid()}), encoding="utf-8")
        import io, contextlib
        buf = io.StringIO()
        with contextlib.redirect_stdout(buf):
            assert C.main(["wait", "--state", str(p), "--poll", "0.01"]) == 0
        assert ("::warning" in buf.getvalue()) == warn, (state, buf.getvalue())
    buf = io.StringIO()
    with contextlib.redirect_stdout(buf):
        C.main(["wait", "--state", str(d / "missing.json")])
    assert "::warning" in buf.getvalue()


# ------------------------------------------------------------------ rule 7: hold the logger (DC-028)
class LogApi:
    """Runs with an optional job start ('job': when GitHub started the run's job); fail = API errors."""

    def __init__(self, runs, fail=0):
        self.runs, self.fail = runs, fail

    def list_runs(self):
        if self.fail:
            self.fail -= 1
            raise RuntimeError("HTTP 502")
        return [dict(r) for r in self.runs]

    def job_started(self, rid):
        return next((r.get("job") for r in self.runs if r["databaseId"] == rid), None)


@test
def hold_rules():
    T = 1_800_000_000
    me = run(7, "in_progress", T)
    queued = run(8, "queued", T + 2400)                              # dispatched at 40 min, GitHub has not started it
    api = LogApi([me, queued])
    h = C.Hold(api, 7, T, after=3900, until=10200)
    h.step(T + 3000)
    assert h.t is None and not h.hold                                # nothing decided before 65 min
    h.step(T + 3900)
    assert h.hold and h.t == T + 3900 and "queued" in h.why, h.why
    h.step(T + 3930)
    assert h.t == T + 3900                                           # once a minute
    queued.update(status="in_progress")                              # GitHub lists it in progress, no job yet
    h.step(T + 3960)
    assert h.hold
    queued["job"] = iso(T + 3970)
    h.step(T + 4020)
    assert h.hold                                                    # its job ran 50 s: not yet HOLD_MARGIN_S
    h.step(T + 4080)
    assert not h.hold and "run 8 has been running" in h.why, h.why
    # an idle run (a cron backstop that found no bus) releases it too: it waits for this older run to end before it
    # starts a collect run (rule 3), so holding next to it would deadlock the two (the week simulation found it)
    idle = dict(run(9, "in_progress", T + 1800), job=iso(T + 1810), displayTitle="Collector idle: no buses running")
    h = C.Hold(LogApi([me, idle]), 7, T, after=3900, until=10200)
    h.step(T + 3900)
    assert not h.hold and "run 9" in h.why, h.why
    # an API error holds (when unsure, collect); a completed run or my own job never counts
    api = LogApi([dict(me, job=iso(T)), dict(run(6, "completed", T - 600), job=iso(T - 600))], fail=1)
    h = C.Hold(api, 7, T, after=3900, until=10200)
    h.step(T + 3900)
    assert h.hold and "API error" in h.why
    h.step(T + 3960)
    assert h.hold and "no other collect run" in h.why
    h.step(T + 10200)
    assert h.over(T + 10200) and h.t == T + 3960                      # deciding stops at --hold-until


@test
def the_state_file_carries_the_hold_for_the_logger():
    import truth_logger as TL
    T = time.time()
    d = Path(tempfile.mkdtemp(prefix="sb-hold-"))
    p = d / "chain.json"
    w = C.Watcher(FakeApi([run(7, "in_progress", T)]), 7, "a", T)
    h = C.Hold(LogApi([run(7, "in_progress", T)]), 7, T - 3900, after=3900)
    C.save(str(p), w)
    assert "hold" not in json.loads(p.read_text()) and TL.hold_why(str(p), T) is None
    h.step(T)
    C.save(str(p), w, h)
    s = json.loads(p.read_text())
    assert s["hold"] is True and s["state"] == "sleeping" and s["hold_t"] == int(T)
    assert "no other collect run" in TL.hold_why(str(p), T + 60)
    assert TL.hold_why(str(p), T + C.HOLD_STALE_S + 5) is None       # not renewed: the watcher died
    assert TL.HOLD_STALE_S == C.HOLD_STALE_S
    h.hold = False
    C.save(str(p), w, h)
    assert TL.hold_why(str(p), T) is None
    assert TL.hold_why(str(d / "missing.json"), T) is None
    (d / "bad.json").write_text("{", encoding="utf-8")
    assert TL.hold_why(str(d / "bad.json"), T) is None


@test
def watch_command_holds_while_the_next_run_is_queued_then_ends_with_the_logger():
    """The real `watch` loop (simulated clock, fake GitHub): it dispatches at 40 min, GitHub keeps the new run queued until
    80 min (DC-028), so the state file holds from 65 min on; once the new run's job has run a minute the hold lets go, the
    logger ends, and the watcher exits without spinning."""
    T0 = 1_800_000_000.0
    d = Path(tempfile.mkdtemp(prefix="sb-watch-"))
    p, ls = d / "chain.json", d / "logger.json"
    seen = []

    class Clock:
        now, sleeps = T0, 0

        @classmethod
        def time(cls):
            return cls.now

        @classmethod
        def sleep(cls, s):
            cls.sleeps += 1
            cls.now += s
            st = json.loads(p.read_text(encoding="utf-8")) if p.exists() else {}
            seen.append((cls.now - T0, st.get("hold")))
            fresh = cls.now - (st.get("hold_t") or 0) <= C.HOLD_STALE_S
            if cls.now - T0 >= 4200 and not (st.get("hold") is True and fresh) and not ls.exists():
                ls.write_text(json.dumps({"ended": cls.now}), encoding="utf-8")   # the logger stops (truth_logger rule)

    class Api:
        runs = [{"databaseId": 7, "status": "in_progress", "createdAt": iso(T0), "log": T0 + 30}]

        def __init__(self, repo, ref="main"):
            pass

        def workflow_state(self):
            return "active"

        def list_runs(self):
            for r in self.runs:                                  # GitHub starts the queued run at 80 min
                if r["status"] == "queued" and Clock.now - T0 >= 4800:
                    r.update(status="in_progress", log=T0 + 4820)
            return [dict(r) for r in self.runs]

        def job_started(self, rid):
            r = next(x for x in self.runs if x["databaseId"] == rid)
            return iso(r["log"] - 20) if r["status"] == "in_progress" else None

        def dispatch(self, slot, mode="collect"):
            self.runs.append({"databaseId": 8, "status": "queued", "createdAt": iso(Clock.now), "log": None})

    old, env = (C.time, C.GhApi), os.environ.pop("COLLECT_CHAIN", None)
    C.time, C.GhApi = Clock, Api
    try:
        import io, contextlib
        buf = io.StringIO()
        with contextlib.redirect_stdout(buf):
            assert C.main(["watch", "--slot", "a", "--state", str(p), "--run-id", "7", "--hold-after", "3900",
                           "--logger-status", str(ls)]) == 0
    finally:
        C.time, C.GhApi = old
        if env is not None:
            os.environ["COLLECT_CHAIN"] = env
    out, s = buf.getvalue(), json.loads(p.read_text(encoding="utf-8"))
    on = [t for t, hold in seen if hold is True]
    assert on and 3900 <= min(on) <= 3990 and max(on) < 4820 + 3 * 60, (on[:3], on[-3:])
    ended = json.loads(ls.read_text(encoding="utf-8"))["ended"] - T0
    assert 4800 + C.HOLD_MARGIN_S <= ended <= 4800 + C.HOLD_MARGIN_S + 120, ended     # held 10+ min past the 70
    assert s["state"] == "done:dispatched" and s["hold"] is False and "run 8 has been running" in s["hold_why"], s
    assert "hold on: no other collect run" in out and "hold off: run 8" in out, out
    assert Clock.now - T0 <= ended + 60 and Clock.sleeps < 400, (Clock.now - T0, Clock.sleeps)   # no 1-s spin


# ------------------------------------------------------------------ simulation of GitHub Actions
class Sim:
    """10-second ticks. Runs: pending (parked by its slot's concurrency group) -> queued -> in_progress ->
    completed. A job: setup, 70 min logging, merge, then the final 'wait' step while the watcher is
    sleeping/leader (up to its deadline); job timeout 95 min. Crons at :07 (slot a) and :37 (slot b) fire
    with probability cron_p, 0-40 min late. slow_p: a dispatched run waits 30 to 75 min in GitHub's queue (DC-028:
    75 min on 2026-11-16). hold: rule 7 (collect.yml since DC-028): the logger keeps going while its Hold says no
    other run logs, at most 90 min past its 70, job timeout 185 min."""

    def __init__(self, seed, cron_p=0.1, crash_p=0.0, manual_p=0.0, stale_s=10, slow_p=0.0, hold=False):
        self.rnd, self.cron_p, self.crash_p, self.manual_p, self.stale_s = random.Random(seed), cron_p, crash_p, manual_p, stale_s
        self.slow_p, self.hold = slow_p, hold
        self.runs, self.live, self.future, self.next_id, self.t, self.cancelled = [], [], [], 1, 0, 0

    def create(self, t, slot, event):
        for o in self.live:
            if o["slot"] == slot and o["status"] == "pending":
                o["status"], o["end"] = "completed", t       # GitHub cancels the older pending run
                self.cancelled += 1
        r = {"id": self.next_id, "slot": slot, "event": event, "status": "pending", "created": t, "ciso": iso(t), "start": None,
             "dispatches": 0, "w": None, "end": None}
        self.next_id += 1
        self.runs.append(r)
        self.live.append(r)
        return r

    def api(self, me):
        sim = self

        class Api:
            def workflow_state(self):
                return "active"

            def list_runs(self):                                       # like gh run list -L 40
                return [{"databaseId": r["id"], "status": r["status"], "createdAt": r["ciso"]}
                        for r in sim.runs[-40:] if r["created"] <= sim.t - sim.stale_s or r["id"] == me["id"]]

            def job_started(self, rid):
                r = next(x for x in sim.runs if x["id"] == rid)
                return iso(r["start"]) if r["start"] is not None and r["status"] == "in_progress" else None

            def dispatch(self, slot, mode="collect"):
                me["dispatches"] += 1
                sim.create(sim.t, slot, "workflow_dispatch")
        return Api()

    def tick(self, t):
        self.t = t
        if t % 1800 == 420 and self.rnd.random() < self.cron_p:          # :07 / :37
            self.future.append((t + self.rnd.uniform(0, 2400), "a" if t % 3600 == 420 else "b", "schedule"))
        if self.manual_p and self.rnd.random() < self.manual_p:
            self.future.append((t, "a", "manual"))
        for ev in [e for e in self.future if e[0] <= t]:
            self.future.remove(ev)
            self.create(t, ev[1], ev[2])
        for slot in "ab":
            busy = any(r["slot"] == slot and r["status"] in ("queued", "in_progress") for r in self.live)
            pend = [r for r in self.live if r["slot"] == slot and r["status"] == "pending"]
            if not busy and pend:
                r = pend[0]
                r["status"], r["ready"] = "queued", t + self.rnd.uniform(5, 90)
                if self.slow_p and r["event"] == "workflow_dispatch" and self.rnd.random() < self.slow_p:
                    r["ready"] = t + self.rnd.uniform(1800, 4500)
        for r in list(self.live):
            if r["status"] == "queued" and t >= r["ready"]:
                r["status"], r["start"] = "in_progress", t
                r["log0"] = t + self.rnd.uniform(40, 120)                  # checkout, python, GTFS, seed
                dur = self.rnd.uniform(60, 4200) if self.rnd.random() < self.crash_p else 4200
                r["log1"] = r["log0"] + dur
                r["mdur"] = self.rnd.uniform(20, 240)
                r["merged"] = r["log1"] + r["mdur"]
                r["w"] = C.Watcher(self.api(r), r["id"], r["slot"], t + 20)
                r["crash"], r["plan1"] = dur < 4200, r["log1"]
                if self.hold:
                    r["h"] = C.Hold(self.api(r), r["id"], t + 20, after=3900, until=10200)
            if r["status"] == "in_progress":
                r["w"].step(t)
                if self.hold and not r["crash"] and not r.get("released"):
                    if t <= r["log1"]:
                        r["h"].step(t)                     # the watcher decides while the logger runs
                    if r["log1"] <= t:                     # the logger at (or past) its planned end
                        h = r["h"]
                        if h.hold and h.t is not None and t - h.t <= C.HOLD_STALE_S and t + 10 <= r["plan1"] + 5400:
                            r["log1"], r["merged"] = t + 10, t + 10 + r["mdur"]
                        else:
                            r["released"] = True
                duty = r["w"].state in C.WAITING and t < r["w"].deadline
                if (t >= r["merged"] and not duty) or t >= r["start"] + (185 if self.hold else 95) * 60:
                    r["status"], r["end"] = "completed", t
        self.live = [r for r in self.live if r["status"] != "completed"]

    def go(self, hours, first=True):
        if first:
            self.create(0, "a", "manual")
        for t in range(0, int(hours * 3600), 10):
            self.tick(t)
        return self

    def report(self, t_from, t_to):
        """-> (max running, max logging, fraction of time logging, longest gap s, runs started); 10 s bins."""
        n = int((t_to - t_from) // 10)
        run_d, log_d = [0] * (n + 1), [0] * (n + 1)

        def add(d, a, b):
            i, j = max(0, -(-int(a - t_from) // 10)), min(n, -(-int(b - t_from) // 10))
            if i < j:
                d[i] += 1
                d[j] -= 1
        started = [r for r in self.runs if r["start"] is not None]
        for r in started:
            end = r["end"] if r["end"] is not None else 1e18
            add(run_d, r["start"], min(end, t_to))
            add(log_d, r["log0"], min(r["log1"], end, t_to))
        mx_run = mx_log = covered = gap = longest = cr = cl = 0
        for i in range(n):
            cr, cl = cr + run_d[i], cl + log_d[i]
            mx_run, mx_log = max(mx_run, cr), max(mx_log, cl)
            if cl:
                covered, gap = covered + 1, 0
            else:
                gap += 10
                longest = max(longest, gap)
        return mx_run, mx_log, covered / n, longest, len(started)


@test
def simulation_bounded_and_gap_free():
    hours = 72
    worst_gap, cover, n_runs = 0, 1.0, []
    for seed in range(8):
        for cron_p in (0.0, 0.1, 1.0):
            s = Sim(seed, cron_p=cron_p).go(hours)
            mx_run, mx_log, frac, longest, started = s.report(600, hours * 3600 - 600)
            assert mx_run <= 2 and mx_log <= 2, (seed, cron_p, mx_run, mx_log)
            assert all(r["dispatches"] <= 1 for r in s.runs)
            crons = sum(1 for r in s.runs if r["event"] == "schedule")
            assert started <= hours * 3600 / 2400 + crons + 2, (seed, cron_p, started, crons)   # a chain, not a tree
            assert started >= hours * 3600 / 2700, (seed, cron_p, started)                      # and it stays alive
            worst_gap, cover = max(worst_gap, longest), min(cover, frac)
            n_runs.append(started)
    print(f"    {len(n_runs)} x 72 h: {min(n_runs)}-{max(n_runs)} runs each, worst gap {worst_gap / 60:.1f} min, "
          f"worst coverage {cover:.2%}")
    assert cover >= 0.995 and worst_gap <= 8 * 60, (cover, worst_gap)


@test
def simulation_stress_crashes_manual_dispatches_stale_api():
    """Loggers that crash early, random manual dispatches, a slow API view: still <= 2 runs, no blow-up."""
    hours = 48
    for seed in range(4):
        s = Sim(seed, cron_p=0.5, crash_p=0.2, manual_p=0.002, stale_s=60).go(hours)
        mx_run, mx_log, frac, longest, started = s.report(600, hours * 3600 - 600)
        assert mx_run <= 2 and mx_log <= 2, (seed, mx_run, mx_log)
        assert all(r["dispatches"] <= 1 for r in s.runs)
        chained = sum(1 for r in s.runs if r["event"] == "workflow_dispatch")
        assert chained <= hours * 3600 / 2400 + 2, (seed, chained)


@test
def simulation_a_queued_successor_is_bridged_by_the_hold():
    """DC-028: GitHub kept a dispatched run queued 75 min. Without the hold such a delay leaves a gap of up to 45 min
    (the old run stops at its 70); with it the old run logs on until the new one runs: still <= 2 runs, no extra
    dispatches, gap-free."""
    hours = 72
    worst_old = worst_new = 0
    cover_new, held = 1.0, 0
    for seed in range(6):
        old = Sim(seed, cron_p=0.1, slow_p=0.15).go(hours)
        worst_old = max(worst_old, old.report(600, hours * 3600 - 600)[3])
        s = Sim(seed, cron_p=0.1, slow_p=0.15, hold=True).go(hours)
        mx_run, mx_log, frac, longest, started = s.report(600, hours * 3600 - 600)
        assert mx_run <= 2 and mx_log <= 2, (seed, mx_run, mx_log)
        assert all(r["dispatches"] <= 1 for r in s.runs)
        crons = sum(1 for r in s.runs if r["event"] == "schedule")
        assert started <= hours * 3600 / 2400 + crons + 2, (seed, started, crons)
        worst_new, cover_new = max(worst_new, longest), min(cover_new, frac)
        held += sum(1 for r in s.runs if r.get("plan1") is not None and r["log1"] > r["plan1"] + 120)
    print(f"    queued successors: worst gap {worst_old / 60:.1f} min without the hold, {worst_new / 60:.1f} min with it "
          f"({held} runs held), worst coverage {cover_new:.2%}")
    assert worst_old >= 20 * 60, worst_old                     # the simulation does produce the DC-028 gap
    assert held and worst_new <= 4 * 60 and cover_new >= 0.995, (held, worst_new, cover_new)
    # without slow queues the hold changes nothing: every run stops at its planned end
    s = Sim(1, cron_p=0.1, hold=True).go(48)
    assert not any(r.get("plan1") is not None and r["log1"] > r["plan1"] + 120 for r in s.runs)


# ------------------------------------------------------------------ only while buses run (2026-10-18)
import service_gate as G


@test
def watcher_hands_over_to_an_idle_run_as_soon_as_its_logger_stops():
    T = 1_800_000_000
    api = FakeApi([run(7, "in_progress", T)])
    idle = {"stop": False}
    w = C.Watcher(api, 7, "a", T, choose=lambda now: ("sleep", "no live bus"), early=lambda now: idle["stop"])
    drive(w, T, T + 1790)
    assert not api.dispatched and w.state == "sleeping"
    idle["stop"] = True
    drive(w, T + 1800, T + 1900)
    assert api.dispatched == ["b"] and api.modes == ["sleep"] and "idle" in w.why, (api.modes, w.why)
    api = FakeApi([run(8, "in_progress", T)])                       # no choose: the next run collects
    drive(C.Watcher(api, 8, "a", T), T, T + 9000)
    assert api.modes == ["collect"]


@test
def live_choice_collects_when_unsure_and_follows_the_logger_otherwise():
    d = Path(tempfile.mkdtemp(prefix="sb-live-"))
    p = d / "live.json"
    choose, early = C.live_choice(str(p), None)
    T = 1_800_000_000
    assert choose(T)[0] == "collect" and not early(T)                                   # no file yet
    p.write_text(json.dumps({"t": T, "started": T - 3600, "last_bus": T - 2400, "last_ok": T}), encoding="utf-8")
    assert choose(T + 60)[0] == "sleep"                                                 # 41 min without a bus
    assert choose(T + 600)[0] == "collect"                                              # stale: the logger hangs
    p.write_text(json.dumps({"t": T, "started": T - 3600, "last_bus": T - 600, "last_ok": T}), encoding="utf-8")
    assert choose(T + 60)[0] == "collect"
    p.write_text(json.dumps({"t": T, "started": T - 3600, "last_bus": T - 2400, "last_ok": T, "idle_stop": "x"}),
                 encoding="utf-8")
    assert early(T) and choose(T + 900)[0] == "sleep"                                  # stopped on purpose
    p.write_text("{oops", encoding="utf-8")
    assert choose(T)[0] == "collect" and not early(T)
    done = d / "logger.json"                                                            # the logger exited
    choose, early = C.live_choice(str(p), None, done_path=str(done))
    p.write_text(json.dumps({"t": T, "started": T - 600, "last_bus": T - 60, "last_ok": T}), encoding="utf-8")
    assert not early(T) and choose(T)[0] == "collect"
    done.write_text("{}", encoding="utf-8")
    m, why = choose(T + 30)
    assert early(T) and m == "collect" and "ended early" in why, why


def drive_sleeper(s, t0, t1, step=10):
    return drive(s, t0, t1, step)


@test
def sleeper_wakes_a_collect_run_when_buses_report():
    T = 1_800_000_000
    api = FakeApi([run(7, "in_progress", T)])
    calls = []

    def gate(now):
        calls.append(now)
        return ("collect", "2 buses reporting live") if now >= T + 3600 else ("sleep", "no live bus")
    s = C.Sleeper(api, 7, "a", T, gate)
    drive_sleeper(s, T, T + 3590)
    assert not api.dispatched and s.state == "idle" and len(calls) == 30, (s.state, len(calls))   # every 2 min
    drive_sleeper(s, T + 3600, T + 4000)
    assert api.dispatched == ["b"] and api.modes == ["collect"] and s.state == "done:dispatched", (api.modes, s.state)
    assert s.woke and s.woke[0] <= T + 3600 + 120


@test
def sleeper_waits_for_an_older_run_then_starts_the_collect_run():
    T = 1_800_000_000
    older = dict(run(6, "in_progress", T - 2400), job=iso(T - 2400))
    api = FakeApi([older, dict(run(7, "in_progress", T), job=iso(T))])
    s = C.Sleeper(api, 7, "a", T, lambda now: ("collect", "bus"))
    drive_sleeper(s, T, T + 600)
    assert s.state == "leader" and not api.dispatched, s.state
    older["status"] = "completed"
    drive_sleeper(s, T + 610, T + 1200)
    assert api.modes == ["collect"]


@test
def sleeper_hands_over_to_the_next_idle_run_before_its_time_limit():
    T = 1_800_000_000
    api = FakeApi([run(7, "in_progress", T)])
    s = C.Sleeper(api, 7, "b", T, lambda now: ("sleep", "no live bus"))
    drive_sleeper(s, T, T + 20390)
    assert not api.dispatched
    drive_sleeper(s, T + 20400, T + 21000)
    assert api.dispatched == ["a"] and api.modes == ["sleep"] and "idle run" in s.why, s.why


@test
def sleeper_ends_as_follower_when_a_newer_run_leads_and_obeys_the_kill_switches():
    T = 1_800_000_000
    runs = [dict(run(7, "in_progress", T), job=iso(T))]
    api = FakeApi(runs)
    s = C.Sleeper(api, 7, "a", T, lambda now: ("sleep", "no live bus"))
    drive_sleeper(s, T, T + 900)
    assert s.state == "idle"
    runs.append(dict(run(9, "in_progress", T + 1000), job=iso(T + 1000)))         # a cron run started collecting
    drive_sleeper(s, T + 910, T + 2000)
    assert s.state == "done:follower" and not api.dispatched, s.state
    s = C.Sleeper(FakeApi([run(7, "in_progress", T)]), 7, "a", T, lambda now: ("collect", "x"), enabled=False)
    assert s.done and s.state == "done:off"
    api = FakeApi([run(7, "in_progress", T)], state="disabled_manually")
    s = C.Sleeper(api, 7, "a", T, lambda now: ("collect", "x"))
    drive_sleeper(s, T, T + 600)
    assert s.state == "done:off" and not api.dispatched

    def broken(now):
        raise ValueError("bad schedule")
    api = FakeApi([run(7, "in_progress", T)])
    drive_sleeper(C.Sleeper(api, 7, "a", T, broken), T, T + 600)                  # a gate bug: collect
    assert api.modes == ["collect"]


@test
def an_auto_run_with_no_bus_carries_the_chain_after_an_older_run():
    """2026-10-18 handover: a collector of the old code started an auto run and was done; the auto run found no bus.
    It must not just end (the chain would die with the older run): it idles itself and hands over at 75 min."""
    T = 1_800_000_000
    older = dict(run(6, "in_progress", T - 2400), job=iso(T - 2400))
    api = FakeApi([older, dict(run(7, "in_progress", T), job=iso(T))])
    s = C.Sleeper(api, 7, "b", T, lambda now: ("sleep", "no live bus"), until=4500, hard=5100)
    drive_sleeper(s, T, T + 1800)
    assert s.state == "idle" and not api.dispatched, s.state
    older["status"] = "completed"
    drive_sleeper(s, T + 1810, T + 5100)
    assert api.dispatched == ["a"] and api.modes == ["sleep"] and s.state == "done:dispatched", (api.modes, s.state)


@test
def gate_command_auto_idles_itself_without_a_bus():
    import io, contextlib
    d = Path(tempfile.mkdtemp(prefix="sb-gate-"))
    out, svc = d / "out.txt", d / "service.json"
    svc.write_text("{}", encoding="utf-8")
    old_probe, old_env = C.G.probe, {k: os.environ.get(k) for k in ("GITHUB_OUTPUT", "COLLECT_CHAIN")}
    os.environ["GITHUB_OUTPUT"] = str(out)
    os.environ.pop("COLLECT_CHAIN", None)
    try:
        for buses, want in ((0, "sleep"), (2, "collect")):
            C.G.probe = lambda b=buses: (True, b)
            out.write_text("", encoding="utf-8")
            with contextlib.redirect_stdout(io.StringIO()):
                assert C.main(["gate", "--mode", "auto", "--slot", "a", "--service", str(svc)]) == 0
            assert out.read_text(encoding="utf-8").strip() == f"mode={want}", (buses, out.read_text(encoding="utf-8"))
        os.environ["COLLECT_CHAIN"] = "off"
        C.G.probe = lambda: (True, 0)
        out.write_text("", encoding="utf-8")
        with contextlib.redirect_stdout(io.StringIO()):
            C.main(["gate", "--mode", "auto", "--slot", "a", "--service", str(svc)])
        assert out.read_text(encoding="utf-8").strip() == "mode=none"
    finally:
        C.G.probe = old_probe
        for k, v in old_env.items():
            if v is None:
                os.environ.pop(k, None)
            else:
                os.environ[k] = v


@test
def a_backstop_stands_down_next_to_a_collect_run_that_just_started():
    # DC-027 item 9: on Nov 13 the 3:54 AM backstop, parked behind the night's idle run, started at 4:16 next to the
    # collect run the idle run had just started; both logged 70 min, ended together, and nothing logged 5:26:46 to 5:28:15.
    T = 1_800_000_000

    class Api:
        def __init__(self, runs, fail=False):
            self.runs, self.fail = runs, fail

        def list_runs(self):
            if self.fail:
                raise RuntimeError("HTTP 502")
            return self.runs

        def job_started(self, rid):
            return next((r.get("job") for r in self.runs if r["databaseId"] == rid), None)

    def r(i, title, job, status="in_progress"):
        return {"databaseId": i, "status": status, "displayTitle": title, "job": iso(job) if job else None}
    me = r(9, "Collect ground truth (backstop: collect or idle)", T)
    assert C.collect_twin(Api([me, r(8, C.COLLECT_TITLE, T - 4)]), 9, T) == (8, 4)
    assert C.collect_twin(Api([me, r(8, C.COLLECT_TITLE, T - 299)]), 9, T)[0] == 8
    assert C.collect_twin(Api([me, r(8, C.COLLECT_TITLE, T - 301)]), 9, T) is None      # an ordinary overlap
    assert C.collect_twin(Api([me, r(8, "Collector idle: no buses running (checks the feed every 2 min)", T - 4)]), 9, T) is None
    assert C.collect_twin(Api([me, r(8, "Collect ground truth (backstop: collect or idle)", T - 4)]), 9, T) is None
    # two backstops that start together (DC-032, Nov 28 3:15 PM): the later one stands down, the earlier one collects
    bs = C.BACKSTOP_TITLE
    assert C.collect_twin(Api([me, r(8, bs, T - 25)]), 9, T, mine=T) == (8, 25)
    assert C.collect_twin(Api([r(8, bs, T - 25), me]), 8, T - 25 + 40, mine=T - 25) is None      # the earlier one
    assert C.collect_twin(Api([me, r(8, bs, T)]), 9, T, mine=T) == (8, 0)                       # same second: lower id
    assert C.collect_twin(Api([r(8, bs, T), me]), 8, T, mine=T) is None
    assert C.collect_twin(Api([me, r(8, bs, T - 301)]), 9, T, mine=T) is None                    # an ordinary overlap
    assert C.collect_twin(Api([me, r(8, bs, None, "pending")]), 9, T, mine=T) is None            # still parked
    assert C.collect_twin(Api([me, r(8, "Collect ground truth (manual: collect or idle)", T - 25)]), 9, T, mine=T) is None
    assert C.collect_twin(Api([me, r(8, C.COLLECT_TITLE, None, "queued")]), 9, T) is None
    assert C.collect_twin(Api([me, r(8, C.COLLECT_TITLE, T - 4, "completed")]), 9, T) is None
    assert C.collect_twin(Api([r(9, C.COLLECT_TITLE, T - 4)]), 9, T) is None             # never myself
    assert C.collect_twin(Api([me, r(8, C.COLLECT_TITLE, T - 4)], fail=True), 9, T) is None   # unsure: collect
    # the gate command: an auto run with buses about to run stands down next to the twin, collects without one
    import io, contextlib
    d = Path(tempfile.mkdtemp(prefix="sb-gate-twin-"))
    out, svc = d / "out.txt", d / "service.json"
    svc.write_text("{}", encoding="utf-8")
    old = C.G.probe, C.GhApi, {k: os.environ.get(k) for k in ("GITHUB_OUTPUT", "COLLECT_CHAIN", "GITHUB_RUN_ID")}
    os.environ.update(GITHUB_OUTPUT=str(out), GITHUB_RUN_ID="9")
    os.environ.pop("COLLECT_CHAIN", None)
    C.G.probe = lambda: (True, 2)
    try:
        for others, want in (([r(8, C.COLLECT_TITLE, int(time.time()) - 20)], "none"), ([], "collect"),
                             ([r(8, C.COLLECT_TITLE, int(time.time()) - 2400)], "collect")):
            C.GhApi = lambda repo, ref="main", rs=others: Api([me, *rs])
            out.write_text("", encoding="utf-8")
            buf = io.StringIO()
            with contextlib.redirect_stdout(buf):
                assert C.main(["gate", "--mode", "auto", "--slot", "b", "--service", str(svc)]) == 0
            assert out.read_text(encoding="utf-8").strip() == f"mode={want}", (others, buf.getvalue())
        out.write_text("", encoding="utf-8")                                        # an explicit mode is kept
        C.GhApi = lambda repo, ref="main": Api([me, r(8, C.COLLECT_TITLE, int(time.time()) - 20)])
        with contextlib.redirect_stdout(io.StringIO()):
            C.main(["gate", "--mode", "collect", "--slot", "b", "--service", str(svc)])
        assert out.read_text(encoding="utf-8").strip() == "mode=collect"
    finally:
        C.G.probe, C.GhApi = old[0], old[1]
        for k, v in old[2].items():
            if v is None:
                os.environ.pop(k, None)
            else:
                os.environ[k] = v


@test
def live_gate_wakes_on_a_changed_service_alert():
    sigs = ["A", "A", "B"]
    gate = C.live_gate(None, probe=lambda: (True, 0), alerts=lambda: sigs.pop(0), every_alerts=600)
    T = 1_800_000_000
    assert gate(T)[0] == "sleep"            # baseline A
    assert gate(T + 120)[0] == "sleep"      # not due
    assert gate(T + 600)[0] == "sleep"      # A again
    m, why = gate(T + 1200)
    assert m == "collect" and "alerts changed" in why, why
    gate = C.live_gate(None, probe=lambda: (True, 2))
    assert gate(T)[0] == "collect"


@test
def gate_command_keeps_an_explicit_mode_and_writes_the_step_output():
    import io, contextlib
    d = Path(tempfile.mkdtemp(prefix="sb-gate-"))
    out = d / "out.txt"
    old = os.environ.get("GITHUB_OUTPUT")
    os.environ["GITHUB_OUTPUT"] = str(out)
    try:
        buf = io.StringIO()
        with contextlib.redirect_stdout(buf):
            assert C.main(["gate", "--mode", "sleep", "--slot", "a"]) == 0
        assert out.read_text(encoding="utf-8").strip() == "mode=sleep", out.read_text(encoding="utf-8")
    finally:
        if old is None:
            os.environ.pop("GITHUB_OUTPUT", None)
        else:
            os.environ["GITHUB_OUTPUT"] = old


class GatedSim:
    """A week of GitHub Actions with the gate: buses report on a weekday / weekend pattern (with a surprise
    night bus) unlike the timetable (night routes 'until 4:29', a weekend route that never runs), Passio answers
    empty on 35% of reads, crons fire rarely and late. Collect runs: 70 min logging that stops when the Activity
    says idle, Watcher with choose/early. Idle runs: Sleeper with a probing gate. Auto (cron) runs gate first.
    slow_p / hold as in Sim (DC-028): a dispatched run waits 30 to 75 min in GitHub's queue; a collect run's logger
    holds past its 70 min while no other run logs (rule 7), job limit 185 min."""

    BASE = int(datetime(2026, 10, 19, tzinfo=G.CT).timestamp())          # a Monday, 00:00 Chicago

    def __init__(self, seed, cron_p=0.1, empty_p=0.35, crash_p=0.0, lockstep=True, slow_p=0.0, hold=False):
        self.rnd, self.cron_p, self.empty_p, self.crash_p = random.Random(seed), cron_p, empty_p, crash_p
        self.slow_p, self.hold = slow_p, hold
        self.lockstep, self.stood_down = lockstep, 0
        self.runs, self.live, self.future, self.next_id, self.t = [], [], [], 1, 0
        week = ("mon", "tue", "wed", "thu", "fri", "sat", "sun")
        self.service = {"routes": {
            "D": {"days": {k: {"spans": [["05:00", "10:15"]]} for k in week[:5]}, "exceptions": []},
            "F": {"days": {k: {"spans": [["05:00", "20:55"]]} for k in week}, "exceptions": []},
            "N": {"days": {k: {"spans": [["16:00", "28:29"]]} for k in week}, "exceptions": []}}}
        self.spans = sorted(x for k in range(-1, 9) for x in G.day_spans(
            self.service, (datetime.fromtimestamp(self.BASE, G.CT) + timedelta(days=k)).date()))

    def buses(self, t):
        """Live buses at sim time t (s from Monday 00:00)."""
        day, m = int(t // 86400), (t % 86400) / 60
        prev = (day - 1) % 7
        if (day % 7) < 5 and 4 * 60 + 50 <= m:
            return 3
        if (day % 7) >= 5 and 15 * 60 + 50 <= m:
            return 2
        if m < 40 and day > 0:                                               # until 00:40 every night
            return 1
        if day % 7 == 3 and 2 * 60 + 40 <= m < 3 * 60 + 50:                  # Thursday: a night bus at 2:40
            return 1
        return 0

    def read(self, t):
        return 0 if self.rnd.random() < self.empty_p else self.buses(t)

    def probe(self):
        for _ in range(3):
            n = self.read(self.t)
            if n:
                return True, n
        return True, 0

    def create(self, t, slot, event, mode):
        for o in self.live:
            if o["slot"] == slot and o["status"] == "pending":
                o["status"], o["end"] = "completed", t
        r = {"id": self.next_id, "slot": slot, "event": event, "mode": mode, "status": "pending", "created": t,
             "ciso": iso(t), "start": None, "dispatches": 0, "end": None, "log0": None, "log1": None,
             "title": {"collect": C.COLLECT_TITLE, "sleep": "Collector idle: no buses running"}.get(
                 mode, "Collect ground truth (backstop: collect or idle)")}
        self.next_id += 1
        self.runs.append(r)
        self.live.append(r)

    def api(self, me):
        sim = self

        class Api:
            def workflow_state(self):
                return "active"

            def list_runs(self):
                return [{"databaseId": r["id"], "status": r["status"], "createdAt": r["ciso"], "displayTitle": r["title"]}
                        for r in sim.runs[-40:]]

            def job_started(self, rid):
                r = next(x for x in sim.runs if x["id"] == rid)
                return iso(r["start"]) if r["start"] is not None and r["status"] == "in_progress" else None

            def dispatch(self, slot, mode="collect"):
                me["dispatches"] += 1
                sim.create(sim.t, slot, "workflow_dispatch", mode)
        return Api()

    def gate(self, now):
        ok, n = self.probe()
        v = G.decide(self.BASE + now, self.spans, None, ok, n)
        return v.mode, v.why

    def begin(self, r, t):
        r["status"], r["start"] = "in_progress", t
        limits = {}
        if r["mode"] == "auto":                    # an auto run with no bus becomes a short idle run itself
            mode, _ = self.gate(t)
            if mode == "collect" and self.lockstep and C.collect_twin(self.api(r), r["id"], t, mine=t):
                r["mode"], r["status"], r["end"] = "none", "completed", t        # rule 5: the twin carries the chain
                self.stood_down += 1
                return
            r["mode"] = mode
            limits = {"until": 4500, "hard": 5100}
            r["job_limit"] = 95 * 60
        if r["mode"] == "sleep":
            r["w"] = C.Sleeper(self.api(r), r["id"], r["slot"], t + 15, lambda now: self.gate(now), **limits)
            return
        r["log0"] = t + self.rnd.uniform(40, 120)
        r["log_cap"] = r["log0"] + (self.rnd.uniform(60, 4200) if self.rnd.random() < self.crash_p else 4200)
        r["act"], r["idle"] = None, False
        if self.hold:
            r["h"] = C.Hold(self.api(r), r["id"], t + 20, after=3900, until=10200)
        sim = self

        def choose(now):
            if r["act"] is None or (r["log1"] is not None and not r["idle"]):
                return "collect", "no logger status, or the logger ended early"
            v = r["act"].verdict(sim.BASE + now)
            return v.mode, v.why
        r["w"] = C.Watcher(self.api(r), r["id"], r["slot"], t + 20, choose=choose,
                           early=lambda now: r["idle"] or r["log1"] is not None)

    def tick(self, t):
        self.t = t
        if t % 1800 == 420 and self.rnd.random() < self.cron_p:
            self.future.append((t + self.rnd.uniform(0, 2400), "a" if t % 3600 == 420 else "b"))
        for ev in [e for e in self.future if e[0] <= t]:
            self.future.remove(ev)
            self.create(t, ev[1], "schedule", "auto")
        for slot in "ab":
            busy = any(r["slot"] == slot and r["status"] in ("queued", "in_progress") for r in self.live)
            pend = [r for r in self.live if r["slot"] == slot and r["status"] == "pending"]
            if not busy and pend:
                pend[0]["status"], pend[0]["ready"] = "queued", t + self.rnd.uniform(5, 90)
                if self.slow_p and pend[0]["event"] == "workflow_dispatch" and self.rnd.random() < self.slow_p:
                    pend[0]["ready"] = t + self.rnd.uniform(1800, 4500)
        for r in list(self.live):
            if r["status"] == "queued" and t >= r["ready"]:
                self.begin(r, t)
            if r["status"] != "in_progress":
                continue
            r["w"].step(t)
            if r["mode"] == "sleep":
                if r["w"].done or t >= r["start"] + r.get("job_limit", 355 * 60):
                    r["status"], r["end"] = "completed", t
                continue
            if r["log1"] is None and t >= r["log0"]:                       # logging (10 s polls)
                if r["act"] is None:
                    r["act"], r["gate_at"] = G.Activity(self.BASE + t, self.spans), t + 60
                r["act"].saw(self.BASE + t, {"fresh": self.read(t)})
                if t >= r["gate_at"]:
                    r["gate_at"] = t + 60
                    if r["act"].verdict(self.BASE + t).mode == "sleep":
                        r["idle"], r["log1"] = True, t
                if r["log1"] is None and self.hold:
                    r["h"].step(t)                                         # the watcher decides while it logs
                if r["log1"] is None and t >= r["log_cap"]:
                    h, planned = r.get("h"), r["log_cap"] >= r["log0"] + 4200      # not a crash
                    if not (h and planned and h.hold and h.t is not None and t - h.t <= C.HOLD_STALE_S
                            and t < r["log0"] + 4200 + 5400):
                        r["log1"] = t
                if r["log1"] is not None:
                    r["merged"] = r["log1"] + self.rnd.uniform(20, 240)
            duty = r["w"].state in C.WAITING and t < r["w"].deadline
            if (r["log1"] is not None and t >= r["merged"] and not duty) or t >= r["start"] + (185 if self.hold else 95) * 60:
                if r["log1"] is None and r["log0"] is not None and t >= r["log0"]:
                    r["log1"] = t
                r["status"], r["end"] = "completed", t
        self.live = [r for r in self.live if r["status"] != "completed"]

    def go(self, hours):
        self.create(0, "a", "manual", "auto")
        for t in range(0, int(hours * 3600), 10):
            self.tick(t)
        return self

    def report(self, t_to):
        """-> dict: bus time covered, worst gap while buses run, logging hours, runner hours, max running."""
        n = int(t_to // 10)
        log_d, run_d = [0] * (n + 2), [0] * (n + 2)
        for r in self.runs:
            if r["start"] is None:
                continue
            end = r["end"] if r["end"] is not None else t_to
            run_d[int(r["start"] // 10)] += 1
            run_d[min(n, int(end // 10))] -= 1
            if r.get("log0") is not None:
                l1 = r["log1"] if r["log1"] is not None else end
                if l1 > r["log0"]:
                    log_d[int(r["log0"] // 10)] += 1
                    log_d[min(n, int(l1 // 10))] -= 1
        cl = cr = bus_bins = covered = gap = worst = mx = log_bins = run_bins = 0
        for i in range(n):
            cl, cr = cl + log_d[i], cr + run_d[i]
            mx, log_bins, run_bins = max(mx, cr), log_bins + cl, run_bins + cr
            if self.buses(i * 10):
                bus_bins += 1
                if cl:
                    covered, gap = covered + 1, 0
                else:
                    gap += 10
                    worst = max(worst, gap)
            else:
                gap = 0
        return {"bus_cover": covered / max(1, bus_bins), "worst_gap": worst, "log_h": log_bins / 360,
                "run_h": run_bins / 360, "bus_h": bus_bins / 360, "max_running": mx}


from datetime import timedelta


@test
def simulation_a_week_collects_every_bus_and_idles_otherwise():
    hours = 7 * 24
    worst, cover, ratio = 0, 1.0, []
    for seed in range(4):
        for cron_p in (0.0, 0.1):
            s = GatedSim(seed, cron_p=cron_p).go(hours)
            rep = s.report(hours * 3600)
            assert rep["max_running"] <= 2, (seed, rep)
            assert all(r["dispatches"] <= 1 for r in s.runs), seed
            worst, cover = max(worst, rep["worst_gap"]), min(cover, rep["bus_cover"])
            ratio.append(rep["log_h"] / rep["bus_h"])
            alive = [r for r in s.runs if r["start"] is not None and r["start"] > hours * 3600 - 6 * 3600]
            assert alive, (seed, cron_p, "the chain died")
    print(f"    8 x 1 week: buses {rep['bus_h']:.0f} h, logging {min(ratio):.2f}-{max(ratio):.2f} x the bus time "
          f"(before: ~{1.75 * hours / rep['bus_h']:.2f} x), runners {rep['run_h']:.0f} h of {hours * 1.75:.0f}, "
          f"worst gap while buses run {worst / 60:.1f} min, bus time covered >= {cover:.2%}")
    assert cover >= 0.995 and worst <= 8 * 60, (cover, worst)
    assert max(ratio) < 2.1, ratio


@test
def simulation_gated_with_crashing_loggers_stays_bounded():
    for seed in range(3):
        s = GatedSim(seed, cron_p=0.5, crash_p=0.2).go(72)
        rep = s.report(72 * 3600)
        assert rep["max_running"] <= 2 and all(r["dispatches"] <= 1 for r in s.runs), (seed, rep)
        assert rep["bus_cover"] >= 0.97, (seed, rep)


@test
def simulation_a_week_with_the_hold_idle_runs_and_slow_queues():
    """Rule 7 next to idle runs (DC-028). With GitHub starting runs on time the hold changes nothing: no run holds, the
    same coverage (a first version that let go only for a LOGGING run deadlocked next to a cron backstop that had become
    an idle run: worst gap 6 -> 160 min). With 10% of dispatched runs queued 30 to 75 min (46 x the real rate, Oct 28 to
    Nov 16) it lifts the bus time covered; what is left is the accepted idle-to-collect hand-over case."""
    hours, held_n, lines = 7 * 24, lambda s: sum(1 for x in s.runs if x.get("log0") is not None and x["log1"] is not None
                                                 and x["log1"] > x["log_cap"] + 120), []
    for seed in range(2):
        base, hold = (GatedSim(seed, cron_p=0.1, hold=h).go(hours).report(hours * 3600) for h in (False, True))
        assert hold == base, (seed, base, hold)                       # identical week: the hold never fired
        slow0 = GatedSim(seed, cron_p=0.1, slow_p=0.1).go(hours)
        slow1 = GatedSim(seed, cron_p=0.1, slow_p=0.1, hold=True).go(hours)
        r0, r1 = slow0.report(hours * 3600), slow1.report(hours * 3600)
        assert r1["max_running"] <= 2 and all(r["dispatches"] <= 1 for r in slow1.runs), (seed, r1)
        assert held_n(slow1) >= 5 and r1["bus_cover"] >= max(0.99, r0["bus_cover"] + 0.02), (seed, r0, r1)
        lines.append(f"{r0['bus_cover']:.1%} -> {r1['bus_cover']:.1%} ({held_n(slow1)} held)")
    print(f"    slow queues, bus time covered without -> with the hold: {'; '.join(lines)}")


def main():
    fails = 0
    for fn in TESTS:
        try:
            fn()
            print("pass", fn.__name__)
        except Exception:
            fails += 1
            print("FAIL", fn.__name__)
            traceback.print_exc()
    print(f"{'ok' if not fails else 'FAILED'} {len(TESTS) - fails}/{len(TESTS)} tests")
    sys.exit(1 if fails else 0)


if __name__ == "__main__":
    main()
