#!/usr/bin/env python3
"""Asserts on tools/data_breakdown.py (how much the collector gathered, as markdown tables) on a small synthetic data
branch: service days, weeks and medians, a break set apart, lines, sources, Passio times, predictions by lead, the
other files, the coverage tables, and reading the same data from a folder or a git ref.
  python tools/test_data_breakdown.py        -> prints 'ok N tests', exits 1 on failure"""
import json
import subprocess
import sys
import tempfile
import traceback
from datetime import date, datetime, timedelta, timezone
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent))
import data_breakdown as DB
from arrivals_lib import COLUMNS

CT = timezone(timedelta(hours=-6))       # the fixture's days are in November after the switch to CST
PRED_COLS = ["epoch", "local_time", "route_id", "route_name", "trip_id", "vehicle_id", "stop_id", "stop_name",
             "stop_index", "lead_target_s", "pred_epoch", "pred_made_epoch", "pred_lead_s", "pred_minus_actual_s",
             "pred_seen_epoch"]
CAL = [(date(2026, 11, 26), date(2026, 11, 26), "holiday", "Thanksgiving Day"),
       (date(2026, 11, 21), date(2026, 11, 29), "break", "Thanksgiving Break")]


def ep(local):
    return int(datetime.fromisoformat(local).replace(tzinfo=CT).timestamp())


def arow(local, route="East", veh="V1", stop="S1", trip="T1", source="transition", pred=True):
    r = {c: "" for c in COLUMNS}
    r.update(epoch=str(ep(local)), local_time=local, route_id={"East": "1077", "North": "1075"}[route], route_name=route,
             trip_id=trip if source != "gps" else "", vehicle_id=veh, stop_id=stop, stop_name=f"Stop {stop}",
             source=source, passio_pred_epoch=str(ep(local) - 30) if pred and source != "gps" else "")
    return r


def prow(arrival, lead):
    e = int(arrival["epoch"])
    return dict(zip(PRED_COLS, [str(e), arrival["local_time"], arrival["route_id"], arrival["route_name"], "T1",
                                arrival["vehicle_id"], arrival["stop_id"], arrival["stop_name"], "0", str(lead),
                                str(e - 20), str(e - lead - 10), str(lead + 10), "-20", str(e - lead - 5)]))


def write_csv(p, cols, rows):
    p.parent.mkdir(parents=True, exist_ok=True)
    lines = [",".join(cols)] + [",".join(str(r.get(c, "")) for c in cols) for r in rows]
    p.write_text("\n".join(lines) + "\n", encoding="utf-8", newline="")


# Mon Nov 16 .. Mon Nov 30 2026: a normal week, Thanksgiving week (Mon-Wed full, Thu holiday, Fri break), a partial Monday
ARR = [
    arow("2026-11-16 08:00:00"), arow("2026-11-16 08:10:00", stop="S2"), arow("2026-11-16 09:00:00", route="North", veh="V2"),
    arow("2026-11-17 08:00:00", source="pass"), arow("2026-11-17 08:20:00", source="gps", stop="S2"),
    arow("2026-11-18 03:59:59", veh="V3", trip="T9"),          # 3:59 AM Wednesday = Tuesday's service day
    arow("2026-11-18 04:00:00", source="proximity", pred=False),
    arow("2026-11-21 20:00:00", route="North", veh="V2"),     # a weekend inside the break: still a Saturday
    arow("2026-11-23 08:00:00"), arow("2026-11-23 08:30:00", source="approach"),
    arow("2026-11-26 20:00:00"),                              # Thanksgiving Day
    arow("2026-11-29 21:00:00", route="North", veh="V2", source="gps"),
    arow("2026-11-30 08:00:00"), arow("2026-11-30 08:05:00", stop="S2"),   # partial: the newest service day
]


def fixture():
    d = Path(tempfile.mkdtemp(prefix="sb-breakdown-"))
    gt = d / "data" / "ground_truth"
    write_csv(gt / "arrivals.csv", COLUMNS, ARR)
    a0, a1, a2 = ARR[0], ARR[1], ARR[8]
    write_csv(gt / "archive" / "predictions-20261117-0000.csv", PRED_COLS, [prow(a0, 60), prow(a0, 600)])
    late = dict(prow(a1, 60), epoch=str(int(a1["epoch"]) + 45))          # 45 s off: still the same arrival
    far = dict(prow(a2, 60), epoch=str(int(a2["epoch"]) + 300))          # 5 min off: another visit, not a match
    write_csv(gt / "predictions.csv", PRED_COLS, [late, prow(a1, 1800), far, prow(ARR[12], 60)])
    bc_cols = ["route_id", "route_name", "epoch", "local_time", "kind", "buses_before", "buses_after", "vehicle_id",
               "lasting", "returned_min"]
    write_csv(gt / "bus_changes.csv", bc_cols, [
        dict(route_name="East", local_time="2026-11-16 10:00:00", kind="drop", buses_before=2, buses_after=1, lasting=1),
        dict(route_name="East", local_time="2026-11-16 11:00:00", kind="drop", buses_before=3, buses_after=2, lasting=0),
        dict(route_name="East", local_time="2026-11-17 10:00:00", kind="add", buses_before=1, buses_after=2),
        dict(route_name="East", local_time="2026-11-24 10:00:00", kind="drop", buses_before=2, buses_after=1, lasting=1)])
    al_cols = ["alert_id", "version", "first_seen_local", "last_seen_local", "header"]
    write_csv(gt / "alerts.csv", al_cols, [
        dict(alert_id=1, version="a", first_seen_local="2026-11-16 09:00:00", last_seen_local="2026-11-17 09:00:00", header="North Route"),
        dict(alert_id=1, version="b", first_seen_local="2026-11-17 09:00:00", last_seen_local="2026-11-30 09:00:00", header="North Route"),
        dict(alert_id=2, version="c", first_seen_local="2026-11-25 09:00:00", last_seen_local="2026-11-27 09:00:00", header="Holiday")])
    write_csv(gt / "gtfs_versions.csv", ["version", "first_seen_local", "last_seen_local", "feed_start", "feed_end",
                                         "routes", "stops", "trips"],
              [dict(version="abc", first_seen_local="2026-11-16 04:00", last_seen_local="2026-11-30 08:00",
                    feed_start="20261031", feed_end="20261201", routes=15, stops=93, trips=487)])
    write_csv(d / "data" / "eta" / "summary.csv", ["service_day", "source"],
              [dict(service_day="2026-11-16", source="timetable"), dict(service_day="2026-11-17", source="passio"),
               dict(service_day="2026-11-17", source="timetable")])
    ld_cols = ["service_day", "route", "visits", "visits_logged", "visits_missed", "online_min", "wrong_label_min", "gap_min"]
    write_csv(d / "line_days.csv", ld_cols, [
        dict(service_day="2026-11-16", route="East", visits=200, visits_logged=195, visits_missed=4, online_min=600,
             wrong_label_min=60, gap_min=6),
        dict(service_day="2026-11-16", route="North", visits=100, visits_logged=100, visits_missed=0, online_min=400,
             wrong_label_min=0, gap_min=0),
        dict(service_day="2026-11-16", route="Drexel", visits=0, visits_logged=0, visits_missed=0, online_min=0),
        dict(service_day="2026-11-17", route="East", visits=50, visits_logged=50, visits_missed=0, online_min=100)])
    return d


def breakdown(d=None, **kw):
    return DB.Breakdown(DB.Source(folder=d or fixture()), cal=CAL, **kw)


def test_service_day_runs_4am_to_4am():
    assert DB.service_day("2026-10-10 03:59:59") == date(2026, 10, 9)
    assert DB.service_day("2026-10-10 04:00:00") == date(2026, 10, 10)
    assert DB.service_day("2026-11-01 01:30:00") == date(2026, 10, 31)     # the repeated hour of the switch to CST


def test_last_full_day_by_default_and_the_partial_day_apart():
    bd = breakdown()
    assert bd.d0 == date(2026, 11, 16) and bd.d1 == date(2026, 11, 29) and bd.newest_day == date(2026, 11, 30)
    assert len(bd.arr) == 12 and len(bd.partial) == 2
    txt = bd.days_section()
    assert "Partial (not counted above): Mon Nov 30, 2 rows to 2026-11-30 08:05." in txt, txt
    assert "| Tue Nov 17 | 3 |" in txt and "| Wed Nov 18 | 1 |" in txt, txt      # the 3:59 AM row is Tuesday's
    assert "| Sat Nov 21 | 1 | break (weekend: counted as a weekend) |" in txt and "| Thu Nov 26 | 1 | holiday |" in txt
    bd = breakdown(d1="2026-11-30")
    assert len(bd.arr) == 14 and not bd.partial


def test_break_weekdays_are_set_apart_from_the_medians_and_weekends_stay_weekends():
    cal = CAL
    assert DB.day_kind(date(2026, 11, 23), cal) == "break" and DB.day_kind(date(2026, 11, 26), cal) == "break"
    assert DB.day_kind(date(2026, 11, 21), cal) == "sat" and DB.day_kind(date(2026, 11, 29), cal) == "sun"
    assert DB.day_kind(date(2026, 11, 16), cal) == "weekday"
    m = breakdown().medians()
    # normal weekdays Nov 16-20: 3, 3, 1, 0, 0 rows; Nov 16 is a partial first day (first row 8 AM): Nov 17 and 18 count
    assert m["weekday"] == (2, 2) and m["sat"] == (1, 1) and m["sun"] == (1, 1), m
    assert m["break"] == (2, 2), m                                   # Nov 23 (2 rows), Nov 26 (1): median 1.5 rounds to 2
    txt = breakdown().weeks_section()
    assert "| Nov 16 | 7 | 8 | 3 | 1 | 0 | first day from 08:00 |" in txt, txt   # weekday median of the days with rows
    assert "| Nov 23 | 7 | 4 | - | 0 | 1 | break Mon Nov 23 to Fri Nov 27: 2, 0, 0, 1, 0 |" in txt, txt
    assert "Total 12 rows on 14 service days, Mon Nov 16 to Sun Nov 29." in txt, txt
    assert "| Median rows (normal days) | - | 3 | 1 | - | - | 1 | 1 |" in txt, txt


def test_lines_stations_buses_and_trips():
    txt = breakdown().lines_section()
    assert "| East | 9 | 75.0% | 2 | 3 | 2 |" in txt, txt           # weekday medians over normal weekdays with rows
    assert "| North | 3 | 25.0% | 1 | 1 | 1 |" in txt, txt
    assert ("Lines with rows: 2. Stations with rows: 2. Buses: 3 (a normal weekday median 2, a normal weekend day 1). "
            "Trip numbers: 2.") in txt, txt                       # gps rows have no trip number


def test_sources_by_week_and_the_share_with_a_passio_time():
    txt = breakdown().sources_section()
    assert "| Nov 16 | 8 | 62.5% | 12.5% | 12.5% | 12.5% | 0.0% |" in txt, txt
    assert "| Nov 23 | 4 | 50.0% | 0.0% | 0.0% | 25.0% | 25.0% |" in txt, txt
    assert "`approach` 2026-11-23 08:30" in txt, txt
    # Passio time: gps rows never have one; the proximity row on Nov 18 has none
    assert "| Nov 16 | 75% | 86% |" in txt and "| Nov 23 | 75% | 100% |" in txt, txt
    assert "| **All** | 75% | 90% |" in txt, txt


def test_predictions_by_lead_with_archive_and_the_60_s_match():
    txt = breakdown().predictions_section()
    assert "5 rows from 2026-11-16 08:00 to 2026-11-23 08:00, for 4 arrivals." in txt, txt   # Nov 30 is past --to
    assert "Whole files (a partial day included): `predictions-20261117-0000.csv` 2, `predictions.csv` 4" in txt, txt
    # base: non-gps arrivals Nov 16-29 from the first prediction on = 10; with a row: a0 and a1 (the far one is no match)
    assert "not `gps` (which never get a Passio time): 10; 20% have a row at some lead." in txt, txt
    assert "| 1 min | 3 | 20% |" in txt and "| 10 min | 1 | 10% |" in txt and "| 30 min | 1 | 10% |" in txt, txt
    assert "| 20 min | 0 | 0% |" in txt, txt


def test_bus_changes_alerts_timetables_and_scoreboard():
    txt = breakdown().other_section()
    assert "**bus_changes.csv**: 4 rows from 2026-11-16 10:00: 3 drops (2 lasting, 2 of them from 2 buses to 1; " \
           "1 layovers; 0 too early to tell), 1 adds. A normal weekday: median 2 drops, 1 lasting (1 weekdays)." in txt, txt
    assert "**alerts.csv**: 3 versions of 2 announcements (by title)" in txt and "North Route x2; Holiday x1" in txt, txt
    assert "1 timetable version(s): abc" in txt and "93 stops, 487 trips" in txt, txt
    assert "3 rows, 2 service days (2026-11-16 to 2026-11-17), predictors passio, timetable; Passio scored on 1 days" in txt


def test_coverage_tables_from_line_days():
    d = fixture()
    txt = breakdown(d).coverage_section(d / "line_days.csv", ["2026-11-16"])
    assert "### Stop visits driven past, Mon Nov 16" in txt, txt
    assert "| North | 100 | 100.0% | 0 | 0.0% | 0.0% |" in txt, txt
    assert "| East | 200 | 98.0% | 4 | 10.0% | 1.0% |" in txt, txt            # logged under any line = visits - missed
    assert "| **All lines** | **300** | **98.7%** | 4 | 6.0% | 0.6% |" in txt, txt
    assert "Drexel" not in txt                                                 # no visits: no row
    assert txt.index("| North |") < txt.index("| East |")                      # fewest missed first


def test_folder_and_git_ref_give_the_same_report():
    d = fixture()
    repo = Path(tempfile.mkdtemp(prefix="sb-breakdown-git-"))
    git = lambda *a: subprocess.run(["git", "-C", str(repo), "-c", "user.name=t", "-c", "user.email=t@example.invalid",
                                     *a], check=True, capture_output=True)
    git("init", "-q")
    for p in (d / "data").rglob("*"):
        if p.is_file():
            q = repo / p.relative_to(d)
            q.parent.mkdir(parents=True, exist_ok=True)
            q.write_bytes(p.read_bytes())
    git("add", "-A")
    git("commit", "-q", "-m", "fixture")
    git("branch", "-M", "data")
    a = DB.Breakdown(DB.Source(folder=d), cal=CAL).report()
    b = DB.Breakdown(DB.Source(ref="data", repo=repo), cal=CAL).report()
    assert a == b, (a, b)
    assert "## Files on the data branch" in a and "`data/ground_truth/archive/predictions-20261117-0000.csv`" in a


def test_cli_writes_the_markdown():
    d = fixture()
    cal = d / "calendar.json"
    cal.write_text(json.dumps({"regimes": [{"start": a.isoformat(), "end": b.isoformat(), "regime": r, "note": n}
                                           for a, b, r, n in CAL]}), encoding="utf-8")
    out = d / "out.md"
    assert DB.main(["--dir", str(d), "--calendar", str(cal), "--line-days", str(d / "line_days.csv"),
                    "--coverage-days", "2026-11-16,2026-11-17", "--out", str(out)]) == 0
    txt = out.read_text(encoding="utf-8")
    assert txt.startswith("# Data breakdown, Mon Nov 16 to Sun Nov 29 2026")
    assert "### Stop visits driven past, Tue Nov 17" in txt and "Medians of a day" in txt
    assert DB.load_calendar(d / "missing.json") == []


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
