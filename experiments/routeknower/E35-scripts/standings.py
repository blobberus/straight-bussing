#!/usr/bin/env python3
"""E35 (2026-11-30): where Passio and the timetable stand under the owner's goal, by period, from the daily summary.

The goal (owner, 2026-10-17, docs/GOAL-AND-METHOD.md 1.1): the 10 minute shrink, allowed error 3 min at >= 30 min
ahead, 2 min at >= 20, 1 min below; under 10 min measured once per arrival (the goal bin 0-10, about 5 min ahead).
Band B (the working target, 1.2): from the allowed error too early to 1% of the lead too late. Gross misses
(|err| > max(10 min, half the lead)) are out of the pass rates but counted. err = predicted - actual.

data/eta/summary.csv (tools/build_eta_dataset.py summary()) has per day, source, lead bin: n, gross, late_1
(err > 1% of the lead, gross included), early_shrink (err < -allowed, gross included), pass_shrink (|err| <= allowed,
gross left out). A gross miss is always outside band B on one side, so
    band B = (n - late_1 - early_shrink) / (n - gross).
The same formula gives E26's Passio numbers for Oct 20 to 30 (checked below with --check).

  git show origin/data:data/eta/summary.csv > summary.csv      (Git Bash: MSYS_NO_PATHCONV=1)
  python experiments/routeknower/E35-scripts/standings.py summary.csv [--check] [--out tables.md]

Stdlib only. Read-only. Periods: all days, Mon-Sun weeks, weekdays vs weekends (class days), the Thanksgiving Break
regime of data/calendar.json (Nov 21 to 29) apart, and before / after Passio's filler times (DC-031: from about 6 PM
on Tue Oct 27 Passio filled many stop times with "previous stop + 2 s"; Oct 27 itself is left out of both sides).
95% intervals: bootstrap over days (2,000), days are the unit of noise.
"""
import argparse, csv, random
from collections import defaultdict
from datetime import date, timedelta

BINS = ("0-10", "10-15", "15-20", "20-30", "30-45")
SOURCES = ("passio", "timetable", "timetable_delay")
BREAK = (date(2026, 11, 21), date(2026, 11, 29))        # data/calendar.json regime "break" (Thanksgiving)
FILLER_DAY = date(2026, 10, 27)                          # DC-031: filler from about 6 PM that evening


def load(path):
    """{(source, bin): {day: (n, gross, late, early, within)}} for route ALL, segment all."""
    out = defaultdict(dict)
    with open(path, encoding="utf-8", newline="") as f:
        for r in csv.DictReader(f):
            if r["route"] != "ALL" or r["segment"] != "all" or r["lead_bin"] not in BINS or not r.get("pass_shrink"):
                continue
            out[(r["source"], r["lead_bin"])][date.fromisoformat(r["service_day"])] = (
                int(r["n"]), int(r["gross"]), int(r["late_1"]), int(r["early_shrink"]), int(r["pass_shrink"]),
                int(r["targets"]))
    return out


def rates(vals):
    n = sum(v[0] for v in vals)
    ng = n - sum(v[1] for v in vals)
    if not n or not ng:
        return None
    return {"band_b": sum(v[0] - v[2] - v[3] for v in vals) / ng, "within": sum(v[4] for v in vals) / ng,
            "late": sum(v[2] for v in vals) / n, "gross": sum(v[1] for v in vals) / n, "n": n,
            "shown": n / max(sum(v[5] for v in vals), 1)}


def ci(d, days, key="band_b", boots=2000, seed=7):
    days = [x for x in days if x in d]
    if len(days) < 2:
        return None
    rnd = random.Random(seed)
    sims = sorted(rates([d[rnd.choice(days)] for _ in days])[key] for _ in range(boots))
    return sims[int(0.025 * boots)], sims[int(0.975 * boots) - 1]


def periods(alldays):
    first, last = min(alldays), max(alldays)
    is_break = lambda x: BREAK[0] <= x <= BREAK[1]
    P = [("All days", [x for x in alldays]),
         ("Class days (break left out)", [x for x in alldays if not is_break(x)]),
         ("Class weekdays", [x for x in alldays if not is_break(x) and x.weekday() < 5]),
         ("Class weekends", [x for x in alldays if not is_break(x) and x.weekday() >= 5]),
         ("Before the filler (Oct 12 to 26)", [x for x in alldays if x < FILLER_DAY]),
         ("After the filler, class days (Oct 28 to Nov 20)", [x for x in alldays if FILLER_DAY < x < BREAK[0]]),
         (f"Thanksgiving Break (Nov 21 to 29)", [x for x in alldays if is_break(x)]),
         ("Break, Mon to Wed Nov 23 to 25 (weekday service)", [x for x in alldays if date(2026, 11, 23) <= x <= date(2026, 11, 25)]),
         ("Break, Thu Nov 26 to Sun Nov 29 (weekend service)", [x for x in alldays if date(2026, 11, 26) <= x <= date(2026, 11, 29)])]
    wk = first - timedelta(days=first.weekday())
    while wk <= last:
        days = [x for x in alldays if wk <= x < wk + timedelta(days=7)]
        if days:
            P.append((f"Week of Mon {wk:%b} {wk.day}", days))
        wk += timedelta(days=7)
    return P


def table(data, source, plist, with_ci=True):
    lines = [f"### {source}", "",
             "| period | days | " + " | ".join(f"{b} min" for b in BINS) + " |",
             "|---|---:|" + "---|" * len(BINS)]
    for name, days in plist:
        cells = []
        for b in BINS:
            d = data.get((source, b), {})
            r = rates([d[x] for x in days if x in d])
            if not r:
                cells.append("")
                continue
            c = ci(d, days) if with_ci else None
            cells.append(f"{r['band_b']:.1%}" + (f" ({c[0]:.0%} to {c[1]:.0%})" if c else "") +
                         f"; late {r['late']:.1%}")
        nd = len({x for b in BINS for x in data.get((source, b), {}) if x in days})
        lines.append(f"| {name} | {nd} | " + " | ".join(cells) + " |")
    return lines


def detail(data, source, days, label):
    lines = [f"### {source}, {label}: every measure", "",
             "| lead | samples | band B | within allowed (either way) | too late > 1% | gross | shown / targets |",
             "|---|---:|---:|---:|---:|---:|---:|"]
    for b in BINS:
        d = data.get((source, b), {})
        r = rates([d[x] for x in days if x in d])
        if r:
            lines.append(f"| {b} min | {r['n']:,} | {r['band_b']:.1%} | {r['within']:.1%} | {r['late']:.1%} | "
                         f"{r['gross']:.1%} | {r['shown']:.0%} |")
    return lines


def main(argv=None):
    ap = argparse.ArgumentParser(description=__doc__.split("\n\n")[0])
    ap.add_argument("summary")
    ap.add_argument("--check", action="store_true", help="print Passio's band B for Oct 20 to 30 (E26: 18.3/9.8/10.7/20.7/12.0)")
    ap.add_argument("--out")
    a = ap.parse_args(argv)
    data = load(a.summary)
    if a.check:
        days = [date(2026, 10, 20) + timedelta(days=i) for i in range(11)]
        print("E26 check, Passio band B Oct 20 to 30:",
              " / ".join(f"{rates([data[('passio', b)][x] for x in days if x in data[('passio', b)]])['band_b']:.1%}"
                         for b in BINS))
    pdays = sorted({x for b in BINS for x in data.get(("passio", b), {})})
    plist = periods(pdays)
    out = [f"# E35 standings: data/eta/summary.csv, {pdays[0]} to {pdays[-1]} ({len(pdays)} service days with Passio)", "",
           "Cells: band B (95% interval over days); late = too late by more than 1% of the lead (the 1% rule, "
           "reading B's late edge; gross misses included). Band B = from the allowed error early to 1% of the lead late, "
           "gross misses left out. One sample per arrival and lead bin; under 10 min once per arrival, about 5 min ahead.",
           "The timetable sources are scored on the arrivals they have a time for (not the Downtown Campus Connector's "
           "frequency trips), so they are not the same rows as Passio.", ""]
    for s in SOURCES:
        out += table(data, s, plist, with_ci=(s == "passio")) + [""]
    out += detail(data, "passio", pdays, f"all {len(pdays)} days") + [""]
    cls = [x for x in pdays if not BREAK[0] <= x <= BREAK[1]]
    out += detail(data, "passio", cls, "class days") + [""]
    for s in ("timetable", "timetable_delay"):
        out += detail(data, s, [x for x in pdays], f"same {len(pdays)} days") + [""]
    text = "\n".join(out)
    print(text)
    if a.out:
        with open(a.out, "w", encoding="utf-8", newline="\n") as f:
            f.write(text + "\n")


if __name__ == "__main__":
    main()
