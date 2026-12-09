#!/usr/bin/env python3
"""UChicago's posted shuttle schedule applied to Passio's GTFS (owner 2026-12-08: "They are also not following the
posted proper schedule on the UChicago bus schedule. Fix this.").

data/posted_schedule.json says, per route, what the University posts (days, hours, how often, set departure times, the
final departure). Passio's timetable differs on several lines (docs/POSTED-SCHEDULE.md, checked against the logged
arrivals): a 7:00 PM 53rd Street Express trip that never runs, North / South / East trips from midnight to 4:30 AM
(posted: until 12 AM), night routes every 15 min after 9 PM (posted: every 30, on the hour and half-past), Friend
Center/Metra on weekends (posted: Mon-Fri), Drexel / Apostolic 10:00 AM departures (posted: final 9:50), Central
ending at 11:14 PM (posted: until 12 AM). apply() rewrites the GTFS tables in memory so every file tools/build_gtfs.py
makes from them follows the posted schedule; build_gtfs.py --posted uses it for web/data (the site, the iPhone app's
bundled and downloaded copies). The collector, replays and research builds keep Passio's raw timetable.

Rules, per route in the file (others are left as they are):
1. days: trips run only on the posted days. A service calendar with other days is copied as "<service>~<route>" with
   only the posted days (its calendar_dates copied too) and the route's trips moved to it.
2. breaks "academic": no service on the days of data/calendar.json's "break" ranges (calendar_dates removals).
3. A trip is kept when it starts inside a posted window and no later than the final departure ("last", else the end
   of the last window). In a window with set times ("set": true) only trips starting on its grid (from, from + every,
   ...) are kept, within 1 minute. In a window where Passio has at least half of the set times, a missing one is
   filled with a copy of the nearest of Passio's trips of the same service, shifted (Central's 11:30 PM); a window
   with fewer is left alone (never a service invented from one trip). After-midnight trips (Passio writes 00:10 on the same day) count as 24:10 on routes whose posted
   hours reach midnight.
4. Frequency-based trips (frequencies.txt) are written out as one trip per start, so rules 3 and 5 can apply to each.
5. A kept trip keeps its stops until the posted end of its hours window plus grace_min (default 15): a bus that leaves
   at 6:00 PM still has its first stops; later visits are dropped (the stop it reaches last becomes a timepoint).
Stdlib only. Tests: tools/test_posted.py."""
import csv, io, json, zipfile
from collections import defaultdict
from datetime import date, timedelta
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
POSTED = ROOT / "data" / "posted_schedule.json"
CALENDAR = ROOT / "data" / "calendar.json"
DAY_COLS = ("monday", "tuesday", "wednesday", "thursday", "friday", "saturday", "sunday")
DAY_KEYS = ("mon", "tue", "wed", "thu", "fri", "sat", "sun")
GRACE_MIN = 15
GRID_TOL_S = 60


def hm(v):
    """'07:00' -> 420 minutes; '24:10' -> 1450 (after midnight of the same service day)."""
    h, m = (int(x) for x in str(v).split(":")[:2])
    return h * 60 + m


def hms(v):
    try:
        h, m, s = (int(x) for x in v.strip().split(":"))
        return h * 3600 + m * 60 + s
    except (AttributeError, ValueError):
        return None


def clock(sec):
    sec = int(round(sec))
    return f"{sec // 3600:02d}:{sec % 3600 // 60:02d}:{sec % 60:02d}"


def day_set(spec):
    """'mon-fri' | 'every' | 'fri-sat' | 'sat,sun' -> set of weekday indexes (0 = Monday)."""
    spec = (spec or "every").strip().lower()
    if spec in ("every", "daily", "all"):
        return set(range(7))
    out = set()
    for part in spec.split(","):
        a, _, b = part.strip().partition("-")
        i = DAY_KEYS.index(a)
        j = DAY_KEYS.index(b) if b else i
        k = i
        while True:
            out.add(k)
            if k == j:
                break
            k = (k + 1) % 7
    return out


def break_dates(calendar):
    """Dates inside the 'break' ranges of data/calendar.json (ends inclusive)."""
    out = set()
    for r in (calendar or {}).get("regimes", []):
        if r.get("regime") != "break":
            continue
        d, e = date.fromisoformat(r["start"]), date.fromisoformat(r["end"])
        while d <= e:
            out.add(d)
            d += timedelta(days=1)
    return out


def read(z, name):
    """(header, rows as dicts) of one GTFS table; ([], []) when it is missing."""
    try:
        with z.open(name) as f:
            r = csv.DictReader(io.TextIOWrapper(f, encoding="utf-8-sig"))
            return list(r.fieldnames or []), list(r)
    except KeyError:
        return [], []


def write(header, rows):
    buf = io.StringIO()
    w = csv.DictWriter(buf, fieldnames=header, extrasaction="ignore", lineterminator="\n")
    w.writeheader()
    for r in rows:
        w.writerow(r)
    return buf.getvalue()


class Route:
    """One posted route, minutes of the service day."""

    def __init__(self, rid, p):
        self.rid = rid
        self.days = day_set(p.get("days"))
        self.hours = [(hm(a), hm(b)) for a, b in p.get("hours") or []]
        self.windows = []
        for w in p.get("windows") or []:
            ev = w.get("every")
            self.windows.append({"from": hm(w["from"]), "to": hm(w["to"]), "set": bool(w.get("set")) and isinstance(ev, int),
                                 "every": ev})
        ends = [w["to"] for w in self.windows] + [b for _, b in self.hours]
        self.last = hm(p["last"]) if p.get("last") else (max(ends) if ends else None)
        self.grace = int(p.get("grace_min", GRACE_MIN))
        self.breaks = p.get("breaks") == "academic"
        self.day0 = min((a for a, _ in self.hours), default=0)
        self.night = any(b >= 1440 for _, b in self.hours)
        self.grid = set()
        for w in self.windows:
            if w["set"]:
                g = w["from"]
                while g <= min(w["to"], self.last):
                    self.grid.add(g)
                    g += w["every"]

    def minute(self, sec):
        """Trip start seconds -> service-day minutes (00:10 is 24:10 on a route whose hours reach midnight)."""
        m = sec / 60
        return m + 1440 if self.night and m < self.day0 and m < 360 else m

    def window(self, m):
        """'set' / 'range' / None: which kind of posted window a start minute falls in (set windows win at a shared edge)."""
        if self.last is not None and m > self.last + GRID_TOL_S / 60:
            return None
        inside = [w for w in self.windows if w["from"] - 1 <= m <= w["to"]]
        if any(w["set"] for w in inside):
            return "set"
        return "range" if inside else None

    def on_grid(self, m):
        return any(abs(m - g) <= GRID_TOL_S / 60 for g in self.grid)

    def end_of(self, m):
        """The posted end (minutes) of the hours window a start minute belongs to."""
        for a, b in self.hours:
            if a - 1 <= m <= b:
                return b
        return max((b for _, b in self.hours), default=m)


def trip_times(rows):
    """stop_times rows of one trip, sorted, with seconds: [(row, arr_s|None, dep_s|None)]."""
    out = []
    for r in sorted(rows, key=lambda r: int(r["stop_sequence"])):
        a, d = hms(r.get("arrival_time") or ""), hms(r.get("departure_time") or "")
        a = d if a is None else a
        d = a if d is None else d
        out.append((r, a, d))
    return out


def interp_times(seq):
    """seconds at every row (timepoints as given, the rest by shape distance, else by index), or None."""
    known = [i for i, (_, a, _) in enumerate(seq) if a is not None]
    if len(known) < 2:
        return None
    def dist(i):
        try:
            return float(seq[i][0].get("shape_dist_traveled") or "")
        except ValueError:
            return None
    pos = [dist(i) for i in range(len(seq))]
    if any(p is None for p in pos) or any(b < a for a, b in zip(pos, pos[1:])):
        pos = [float(i) for i in range(len(seq))]
    out = []
    for i, (_, a, d) in enumerate(seq):
        if a is not None:
            out.append(d)
            continue
        lo = max((k for k in known if k < i), default=None)
        hi = min((k for k in known if k > i), default=None)
        if lo is None or hi is None:
            return None
        span = pos[hi] - pos[lo]
        f = (pos[i] - pos[lo]) / span if span > 0 else (i - lo) / (hi - lo)
        out.append(seq[lo][2] + f * (seq[hi][1] - seq[lo][2]))
    return out


def shifted(rows, delta, tid):
    """Copies of a trip's stop_times rows under trip id tid, times moved by delta seconds."""
    out = []
    for r in rows:
        n = dict(r, trip_id=tid)
        for k in ("arrival_time", "departure_time"):
            s = hms(r.get(k) or "")
            n[k] = clock(s + delta) if s is not None else ""
        out.append(n)
    return out


def load(path=POSTED):
    return json.loads(Path(path).read_text(encoding="utf-8"))


def apply(z, posted, calendar=None):
    """Passio's GTFS zip -> (a new in-memory zipfile.ZipFile following the posted schedule, report).
    report = {route_id: {"dropped": n, "added": n, "truncated": n, "days": [service ids moved], "breaks": n}}."""
    routes = {rid: Route(rid, p) for rid, p in (posted.get("routes") or {}).items()}
    th, trips = read(z, "trips.txt")
    sh, stimes = read(z, "stop_times.txt")
    fh, freqs = read(z, "frequencies.txt")
    ch, cals = read(z, "calendar.txt")
    dh, cdates = read(z, "calendar_dates.txt")
    if not dh:
        dh = ["service_id", "date", "exception_type"]
    by_trip = defaultdict(list)
    for r in stimes:
        by_trip[r["trip_id"]].append(r)
    cal = {c["service_id"]: c for c in cals}
    report = {rid: {"dropped": 0, "added": 0, "truncated": 0, "days": [], "breaks": 0} for rid in routes}
    breaks = break_dates(calendar)

    # 1-2. days and breaks: the route's own copy of a calendar that runs on other days (or needs break removals)
    moved = {}
    for t in trips:
        R = routes.get(t["route_id"])
        sid = t.get("service_id", "")
        if not R or sid not in cal:
            continue
        on = {i for i, col in enumerate(DAY_COLS) if (cal[sid].get(col) or "0").strip() == "1"}
        if on <= R.days and not R.breaks:
            continue
        new = f"{sid}~{R.rid}"
        if (sid, R.rid) not in moved:
            moved[(sid, R.rid)] = new
            row = dict(cal[sid], service_id=new)
            for i, col in enumerate(DAY_COLS):
                row[col] = "1" if i in on and i in R.days else "0"
            cals.append(row)
            cal[new] = row
            cdates += [dict(r, service_id=new) for r in list(cdates) if r.get("service_id") == sid]
            if R.breaks:
                have = {r["date"] for r in cdates if r.get("service_id") == new}
                for d in sorted(breaks):
                    if d.weekday() in on & R.days and d.strftime("%Y%m%d") not in have:
                        cdates.append({"service_id": new, "date": d.strftime("%Y%m%d"), "exception_type": "2"})
                        report[R.rid]["breaks"] += 1
            report[R.rid]["days"].append(sid)
        t["service_id"] = new

    # 4. frequency-based trips of posted routes: one explicit trip per start
    rid_of = {t["trip_id"]: t["route_id"] for t in trips}
    keep_freqs, extra_trips = [], []
    fby = defaultdict(list)
    for f in freqs:
        (fby[f["trip_id"]] if rid_of.get(f["trip_id"]) in routes else keep_freqs).append(f)
    for tid, fs in fby.items():
        tmpl = next(t for t in trips if t["trip_id"] == tid)
        seq = trip_times(by_trip.get(tid, []))
        starts0 = [d for _, _, d in seq if d is not None]
        if not starts0:
            continue
        t0 = min(starts0)
        for f in fs:
            a, b = hms(f.get("start_time") or ""), hms(f.get("end_time") or "")
            try:
                hw = int(f.get("headway_secs") or 0)
            except ValueError:
                hw = 0
            if a is None or b is None or hw <= 0:
                continue
            s = a
            while s < b:
                ntid = f"{tid}~{clock(s).replace(':', '')}"
                extra_trips.append(dict(tmpl, trip_id=ntid))
                by_trip[ntid] = shifted(by_trip[tid], s - t0, ntid)
                s += hw
        trips = [t for t in trips if t["trip_id"] != tid]
        by_trip.pop(tid, None)
    trips += extra_trips
    freqs = keep_freqs

    # 3. trips inside the posted windows (on the grid where times are set); 3b. missing grid times copied
    kept = []
    starts = defaultdict(list)          # (rid, service) -> [(start minute, trip)]
    for t in trips:
        R = routes.get(t["route_id"])
        if not R:
            kept.append(t)
            continue
        seq = trip_times(by_trip.get(t["trip_id"], []))
        first = next((d for _, _, d in seq if d is not None), None)
        if first is None:
            kept.append(t)
            continue
        m = R.minute(first)
        kind = R.window(m)
        if kind is None or (kind == "set" and not R.on_grid(m)):
            report[R.rid]["dropped"] += 1
            by_trip.pop(t["trip_id"], None)
            continue
        kept.append(t)
        starts[(R.rid, t.get("service_id", ""))].append((m, t))
    def near(lst, g):
        return any(abs(m - g) <= GRID_TOL_S / 60 for m, _ in lst)

    for (rid, sid), lst in sorted(starts.items()):
        R = routes[rid]
        for w in (w for w in R.windows if w["set"]):
            grid = sorted(g for g in R.grid if w["from"] <= g <= w["to"])
            same = [(m, t) for m, t in lst if w["from"] - 1 <= m <= w["to"] + 1]
            have = [g for g in grid if near(same, g)]
            if not same or 2 * len(have) < len(grid):
                continue                 # Passio has few or none of this window's times here: never invent a service
            for g in grid:
                if near(lst, g):
                    continue
                m0, src = min(same, key=lambda x: (abs(x[0] - g), x[0] > g))   # Passio's own trips only, never a copy
                ntid = f"{src['trip_id']}~p{int(g) // 60:02d}{int(g) % 60:02d}"
                by_trip[ntid] = shifted(by_trip[src["trip_id"]], int(round((g - m0) * 60)), ntid)
                nt = dict(src, trip_id=ntid)
                kept.append(nt)
                lst.append((g, nt))
                report[rid]["added"] += 1
    trips = kept

    # 5. stops after the posted end (+ grace) dropped; the last stop kept becomes a timepoint
    for t in trips:
        R = routes.get(t["route_id"])
        if not R:
            continue
        seq = trip_times(by_trip.get(t["trip_id"], []))
        times = interp_times(seq)
        if not times:
            continue
        shift = (R.minute(times[0]) - times[0] / 60) * 60
        cutoff = (R.end_of(R.minute(times[0])) + R.grace) * 60
        n = sum(1 for x in times if x + shift <= cutoff + 0.5)
        if n == len(seq):
            continue
        report[R.rid]["truncated"] += 1
        rows = [r for r, _, _ in seq[:n]]
        if n < 2:
            rows = []
        else:
            last = dict(rows[-1])
            last["arrival_time"] = last["departure_time"] = clock(times[n - 1])
            if "timepoint" in last:
                last["timepoint"] = "1"
            rows[-1] = last
        by_trip[t["trip_id"]] = rows
    trips = [t for t in trips if t.get("route_id") not in routes or len(by_trip.get(t["trip_id"], [])) >= 2]

    out = io.BytesIO()
    with zipfile.ZipFile(out, "w", zipfile.ZIP_DEFLATED) as w:
        for name in z.namelist():
            if name in ("trips.txt", "stop_times.txt", "frequencies.txt", "calendar.txt", "calendar_dates.txt"):
                continue
            w.writestr(name, z.read(name))
        w.writestr("trips.txt", write(th, trips))
        keep_ids = {t["trip_id"] for t in trips}
        w.writestr("stop_times.txt", write(sh, [r for tid in (t["trip_id"] for t in trips) if tid in keep_ids
                                                 for r in sorted(by_trip.get(tid, []), key=lambda r: int(r["stop_sequence"]))]))
        if fh:
            w.writestr("frequencies.txt", write(fh, [f for f in freqs if f["trip_id"] in keep_ids]))
        if ch:
            w.writestr("calendar.txt", write(ch, cals))
        w.writestr("calendar_dates.txt", write(dh, cdates))
    out.seek(0)
    return zipfile.ZipFile(out), report


def service_info(posted):
    """The posted part of web/data/service.json, per route: {days, hours, windows, last, text} (minutes as 'HH:MM')."""
    out = {}
    for rid, p in (posted.get("routes") or {}).items():
        d = day_set(p.get("days"))
        out[rid] = {"days": [k for i, k in enumerate(DAY_KEYS) if i in d], "hours": p.get("hours") or [],
                    "windows": [{k: w[k] for k in ("from", "to", "every", "set") if k in w} for w in p.get("windows") or []],
                    "text": p.get("listing", "")}
        if p.get("last"):
            out[rid]["last"] = p["last"]
        if p.get("from"):
            out[rid]["from"] = p["from"]
        if p.get("breaks"):
            out[rid]["breaks"] = p["breaks"]
    return out
