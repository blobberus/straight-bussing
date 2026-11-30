#!/usr/bin/env python3
"""Data breakdown: how much the collector has gathered, as markdown tables (owner, 2026-11-30: "Run a data collection
check and revise goal files accordingly along with data breakdown"). The numbers in docs/DATA-GUIDE.md ("How much, and
is every station and line collected?") and docs/HOW-DATA-IS-COLLECTED.md come from this script.

  python tools/data_breakdown.py                      # reads the data branch (git ref origin/data; `git fetch origin data` first)
  python tools/data_breakdown.py --dir CHECKOUT       # a folder holding data/ground_truth/ (a checkout of the data branch)
  python tools/data_breakdown.py --to 2026-11-29      # last service day counted (default: the last full one)
  python tools/data_breakdown.py --line-days data/labeled/collection/line_days.csv --coverage-days 2026-11-19,2026-11-22

What it reads (every file the collector merges into the data branch): data/ground_truth/arrivals.csv (and any
archive/arrivals-*.csv rotation), predictions.csv with archive/predictions-*.csv, bus_changes.csv, alerts.csv,
gtfs_versions.csv and data/eta/summary.csv. What it prints:
  - files: rows, size, first and last day
  - arrivals per service day (04:00 to 04:00 Chicago clock, the `local_time` column) and per week (Monday to Sunday),
    with the weekday / Saturday / Sunday medians of normal days
  - rows per line (share, normal-weekday median), stations, buses and trip numbers seen
  - rows by `source` (transition / proximity / pass / gps / approach) per week, and the share with a Passio time
  - predictions.csv rows by lead and the share of arrivals with a row at each lead
  - bus_changes (drops / adds / lasting), alert versions, timetable versions, the daily scoreboard's days
  - with --line-days (tools/collection_flags.py's line_days.csv): per line, the stop visits buses drove past (raw GPS)
    and the share logged on the chosen days
Days are set apart by data/calendar.json: a Monday to Friday in a `break` or `holiday` range (Thanksgiving Break, Mon-Fri
Nov 23 to 27, 2026) is not a normal weekday; the tables mark it and the medians leave it out. Weekends stay weekends
(only the evening lines run either way). The day after --to (still running) is reported as partial and counted nowhere else.

Stdlib only. Tests: tools/test_data_breakdown.py. Unofficial analysis of the public Passio feed; official service
information: 773.702.8181.
"""
import argparse
import bisect
import csv
import io
import json
import statistics
import subprocess
import sys
from collections import Counter, defaultdict
from datetime import date, datetime, timedelta
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
CALENDAR = ROOT / "data" / "calendar.json"
GT = "data/ground_truth"
SOURCES = ("transition", "proximity", "pass", "gps", "approach")
LEADS = (60, 120, 180, 300, 600, 900, 1200, 1800)
DOW = ("Mon", "Tue", "Wed", "Thu", "Fri", "Sat", "Sun")
MATCH_S = 60                     # a predictions row belongs to an arrival of the same bus and stop within 60 s
                                 # (tools/collection_flags.py's no_passio_time rule)

csv.field_size_limit(1 << 24)


# ---------------------------------------------------------------- reading a folder or a git ref
class Source:
    """The data branch, as a folder (`--dir`) or a git ref (`--ref`, read with `git show`)."""

    def __init__(self, folder=None, ref=None, repo=ROOT):
        self.folder, self.ref, self.repo = (Path(folder) if folder else None), ref, Path(repo)

    def _git(self, *args):
        return subprocess.run(["git", "-C", str(self.repo), *args], capture_output=True, check=True).stdout

    def list(self, sub):
        """-> sorted relative paths of the files directly in `sub` (e.g. data/ground_truth/archive)."""
        if self.folder:
            d = self.folder / sub
            return sorted(f"{sub}/{p.name}" for p in d.iterdir() if p.is_file()) if d.is_dir() else []
        out = self._git("ls-tree", "--name-only", f"{self.ref}:{sub}") if self._has(sub) else b""
        return sorted(f"{sub}/{n}" for n in out.decode().split("\n") if n)

    def _has(self, path):
        r = subprocess.run(["git", "-C", str(self.repo), "cat-file", "-e", f"{self.ref}:{path}"], capture_output=True)
        return r.returncode == 0

    def exists(self, path):
        return (self.folder / path).is_file() if self.folder else self._has(path)

    def size(self, path):
        if self.folder:
            return (self.folder / path).stat().st_size
        return int(self._git("cat-file", "-s", f"{self.ref}:{path}").decode().strip())

    def rows(self, path):
        """-> list of dicts (csv.DictReader) or [] when the file is missing."""
        if not self.exists(path):
            return []
        if self.folder:
            with open(self.folder / path, encoding="utf-8", newline="") as f:
                return list(csv.DictReader(f))
        text = self._git("show", f"{self.ref}:{path}").decode("utf-8")
        return list(csv.DictReader(io.StringIO(text, newline="")))


# ---------------------------------------------------------------- days
def service_day(local_time):
    """'2026-10-10 01:15:42' (Chicago clock) -> date(2026, 10, 9): a service day runs 04:00 to 03:59."""
    return (datetime.fromisoformat(local_time.strip()[:19]) - timedelta(hours=4)).date()


def load_calendar(path=CALENDAR):
    """-> list of (start, end, regime, note) from data/calendar.json (first match wins), [] if missing."""
    try:
        regimes = json.loads(Path(path).read_text(encoding="utf-8")).get("regimes", [])
    except (OSError, ValueError):
        return []
    return [(date.fromisoformat(r["start"]), date.fromisoformat(r["end"]), r.get("regime", ""), r.get("note", ""))
            for r in regimes]


def regime(d, cal):
    for a, b, reg, note in cal:
        if a <= d <= b:
            return reg, note
    return "", ""


def day_kind(d, cal):
    """-> 'weekday' | 'sat' | 'sun' for a normal day, or 'break' (a Monday to Friday in a break or holiday range)."""
    if d.weekday() < 5 and regime(d, cal)[0] in ("break", "holiday"):
        return "break"
    return ("weekday", "weekday", "weekday", "weekday", "weekday", "sat", "sun")[d.weekday()]


def week_start(d):
    return d - timedelta(days=d.weekday())


def label(d):
    return f"{DOW[d.weekday()]} {d:%b} {d.day}"


def fmt(n):
    return f"{n:,}"


def pct(a, b, nd=0):
    return "-" if not b else f"{100 * a / b:.{nd}f}%"


def med(xs):
    return int(round(statistics.median(xs))) if xs else 0


def table(head, rows, right=None):
    """Markdown table; columns in `right` (indexes) are right-aligned (all but the first by default)."""
    right = set(range(1, len(head))) if right is None else set(right)
    out = ["| " + " | ".join(head) + " |",
           "|" + "|".join("---:" if i in right else "---" for i in range(len(head))) + "|"]
    out += ["| " + " | ".join(str(c) for c in r) + " |" for r in rows]
    return "\n".join(out)


# ---------------------------------------------------------------- the breakdown
class Breakdown:
    def __init__(self, src, d0=None, d1=None, cal=None):
        self.src, self.cal = src, (load_calendar() if cal is None else cal)
        self.arr_files = [p for p in src.list(f"{GT}/archive") if Path(p).name.startswith("arrivals-")] + [f"{GT}/arrivals.csv"]
        rows = []
        for p in self.arr_files:
            rows += src.rows(p)
        for r in rows:
            r["_day"] = service_day(r["local_time"])
        self.newest_day = max((r["_day"] for r in rows), default=None)
        self.d1 = date.fromisoformat(d1) if d1 else (self.newest_day - timedelta(days=1) if self.newest_day else None)
        self.d0 = date.fromisoformat(d0) if d0 else min((r["_day"] for r in rows), default=None)
        self.arr = [r for r in rows if self.d0 <= r["_day"] <= self.d1] if rows else []
        self.partial = [r for r in rows if r["_day"] > self.d1] if rows else []
        self.pred_files = [p for p in src.list(f"{GT}/archive") if Path(p).name.startswith("predictions-")] + [f"{GT}/predictions.csv"]

    # -- days and weeks
    def per_day(self):
        n = Counter(r["_day"] for r in self.arr)
        d, out = self.d0, []
        while d <= self.d1:
            out.append((d, n.get(d, 0)))
            d += timedelta(days=1)
        return out

    def medians(self):
        """-> {'weekday': (median, days), 'sat': ..., 'sun': ..., 'break': (median, days)} over full days with rows."""
        by = defaultdict(list)
        for d, n in self.per_day():
            if n and d != self.d0_first_partial():
                by[day_kind(d, self.cal)].append(n)
        return {k: (med(v), len(v)) for k, v in by.items()}

    def d0_first_partial(self):
        """The first day counts as partial when its first row is after 06:00 (collection began mid-morning)."""
        first = [r for r in self.arr if r["_day"] == self.d0]
        if not first:
            return None
        t = min(datetime.fromisoformat(r["local_time"][:19]) for r in first)
        return self.d0 if t.hour >= 6 and t.date() == self.d0 else None

    def days_section(self):
        lines, notes = [], {}
        for d, n in self.per_day():
            reg, note = regime(d, self.cal)
            mark = reg if reg in ("break", "holiday") else ""
            if mark and day_kind(d, self.cal) != "break":
                mark += " (weekend: counted as a weekend)"
            if mark and note:
                notes[reg] = note
            lines.append((label(d), fmt(n), mark))
        out = ["## Arrivals per service day (04:00 to 04:00 Chicago)", "",
               table(["Day", "Rows", "Calendar"], lines, right=[1])]
        if notes:
            out += ["", "Calendar (data/calendar.json): " + "; ".join(f"{k}: {v}" for k, v in notes.items()) + "."]
        if self.partial:
            last = max(r["local_time"][:16] for r in self.partial)
            out += ["", f"Partial (not counted above): {label(self.newest_day)}, {fmt(len(self.partial))} rows to {last}."]
        return "\n".join(out)

    def weeks_section(self):
        per = self.per_day()
        weeks = defaultdict(list)
        for d, n in per:
            weeks[week_start(d)].append((d, n))
        rows = []
        for w in sorted(weeks):
            days = weeks[w]
            wk = [n for d, n in days if day_kind(d, self.cal) == "weekday" and n]     # days with rows, as medians()
            sat = [n for d, n in days if d.weekday() == 5]
            sun = [n for d, n in days if d.weekday() == 6]
            brk = [d for d, n in days if day_kind(d, self.cal) == "break"]
            note = []
            if days[0][0] != w or len(days) < 7:
                note.append(f"{label(days[0][0])} to {label(days[-1][0])}")
            if days[0][0] == self.d0_first_partial():
                t = min(r["local_time"] for r in self.arr if r["_day"] == self.d0)
                note.append(f"first day from {t[11:16]}")
            if brk:
                note.append(f"break {label(brk[0])} to {label(brk[-1])}: "
                            + ", ".join(fmt(n) for d, n in days if day_kind(d, self.cal) == "break"))
            rows.append((f"{w:%b} {w.day}", len(days), fmt(sum(n for _, n in days)),
                         fmt(med(wk)) if wk else "-", fmt(sat[0]) if sat else "-", fmt(sun[0]) if sun else "-",
                         "; ".join(note)))
        m = self.medians()
        total = sum(n for _, n in per)
        out = ["## Arrivals per week (Monday to Sunday)", "",
               table(["Week of", "Days", "Rows", "Weekday median", "Sat", "Sun", "Note"], rows, right=[1, 2, 3, 4, 5]),
               "", f"Total {fmt(total)} rows on {len(per)} service days, {label(self.d0)} to {label(self.d1)}."]
        parts = [f"{k} {fmt(m[k][0])} ({m[k][1]} days)" for k in ("weekday", "sat", "sun", "break") if k in m]
        out.append("Medians of a day, normal days (break weekdays and a partial first day set apart): " + ", ".join(parts) + ".")
        by = defaultdict(list)
        for d, n in per:
            if n and d != self.d0_first_partial() and day_kind(d, self.cal) != "break":
                by[d.weekday()].append(n)
        out += ["", table(["", *DOW], [("Median rows (normal days)", *(fmt(med(by[i])) if by[i] else "-" for i in range(7))),
                                       ("Days", *(len(by[i]) for i in range(7)))])]
        return "\n".join(out)

    # -- lines, stations, buses
    def lines_section(self):
        n = Counter(r["route_name"] for r in self.arr)
        days = defaultdict(Counter)
        for r in self.arr:
            if day_kind(r["_day"], self.cal) == "weekday":
                days[r["route_name"]][r["_day"]] += 1
        weekdays = sorted({d for d, _ in self.per_day() if day_kind(d, self.cal) == "weekday"})
        stops = defaultdict(set)
        for r in self.arr:
            stops[r["route_name"]].add(r["stop_id"])
        total = len(self.arr)
        rows = []
        for name, c in n.most_common():
            on = [days[name].get(d, 0) for d in weekdays]
            rows.append((name, fmt(c), pct(c, total, 1), fmt(med([x for x in on if x])) if any(on) else "-",
                         sum(1 for x in on if x), len(stops[name])))
        veh = {r["vehicle_id"] for r in self.arr if r["vehicle_id"]}
        trips = {r["trip_id"] for r in self.arr if r["trip_id"]}
        st = {r["stop_id"] for r in self.arr if r["stop_id"]}
        per_day_buses = defaultdict(set)
        for r in self.arr:
            per_day_buses[r["_day"]].add(r["vehicle_id"])
        wk_buses = [len(v) for d, v in per_day_buses.items() if day_kind(d, self.cal) == "weekday"]
        we_buses = [len(v) for d, v in per_day_buses.items() if day_kind(d, self.cal) in ("sat", "sun")]
        out = ["## Rows per line", "",
               table(["Line", "Rows", "Share", "Normal weekday median", "Weekdays with rows", "Stations"], rows),
               "", f"Lines with rows: {len(n)}. Stations with rows: {len(st)}. Buses: {len(veh)} "
               f"(a normal weekday median {med(wk_buses)}, a normal weekend day {med(we_buses)}). "
               f"Trip numbers: {fmt(len(trips))}."]
        return "\n".join(out)

    # -- sources and Passio times
    def sources_section(self):
        weeks = defaultdict(Counter)
        tot = Counter()
        for r in self.arr:
            s = r.get("source", "") or "blank"
            weeks[week_start(r["_day"])][s] += 1
            tot[s] += 1
        cols = list(SOURCES) + sorted(k for k in tot if k not in SOURCES)
        rows = []
        for w in sorted(weeks):
            c = weeks[w]
            n = sum(c.values())
            rows.append([f"{w:%b} {w.day}", fmt(n)] + [pct(c.get(s, 0), n, 1) for s in cols])
        n = sum(tot.values())
        rows.append(["**All**", fmt(n)] + [f"{pct(tot.get(s, 0), n, 1)} ({fmt(tot.get(s, 0))})" for s in cols])
        first = {}
        for r in self.arr:
            s = r.get("source", "")
            if s and (s not in first or r["local_time"] < first[s]):
                first[s] = r["local_time"]
        out = ["## Rows by source (how the arrival was detected)", "",
               table(["Week of", "Rows"] + [f"`{s}`" for s in cols], rows), "",
               "First row of each source (days rebuilt from the kept GPS count): "
               + ", ".join(f"`{s}` {first[s][:16]}" for s in cols if s in first) + "."]
        # Passio time (passio_pred_epoch: the prediction at least 2 min before)
        rows = []
        for w in sorted(weeks):
            rs = [r for r in self.arr if week_start(r["_day"]) == w]
            ng = [r for r in rs if r.get("source") != "gps"]
            rows.append((f"{w:%b} {w.day}", pct(sum(1 for r in rs if r["passio_pred_epoch"]), len(rs)),
                         pct(sum(1 for r in ng if r["passio_pred_epoch"]), len(ng))))
        ng = [r for r in self.arr if r.get("source") != "gps"]
        rows.append(("**All**", pct(sum(1 for r in self.arr if r["passio_pred_epoch"]), len(self.arr)),
                     pct(sum(1 for r in ng if r["passio_pred_epoch"]), len(ng))))
        out += ["", "### Share of rows with a Passio time 2 minutes ahead (`passio_pred_epoch`)", "",
                table(["Week of", "All rows", "Rows not `gps`"], rows)]
        return "\n".join(out)

    # -- predictions.csv
    def predictions_section(self):
        preds, files = [], []
        for p in self.pred_files:
            rs = self.src.rows(p)
            files.append((p, len(rs)))
            preds += rs
        preds = [r for r in preds if self.d0 <= service_day(r["local_time"]) <= self.d1]
        if not preds:
            return "## predictions.csv\n\nNo rows."
        lead = Counter(int(r["lead_target_s"]) for r in preds)
        arrivals = defaultdict(set)              # (veh, stop, epoch) -> leads
        for r in preds:
            arrivals[(r["vehicle_id"], r["stop_id"], int(r["epoch"]))].add(int(r["lead_target_s"]))
        idx = defaultdict(list)
        for (v, s, e), leads in arrivals.items():
            idx[(v, s)].append((e, leads))
        for k in idx:
            idx[k].sort()
        t0 = min(int(r["epoch"]) for r in preds)
        base = [r for r in self.arr if int(r["epoch"]) >= t0 and r.get("source") != "gps"]
        got = Counter()
        hit_any = 0
        for r in base:
            lst = idx.get((r["vehicle_id"], r["stop_id"]), [])
            e = int(r["epoch"])
            i = bisect.bisect_left(lst, (e - MATCH_S,))
            leads = set()
            while i < len(lst) and lst[i][0] <= e + MATCH_S:
                leads |= lst[i][1]
                i += 1
            if leads:
                hit_any += 1
                for L in leads:
                    got[L] += 1
        rows = [(f"{L // 60} min", fmt(lead.get(L, 0)), pct(got.get(L, 0), len(base))) for L in LEADS]
        first = min(r["local_time"] for r in preds)[:16]
        last = max(r["local_time"] for r in preds)[:16]
        out = ["## predictions.csv (with archive/ rotations)", "",
               f"{fmt(len(preds))} rows from {first} to {last}, for {fmt(len(arrivals))} arrivals. "
               "Whole files (a partial day included): " + ", ".join(f"`{Path(p).name}` {fmt(n)}" for p, n in files) + ".", "",
               f"Arrivals logged since the log began, not `gps` (which never get a Passio time): {fmt(len(base))}; "
               f"{pct(hit_any, len(base))} have a row at some lead.", "",
               table(["Lead", "Rows", "Share of those arrivals with a row at that lead"], rows)]
        return "\n".join(out)

    # -- bus changes, alerts, timetables, scoreboard
    def other_section(self):
        out = ["## Other files"]
        bc = [r for r in self.src.rows(f"{GT}/bus_changes.csv") if self.d0 <= service_day(r["local_time"]) <= self.d1]
        if bc:
            kinds = Counter(r["kind"] for r in bc)
            drops = [r for r in bc if r["kind"] == "drop"]
            lasting = sum(1 for r in drops if r.get("lasting") == "1")
            layover = sum(1 for r in drops if r.get("lasting") == "0")
            two_one = sum(1 for r in drops if r.get("lasting") == "1" and r["buses_before"] == "2" and r["buses_after"] == "1")
            wk = defaultdict(lambda: [0, 0])
            for r in drops:
                d = service_day(r["local_time"])
                if day_kind(d, self.cal) == "weekday":
                    wk[d][0] += 1
                    wk[d][1] += r.get("lasting") == "1"
            first = min(r["local_time"] for r in bc)[:16]
            out += ["", f"**bus_changes.csv**: {fmt(len(bc))} rows from {first}: {fmt(kinds.get('drop', 0))} drops "
                    f"({fmt(lasting)} lasting, {two_one} of them from 2 buses to 1; {fmt(layover)} layovers; "
                    f"{len(drops) - lasting - layover} too early to tell), {fmt(kinds.get('add', 0))} adds. A normal "
                    f"weekday: median {med([a for a, _ in wk.values()])} drops, {med([b for _, b in wk.values()])} "
                    f"lasting ({len(wk)} weekdays)."]
        al = self.src.rows(f"{GT}/alerts.csv")
        if al:
            heads = Counter((r["header"] or "").strip() for r in al)
            out += ["", f"**alerts.csv**: {len(al)} versions of {len(heads)} announcements (by title), first seen "
                    f"{min(r['first_seen_local'] for r in al)[:16]}, last seen {max(r['last_seen_local'] for r in al)[:16]}. "
                    "Titles: " + "; ".join(f"{h or '(none)'} x{c}" for h, c in heads.most_common()) + "."]
        gv = self.src.rows(f"{GT}/gtfs_versions.csv")
        if gv:
            out += ["", f"**gtfs_versions.csv**: {len(gv)} timetable version(s): " + "; ".join(
                f"{r['version']} seen {r['first_seen_local']} to {r['last_seen_local']} (feed {r['feed_start']} to "
                f"{r['feed_end']}, {r['routes']} routes, {r['stops']} stops, {r['trips']} trips)" for r in gv) + "."]
        sm = self.src.rows("data/eta/summary.csv")
        if sm:
            days = sorted({r["service_day"] for r in sm})
            preds = sorted({r["source"] for r in sm})
            pdays = sorted({r["service_day"] for r in sm if r["source"] == "passio"})
            out += ["", f"**data/eta/summary.csv**: {fmt(len(sm))} rows, {len(days)} service days ({days[0]} to "
                    f"{days[-1]}), predictors {', '.join(preds)}; Passio scored on {len(pdays)} days"
                    + (f" (from {pdays[0]})" if pdays else "") + "."]
        return "\n".join(out)

    def files_section(self):
        names = self.arr_files + self.pred_files + [f"{GT}/{n}" for n in ("bus_changes.csv", "alerts.csv", "gtfs_versions.csv")] \
            + ["data/eta/summary.csv"]
        rows = []
        for p in names:
            if self.src.exists(p):
                rows.append((f"`{p}`", f"{self.src.size(p) / 1e6:.1f} MB"))
        return "## Files on the data branch\n\n" + table(["File", "Size"], rows)

    def coverage_section(self, line_days, days):
        """Per line, the stop visits buses drove past (raw GPS) and the share logged, on `days`
        (tools/collection_flags.py's line_days.csv: visits, visits_missed, wrong_label_min, gap_min, online_min). Logged =
        a row of that bus at that stop within 10 min, under any line (the collection README's rule)."""
        with open(line_days, encoding="utf-8", newline="") as f:
            rs = [r for r in csv.DictReader(f) if r["service_day"] in days]
        out = []
        for d in days:
            per = [r for r in rs if r["service_day"] == d and int(r["visits"] or 0)]
            per.sort(key=lambda r: (int(r["visits_missed"]) / int(r["visits"]), -int(r["visits"])))
            rows = [(r["route"], fmt(int(r["visits"])), pct(int(r["visits"]) - int(r["visits_missed"]), int(r["visits"]), 1),
                     r["visits_missed"], pct(float(r["wrong_label_min"] or 0), float(r["online_min"] or 0), 1),
                     pct(float(r["gap_min"] or 0), float(r["online_min"] or 0), 1)) for r in per]
            v = sum(int(r["visits"]) for r in per)
            ms = sum(int(r["visits_missed"]) for r in per)
            lg = v - ms
            on = sum(float(r["online_min"] or 0) for r in per)
            wl = sum(float(r["wrong_label_min"] or 0) for r in per)
            gp = sum(float(r["gap_min"] or 0) for r in per)
            rows.append(("**All lines**", f"**{fmt(v)}**", f"**{pct(lg, v, 1)}**", ms, pct(wl, on, 1), pct(gp, on, 1)))
            out += [f"### Stop visits driven past, {label(date.fromisoformat(d))}", "",
                    table(["Line", "Stop visits driven past", "Logged (under any line)", "Missed", "Bus time under a wrong label",
                           "Bus time in report gaps"], rows), ""]
        return "\n".join(out).rstrip()

    def report(self, line_days=None, coverage_days=()):
        if not self.arr:
            return "No arrival rows in the chosen days."
        parts = [f"# Data breakdown, {label(self.d0)} to {label(self.d1)} {self.d1.year}",
                 self.files_section(), self.weeks_section(), self.lines_section(), self.sources_section(),
                 self.predictions_section(), self.other_section(), self.days_section()]
        if line_days and coverage_days:
            parts.append("## Coverage per line (tools/collection_flags.py line_days.csv)\n\n"
                         + self.coverage_section(line_days, list(coverage_days)))
        return "\n\n".join(parts) + "\n"


def main(argv=None):
    ap = argparse.ArgumentParser(description=__doc__.split("\n\n")[0])
    ap.add_argument("--dir", help="folder holding data/ground_truth/ (a checkout of the data branch)")
    ap.add_argument("--ref", default="origin/data", help="git ref of the data branch when no --dir (default origin/data)")
    ap.add_argument("--repo", default=str(ROOT), help="git repository for --ref (default: this one)")
    ap.add_argument("--from", dest="d0", help="first service day (default: the first with rows)")
    ap.add_argument("--to", dest="d1", help="last service day (default: the last full one)")
    ap.add_argument("--calendar", default=str(CALENDAR), help="calendar.json with break / holiday ranges")
    ap.add_argument("--line-days", help="tools/collection_flags.py line_days.csv for the coverage tables")
    ap.add_argument("--coverage-days", default="", help="comma-separated service days for the coverage tables")
    ap.add_argument("--out", help="write the markdown here instead of stdout")
    a = ap.parse_args(argv)
    src = Source(folder=a.dir) if a.dir else Source(ref=a.ref, repo=a.repo)
    bd = Breakdown(src, a.d0, a.d1, load_calendar(a.calendar))
    text = bd.report(a.line_days, [d for d in a.coverage_days.split(",") if d])
    if a.out:
        Path(a.out).write_text(text, encoding="utf-8")
    else:
        sys.stdout.reconfigure(encoding="utf-8")
        sys.stdout.write(text)
    return 0


if __name__ == "__main__":
    sys.exit(main())
