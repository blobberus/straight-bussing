#!/usr/bin/env python3
"""Tests for tools/posted_schedule.py and build_gtfs.py --posted (UChicago's posted schedule over Passio's timetable,
owner 2026-12-08). Stdlib only, hermetic (in-memory GTFS zips): python tools/test_posted.py"""
import io, json, sys, tempfile, zipfile
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent))
import build_gtfs as BG
import check_posted as CP
import posted_schedule as PS

ROOT = Path(__file__).resolve().parent.parent
TESTS = []


def test(fn):
    TESTS.append(fn)
    return fn


def gtfs(files):
    buf = io.BytesIO()
    with zipfile.ZipFile(buf, "w") as z:
        for name, lines in files.items():
            z.writestr(name, "\n".join(",".join(r) for r in lines) + "\n")
    buf.seek(0)
    return zipfile.ZipFile(buf)


CAL_HEAD = ["service_id", "monday", "tuesday", "wednesday", "thursday", "friday", "saturday", "sunday", "start_date", "end_date"]
ST_HEAD = ["trip_id", "arrival_time", "departure_time", "stop_id", "stop_sequence", "timepoint", "shape_dist_traveled"]


def hhmm(m):
    return f"{m // 60:02d}:{m % 60:02d}:00"


def loop(tid, start_min, stops=("A", "B", "C", "A"), step=5, every_stop=True):
    """stop_times rows of one loop trip leaving at start_min (minutes, may be >= 1440 written as 00:xx)."""
    out = []
    for i, s in enumerate(stops):
        t = start_min + i * step
        timed = every_stop or i in (0, len(stops) - 1)
        out.append([tid, hhmm(t % 1440) if timed else "", hhmm(t % 1440) if timed else "", s, str(i + 1),
                    "1" if timed else "0", str(i * 100)])
    return out


def base(trips, stop_times, freqs=None, cal=None, dates=None):
    files = {
        "feed_info.txt": [["feed_start_date", "feed_end_date"], ["20261207", "20270107"]],
        "agency.txt": [["agency_id", "agency_name"], ["1", "Test"]],
        "routes.txt": [["route_id", "route_short_name", "route_long_name"], ["R", "R", "Day route"], ["N", "", "Night"],
                       ["X", "", "Not posted"], ["F", "", "Frequency"], ["W", "", "Weekend"]],
        "stops.txt": [["stop_id", "stop_name", "stop_lat", "stop_lon"], ["A", "A", "41.79", "-87.60"],
                      ["B", "B", "41.80", "-87.60"], ["C", "C", "41.81", "-87.60"]],
        "calendar.txt": [CAL_HEAD] + (cal or [["WK", "1", "1", "1", "1", "1", "0", "0", "20250101", "20271231"],
                                              ["ALL", "1", "1", "1", "1", "1", "1", "1", "20250101", "20271231"],
                                              ["FS", "0", "0", "0", "0", "1", "1", "0", "20250101", "20271231"]]),
        "calendar_dates.txt": [["service_id", "date", "exception_type"]] + (dates or []),
        "trips.txt": [["route_id", "service_id", "trip_id", "shape_id"]] + trips,
        "stop_times.txt": [ST_HEAD] + stop_times,
    }
    if freqs is not None:
        files["frequencies.txt"] = [["trip_id", "start_time", "end_time", "headway_secs"]] + freqs
    return gtfs(files)


def starts(z, rid):
    """{trip_id: first departure 'HH:MM'} of one route in a (transformed) zip, and its stop_times by trip."""
    _, trips = PS.read(z, "trips.txt")
    _, st = PS.read(z, "stop_times.txt")
    ids = {t["trip_id"] for t in trips if t["route_id"] == rid}
    by = {}
    for r in st:
        if r["trip_id"] in ids:
            by.setdefault(r["trip_id"], []).append(r)
    out = {}
    for tid, rows in by.items():
        rows.sort(key=lambda r: int(r["stop_sequence"]))
        out[tid] = rows[0]["departure_time"][:5]
    return out, by


DAY = {"routes": {"R": {"days": "mon-fri", "hours": [["07:00", "18:00"]], "from": "A",
                        "windows": [{"from": "07:00", "to": "08:00", "every": 30, "set": True},
                                    {"from": "08:00", "to": "10:30", "every": 15, "set": True},
                                    {"from": "10:30", "to": "18:00", "every": 30, "set": True}],
                        "last": "18:00", "listing": "Mon-Fri, 7am-6pm"}}}


def day_route(extra=()):
    """53rd-like: 7:00, 7:30, 8:00, 8:15 ... 10:30, then every 30 to 18:00, plus Passio's extra trips (extra)."""
    mins = [420, 450] + list(range(480, 631, 15)) + list(range(660, 1081, 30)) + list(extra)
    trips, st = [], []
    for m in mins:
        tid = f"r{m}"
        trips.append(["R", "WK", tid, "s"])
        st += loop(tid, m, stops=("A", "B", "C", "B", "A"), step=5 if m < 1080 else 9)
    return trips, st, mins


@test
def set_times_drop_off_grid_trips_and_keep_the_grid():
    trips, st, mins = day_route(extra=[1140, 1095])        # a 7:00 PM trip (never runs) and an 18:15 off the grid
    z2, rep = PS.apply(base(trips, st), DAY)
    got, _ = starts(z2, "R")
    assert sorted(got.values()) == sorted(hhmm(m)[:5] for m in mins if m <= 1080), sorted(got.values())
    assert rep["R"]["dropped"] == 2 and rep["R"]["added"] == 0, rep


@test
def a_trip_leaving_at_the_final_departure_keeps_only_its_first_stops():
    trips, st, _ = day_route()
    z2, rep = PS.apply(base(trips, st), DAY)
    _, by = starts(z2, "R")
    last = by["r1080"]                                      # 18:00, 9 min between stops: 18:00 18:09 18:18 ...
    assert [r["departure_time"][:5] for r in last] == ["18:00", "18:09"], [r["departure_time"] for r in last]
    assert last[-1]["timepoint"] == "1"
    assert rep["R"]["truncated"] == 1
    assert [r["departure_time"][:5] for r in by["r1050"]] == ["17:30", "17:35", "17:40", "17:45", "17:50"]   # whole


@test
def stops_between_timepoints_are_cut_by_their_interpolated_time():
    trips, st = [["R", "WK", "r1080", "s"]], loop("r1080", 1080, stops=("A", "B", "C", "B", "A"), step=10, every_stop=False)
    z2, rep = PS.apply(base(trips, st), DAY)
    _, by = starts(z2, "R")
    rows = by["r1080"]                                      # 18:00 A ... 18:40 A, B at 18:10 (interpolated) stays
    assert [r["stop_id"] for r in rows] == ["A", "B"], rows
    assert rows[-1]["departure_time"] == "18:10:00" and rows[0]["departure_time"] == "18:00:00"


NIGHT = {"routes": {"N": {"days": "every", "hours": [["16:00", "24:00"]], "from": "A",
                          "windows": [{"from": "16:00", "to": "21:00", "every": [15, 30]},
                                      {"from": "21:00", "to": "24:00", "every": 30, "set": True}],
                          "last": "23:30"}}}


@test
def night_route_after_midnight_trips_go_and_after_nine_it_runs_on_the_hour_and_half_past():
    mins = list(range(960, 1381, 15)) + [0, 30, 240]        # 16:00 .. 23:00 every 15, then Passio's 00:00-04:00
    trips = [["N", "ALL", f"n{m}", "s"] for m in mins]
    st = [r for m in mins for r in loop(f"n{m}", m)]
    z2, rep = PS.apply(base(trips, st), NIGHT)
    got = sorted(starts(z2, "N")[0].values())
    want = [hhmm(m)[:5] for m in range(960, 1260, 15)] + [hhmm(m)[:5] for m in range(1260, 1411, 30)]
    assert got == sorted(want), got                         # 16:00-20:45 kept every 15 (posted 15-30), 23:30 added
    assert rep["N"]["added"] == 1 and rep["N"]["dropped"] == 3 + 4, rep


@test
def a_missing_grid_time_is_a_shifted_copy_of_the_nearest_trip():
    mins = [1260, 1290, 1320, 1350, 1380]                   # 21:00 .. 23:00, no 23:30
    trips = [["N", "ALL", f"n{m}", "s"] for m in mins]
    st = [r for m in mins for r in loop(f"n{m}", m)]
    z2, _ = PS.apply(base(trips, st), NIGHT)
    _, by = starts(z2, "N")
    new = by["n1380~p2330"]
    assert [r["departure_time"][:5] for r in new] == ["23:30", "23:35", "23:40", "23:45"], new
    assert [r["stop_id"] for r in new] == ["A", "B", "C", "A"]


@test
def a_window_with_few_of_its_set_times_is_not_filled_from_one_trip():
    trips = [["R", "WK", "r420", "s"]]
    z2, rep = PS.apply(base(trips, loop("r420", 420)), DAY)
    assert list(starts(z2, "R")[0].values()) == ["07:00"] and rep["R"]["added"] == 0, rep


@test
def only_the_posted_days_and_the_other_routes_on_the_same_calendar_are_untouched():
    trips = [["R", "ALL", "r420", "s"], ["X", "ALL", "x420", "s"]]
    st = loop("r420", 420) + loop("x420", 420)
    z2, rep = PS.apply(base(trips, st, dates=[["ALL", "20261225", "2"]]), DAY)
    _, t2 = PS.read(z2, "trips.txt")
    _, cal = PS.read(z2, "calendar.txt")
    _, dates = PS.read(z2, "calendar_dates.txt")
    svc = {t["trip_id"]: t["service_id"] for t in t2}
    assert svc == {"r420": "ALL~R", "x420": "ALL"}, svc
    row = next(c for c in cal if c["service_id"] == "ALL~R")
    assert [row[c] for c in PS.DAY_COLS] == ["1", "1", "1", "1", "1", "0", "0"]
    assert next(c for c in cal if c["service_id"] == "ALL")["saturday"] == "1"
    assert {(d["service_id"], d["date"]) for d in dates} == {("ALL", "20261225"), ("ALL~R", "20261225")}
    assert rep["R"]["days"] == ["ALL"]
    _, x = starts(z2, "X")
    assert [r["departure_time"] for r in x["x420"]] == [r[2] for r in loop("x420", 420)]


@test
def academic_breaks_remove_the_route_on_its_own_days_only():
    posted = {"routes": {"W": {"days": "fri-sat", "hours": [["18:00", "24:30"]], "from": "A",
                               "windows": [{"from": "18:00", "to": "24:30", "every": 60, "set": True}],
                               "last": "24:00", "grace_min": 30, "breaks": "academic"}}}
    calendar = {"regimes": [{"start": "2026-12-12", "end": "2026-12-16", "regime": "break"},
                            {"start": "2026-12-17", "end": "2026-12-20", "regime": "class"}]}
    mins = [1080, 1140, 1200, 1260, 1320, 1380, 0]
    trips = [["W", "FS", f"w{m}", "s"] for m in mins]
    st = [r for m in mins for r in loop(f"w{m}", m, step=10)]
    z2, rep = PS.apply(base(trips, st), posted, calendar)
    _, dates = PS.read(z2, "calendar_dates.txt")
    assert [(d["service_id"], d["date"], d["exception_type"]) for d in dates] == [("FS~W", "20261212", "2")], dates
    assert rep["W"]["breaks"] == 1                          # Dec 12 is a Saturday; Mon-Wed Dec 14-16 are not its days
    got, by = starts(z2, "W")
    assert sorted(got.values()) == ["00:00", "18:00", "19:00", "20:00", "21:00", "22:00", "23:00"], got   # 00:00 = 24:00
    assert len(by["w0"]) == 4                               # its trip back (to 00:30) is inside 24:30 + 30


@test
def frequency_trips_become_one_trip_per_start_and_stop_at_the_posted_end():
    posted = {"routes": {"F": {"days": "mon-fri", "hours": [["06:30", "08:00"]],
                               "windows": [{"from": "06:30", "to": "08:00", "every": 25}]}}}
    trips = [["F", "WK", "f", "s"], ["X", "WK", "xf", "s"]]
    st = loop("f", 0, stops=("A", "B", "C", "B", "A"), step=15, every_stop=False) + loop("xf", 0)
    freqs = [["f", "06:30:00", "08:00:00", "1500"], ["xf", "06:00:00", "07:00:00", "600"]]
    z2, rep = PS.apply(base(trips, st, freqs=freqs), posted)
    got, by = starts(z2, "F")
    assert sorted(got.values()) == ["06:30", "06:55", "07:20", "07:45"], got
    cut = by["f~074500"]                                     # 07:45 08:00 08:15 | 08:30 08:45: the posted 8:00 + 15
    assert [r["stop_id"] for r in cut] == ["A", "B", "C"] and cut[-1]["departure_time"] == "08:15:00", cut
    assert len(by["f~065500"]) == 5                          # 06:55 .. 07:55: whole
    _, fr = PS.read(z2, "frequencies.txt")
    assert [f["trip_id"] for f in fr] == ["xf"], fr          # the route that is not posted keeps its frequency
    assert rep["F"]["truncated"] == 2, rep


def build(z, posted=None):
    """Run build_gtfs.main on an in-memory zip -> {name: parsed json} (and route_patterns.json)."""
    d = Path(tempfile.mkdtemp())
    zp = d / "g.zip"
    zp.write_bytes(z.fp.getvalue() if hasattr(z.fp, "getvalue") else Path(z.filename).read_bytes())
    args = ["--zip", str(zp), "--out", str(d / "out"), "--patterns", str(d / "out" / "rp.json")]
    if posted is not None:
        pp = d / "posted_schedule.json"
        pp.write_text(json.dumps(posted), encoding="utf-8")
        args += ["--posted", str(pp)]
    import contextlib
    with contextlib.redirect_stdout(io.StringIO()):
        BG.main(args)
    return {p.name: json.loads(p.read_text(encoding="utf-8")) for p in (d / "out").glob("*.json")}


@test
def build_gtfs_posted_hours_bus_counts_and_the_collector_files_unchanged():
    trips, st, _ = day_route(extra=[1140])
    trips.append(["X", "ALL", "x420", "s"])
    st += loop("x420", 420)
    z = base(trips, st)
    raw, post = build(z), build(base(trips, st), DAY)
    for name in ("routes.json", "stops.json", "shapes.json", "route_stops.json", "segments.json", "rp.json"):
        assert raw[name] == post[name], name
    r0, r1 = raw["service.json"]["routes"]["R"], post["service.json"]["routes"]["R"]
    assert r0["days"]["mon"]["last"] > "19:00" and r0["days"]["mon"]["buses"][19] == 1   # Passio's 7 PM trip
    d = r1["days"]["mon"]
    assert (d["first"], d["last"], d["spans"], d["trips"]) == ("07:00", "18:00", [["07:00", "18:00"]], 28), d
    assert d["buses"][18] == 0 and d["buses"][19] == 0 and d["buses"][17] == 1, d["buses"]
    assert r1["posted"]["days"] == ["mon", "tue", "wed", "thu", "fri"] and r1["posted"]["last"] == "18:00"
    assert r1["posted"]["text"] == "Mon-Fri, 7am-6pm" and r1["posted"]["from"] == "A"
    assert d["listed"] == r0["days"]["mon"]["spans"], d   # Passio's listed hours kept for the display rules tuned on them
    assert "listed" not in post["service.json"]["routes"]["X"]["days"]["mon"]
    assert post["service.json"]["routes"]["X"] == raw["service.json"]["routes"]["X"]
    assert "posted" not in raw["service.json"] and post["service.json"]["posted"]["source"] == ""
    tt = post["timetable.json"]["routes"]["R"]
    assert max(s for p in tt for v in p["starts"].values() for s in v) == 1080 * 60   # no 19:00 trip to plan on


@test
def a_break_day_keeps_passios_listed_hours_for_the_display_rules():
    """The South Loop Shuttle's academic breaks are the posted schedule's own removals: riders see no service, but
    Passio still lists the trips, so the display rules (isListedNow: which buses are in service, detours, idle, est.)
    keep Passio's hours that date, as before Dec 8. A removal Passio has too gets none."""
    svc = {"routes": {"S": {"days": {"fri": {"first": "18:00", "last": "24:30", "spans": [["18:00", "24:30"]]}, "sat": None},
                            "exceptions": [{"date": "2026-12-18", "type": "removed", "days": "fri", "hours": None},
                                           {"date": "2026-12-25", "type": "removed", "days": "fri", "hours": None}]}}}
    raw = {"routes": {"S": {"days": {"fri": {"first": "18:00", "last": "24:55", "spans": [["18:00", "24:55"]]}},
                            "exceptions": [{"date": "2026-12-25", "type": "removed", "days": "fri", "hours": None}]}}}
    posted = {"routes": {"S": {"days": "fri-sat", "hours": [["18:00", "24:30"]], "windows": [{"from": "18:00", "to": "24:30"}],
                               "listing": "Fri-Sat"}}}
    out = BG.posted_service(svc, posted, raw)["routes"]["S"]
    e18, e25 = out["exceptions"]
    assert e18["hours"] is None and e18["listed"] == [["18:00", "24:55"]], e18
    assert "listed" not in e25, e25


@test
def the_posted_file_is_well_formed():
    p = PS.load(ROOT / "data" / "posted_schedule.json")
    assert p["source"].startswith("https://safety-security.uchicago.edu/") and p["checked"]
    for rid, r in p["routes"].items():
        assert r.get("listing") and r.get("name"), rid
        PS.day_set(r["days"])
        hours = [(PS.hm(a), PS.hm(b)) for a, b in r["hours"]]
        assert hours and all(a < b for a, b in hours) and hours == sorted(hours), rid
        R = PS.Route(rid, r)
        for w in R.windows:
            assert any(a <= w["from"] and w["to"] <= b for a, b in hours), (rid, w)
            if w["set"]:
                assert r.get("from"), (rid, "set times need the stop they leave from")
        assert R.last is not None and any(a <= R.last <= b for a, b in hours), rid
        assert all(R.window(g) == "set" for g in R.grid), rid
        assert r.get("check") and all(isinstance(x, str) and len(x) > 10 for x in r["check"]), (rid, "check phrases")
    assert isinstance(p.get("page_routes"), int) and p["page_routes"] >= len(p["routes"])
    assert any("year-round" in x for x in p.get("check") or []), "the page-wide rule the break handling rests on"


@test
def the_committed_web_data_follows_the_posted_file():
    """The iPhone app bundles the committed web/data/service.json, and pages.yml deploys it when the GTFS refresh fails:
    after an edit to data/posted_schedule.json it must be rebuilt (python tools/build_gtfs.py --posted) and committed
    too, or the app would show the old posted schedule."""
    posted = PS.load(ROOT / "data" / "posted_schedule.json")
    svc = json.loads((ROOT / "web" / "data" / "service.json").read_text(encoding="utf-8"))
    want = PS.service_info(posted)
    assert svc.get("posted") == {"source": posted["source"], "checked": posted["checked"]}, svc.get("posted")
    for rid, info in want.items():
        r = svc["routes"].get(rid)
        assert r is not None, (rid, "missing from web/data/service.json")
        assert r.get("posted") == info, (rid, "rebuild web/data: python tools/build_gtfs.py --posted", r.get("posted"), info)
        for k, d in r["days"].items():
            if d is None:
                continue
            assert k in info["days"], (rid, k, "service on a day the University posts none")
            assert d["spans"] == info["hours"], (rid, k, d["spans"], info["hours"])
    extra = {x for x, r in svc["routes"].items() if r.get("posted")} - set(want)
    assert not extra, ("posted blocks for routes the file no longer has", extra)


PAGE = """<html><head><style>.x{}</style><script>var a = "Mon-Fri";</script></head><body>
<h2>UGo Daytime Shuttle Routes</h2>
<div><h3>53rd Street Express (YELLOW)</h3><p>Mon-Fri, 7am-6pm, 7am-8am every 30 min, 8am-10:30am every 15&nbsp;minutes,
10:30am-6pm every 30 min</p><a>More</a></div>
<div><h3>Drexel Route (PURPLE)</h3><p>Mon-Fri, 5am-10am, every 10 min</p><p>The final departure from 61st Street and
Drexel Avenue is at 9:50 a.m.</p></div>
<h2>Train Stations</h2><p>Metra Electric (GOLD) Mon-Fri, all day</p></body></html>"""
CHECKS = {"routes": {"4346": {"name": "53rd Street Express", "check": [
    "53rd Street Express (YELLOW) Mon-Fri, 7am-6pm, 7am-8am every 30 min, 8am-10:30am every 15 minutes, 10:30am-6pm every 30 min"]},
    "5701": {"name": "Drexel", "check": ["Drexel Route (PURPLE) Mon-Fri, 5am-10am, every 10 min",
                                         "The final departure from 61st Street and Drexel Avenue is at 9:50 a.m."]}},
    "page_routes": 2}


@test
def check_posted_matches_the_page_word_for_word_tags_and_spaces_aside():
    text = CP.page_text(PAGE)
    assert "var a" not in text and ".x{}" not in text, text
    assert CP.changes(CHECKS, text) == [], CP.changes(CHECKS, text)


@test
def check_posted_names_a_changed_route_and_a_new_one():
    text = CP.page_text(PAGE.replace("7am-6pm", "7am-7pm").replace("9:50 a.m.", "10:00 a.m."))
    got = CP.changes(CHECKS, text)
    assert [r for r, _ in got] == ["4346", "5701"], got
    assert "no longer on the page" in got[0][1] and "7am-6pm" in got[0][1]
    more = PAGE.replace("<h2>Train Stations", "<div><h3>Gleacher Express (BLUE)</h3><p>Mon-Fri, 11:45am-1:30 pm</p></div><h2>Train Stations")
    got = CP.changes(CHECKS, CP.page_text(more))
    assert got and got[0][0] == "*" and "3 UGo shuttles" in got[0][1], got
    assert CP.changes({"routes": {"9": {"name": "X"}}}, "") == [("9", "X: no check phrase in data/posted_schedule.json")]
    wide = {**CHECKS, "check": ["All other shuttles run year-round, except on University-honored holidays."]}
    page = PAGE.replace("</body>", "<p>All other shuttles run year-round, except on University-honored holidays.</p></body>")
    assert CP.changes(wide, CP.page_text(page)) == [], "the page-wide rule found"
    got = CP.changes(wide, CP.page_text(PAGE))
    assert got == [("*", 'no longer on the page: "All other shuttles run year-round, except on University-honored holidays."')], got


@test
def check_posted_cli_exit_codes_and_an_unreadable_page_is_no_alarm():
    import contextlib
    d = Path(tempfile.mkdtemp())
    (d / "p.json").write_text(json.dumps(dict(CHECKS, source="https://example.invalid/x", checked="2026-12-08")), encoding="utf-8")
    (d / "ok.html").write_text(PAGE, encoding="utf-8")
    (d / "bad.html").write_text(PAGE.replace("every 10 min", "every 12 min"), encoding="utf-8")
    out = io.StringIO()
    with contextlib.redirect_stdout(out):
        assert CP.main(["--posted", str(d / "p.json"), "--html", str(d / "ok.html")]) == 0
        assert CP.main(["--posted", str(d / "p.json"), "--html", str(d / "bad.html")]) == 1
        real = CP.fetch
        CP.fetch = lambda url, timeout=30: (_ for _ in ()).throw(OSError("offline"))
        try:
            assert CP.main(["--posted", str(d / "p.json")]) == 0
        finally:
            CP.fetch = real
    o = out.getvalue()
    assert "still matches" in o and "changed since 2026-12-08" in o and "::warning title=Posted schedule not checked::" in o, o


def main():
    failed = 0
    for t in TESTS:
        try:
            t()
        except Exception as e:                  # noqa: BLE001 - report every failing test
            failed += 1
            import traceback
            print(f"FAIL {t.__name__}: {e!r}")
            traceback.print_exc()
    print(f"ok {len(TESTS) - failed} tests" if not failed else f"{failed} of {len(TESTS)} failed")
    return 1 if failed else 0


if __name__ == "__main__":
    sys.exit(main())
