#!/usr/bin/env python3
"""Asserts on the Python half of E34 (est_vs_filler.py): rebuilding the trip updates and the bus report a phone had at a
moment, and reading what the app shows from eta.js's answer. The JS half is the shipped web/js/core/eta.js itself.
  python experiments/routeknower/E34-scripts/test_est_vs_filler.py   -> prints 'ok N tests', exits 1 on failure"""
import gzip, json, sys, tempfile, traceback
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent))
import est_vs_filler as E

T = 1795200000


def upd(entries):
    """[(veh, trip, stop, seen, last, made, pred, seq)] -> load_pred_updates-shaped dict."""
    out = {}
    for veh, trip, stop, seen, last, made, pred, seq in entries:
        out.setdefault((veh, trip, stop), []).append((seen, last, made, pred, seq))
    return out


def test_newest_update_per_trip_on_display():
    u = E.Updates(upd([
        ("V", "T1", "A", T, T + 50, T, T + 300, 1), ("V", "T1", "B", T, T + 50, T, T + 302, 2),
        ("V", "T1", "A", T + 60, T + 200, T + 60, T + 280, 1), ("V", "T1", "B", T + 60, T + 200, T + 60, T + 400, 2),
        ("V", "T2", "C", T + 10, T + 200, T + 10, T + 900, 1),
        ("W", "T1", "A", T, T + 200, T, T + 5, 1)]))
    got = sorted(u.shown_updates("V", T + 30))
    assert got == [("T1", T, [(1, "A", T + 300), (2, "B", T + 302)]), ("T2", T + 10, [(1, "C", T + 900)])], got
    got = dict((t, ent) for t, m, ent in u.shown_updates("V", T + 120))
    assert got["T1"] == [(1, "A", T + 280), (2, "B", T + 400)], got        # the newer update replaced the older
    assert u.shown_updates("V", T - 1) == [] and u.shown_updates("X", T) == []


def test_display_grace_and_versions():
    # an update last seen more than SHOW_GRACE_S before the moment is gone; Passio changed B's time and kept the
    # timestamp: the version first seen last (by the moment) is the one shown
    u = E.Updates(upd([("V", "T1", "A", T, T + 10, T, T + 300, 1),
                       ("V", "T1", "B", T, T + 100, T, T + 310, 2), ("V", "T1", "B", T + 40, T + 100, T, T + 350, 2)]))
    got = u.shown_updates("V", T + 60)
    assert got == [("T1", T, [(1, "A", T + 300), (2, "B", T + 350)])], got
    assert u.shown_updates("V", T + 10 + E.L.SHOW_GRACE_S + 1)[0][2] == [(2, "B", T + 350)]


def test_reports_deduped_and_sorted():
    d = Path(tempfile.mkdtemp(prefix="sb-e34-"))
    p = d / "raw-polls-2026-11-20.jsonl.gz"
    v = lambda vt, lat: ["V", "T1", "R", lat, -87.6, 90, 3.0, 4, "S4", 2, vt]
    with gzip.open(p, "wt", encoding="utf-8") as f:
        for poll in ({"t": T + 20, "v": [v(T + 20, 41.8)]}, {"t": T + 10, "v": [v(T + 10, 41.7), v(T + 20, 41.8)]},
                     {"t": T + 30, "v": []}):
            f.write(json.dumps(poll) + "\n")
    got = E.load_reports([p], T, T + 100)
    assert [x[0] for x in got["V"]] == [T + 10, T + 20], got
    assert got["V"][0] == (T + 10, 41.7, -87.6, "S4", "R", "T1", 4, 2, 90, 3.0), got
    # a service day also reads the day before's file (its night service and early updates)
    assert E.day_files(d, "raw-polls", "2026-11-20") == [p] and E.day_files(d, "raw-polls", "2026-11-21") == [p]
    assert E.day_files(d, "raw-polls", "2026-11-22") == []


def test_what_the_app_shows():
    x = {"lead": 300, "cap": 10, "ship": (240, False, 1), "v": (660, False, 3), "w": (659, False, 3), "l": (900, True, 0)}
    assert E.app_view(x, "ship") == ("est", -60)
    assert E.app_view(x, "v") == ("far", None)                  # 11 min ahead: "3 stops away, Not live"
    assert E.app_view(x, "w") == ("est", 359)                   # 10 min 59 s still shows "~10 min"
    assert E.app_view(x, "v", cap=False) == ("est", 360)
    assert E.app_view(x, "l") == ("live", 600)                  # a live time is shown however far
    assert E.app_view({"lead": 60, "x": None}, "x") == ("none", None)


def test_goal_share_pools_days():
    b, late, late2, n = E.goal_share({"d1": [0, 100], "d2": [-30, 700]}, 300)
    assert n == 4 and late == 0.5 and late2 == 0.25 and abs(b - 2 / 3) < 1e-9, (b, late, late2, n)


TESTS = [v for k, v in dict(globals()).items() if k.startswith("test_")]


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
