#!/usr/bin/env python3
"""RouteKnower E34 follow-up: a per-line rule for the app's estimate, so that it is never too late more often than the
Passio filler time it replaces (lead, 2026-11-30: "rider safety comes first: an estimate that is too late more often
than filler must not ship as is").

For each line, one of:
  - a ride scale (core/eta.js EST_RIDE_SCALE for that line: the timetable's ride times between stops x the scale), or
  - "no minutes": the line's estimates show the stops-away words ("3 stops away", "Not live") at every lead, as the app
    already does past EST_MAX_MIN; real Passio times stay.
Fitted on the train days, then checked once on the test days (no peeking):
  1. a scale passes on a set of days when, on the line's filler rows where the app gives minutes, at every goal lead
     (5, 10, 15, 20, 30 min) with >= MIN_N such rows the app is too late (shown more than 1% of the lead later than the
     bus came, the goal's measure) no more often than the filler on the same rows, at 1, 2 and 3 min (the goal's
     diagnostics, where 1% of the lead is under 2 s) late by more than 2 min no more often, and at 5 and 10 min it is
     in band B at least as often (at 5 and 10 min strictly, elsewhere within 1 point, TOL); 5 min must have >= MIN_N
     rows (else nothing can be checked);
  2. train: the passing scale closest to 1 (the simplest change; 1 = as shipped), else "no minutes";
  3. test: the train choice stays if it passes on the test days too, else "no minutes".
Input: est_vs_filler.py run outputs (filler rows) with the scale variants v100_0, v90_0, ... (several files are merged
on the row; the shipped module = v100_0), and optionally the --all-rows output for the app as shown on every row.

  python experiments/routeknower/E34-scripts/per_line_rule.py --rows e34-rows.csv.gz e34-scales.csv.gz \
      --all e34-all.csv.gz --train-to 2026-11-15 [--json out.json]
"""
import argparse, csv, json, sys
from collections import defaultdict
from pathlib import Path

HERE = Path(__file__).resolve().parent
sys.path.insert(0, str(HERE))
sys.path.insert(0, str(HERE.parents[2] / "tools"))
import est_vs_filler as E
import arrivals_lib as L
import passio_filler as F

MIN_N = 50             # rows with minutes needed at a lead before it is checked (5 min: needed at all)
GOAL = (300, 600, 900, 1200, 1800)   # the goal's leads (build_eta_dataset GOAL_BINS): too late = > 1% of the lead
SHORT = (60, 120, 180)               # the goal's diagnostics: there 1% of the lead is under 2 s, so late > 2 min
STRICT = (300, 600)                  # no tolerance at 5 and 10 min (lead: "5 and 10 min at least")
TOL = 0.01                           # elsewhere a difference under 1 point counts as equal (shares of 0 to 2% on a
                                     # few dozen rows at 15 to 30 min; whole-minute display at 1 to 3 min)
KEY = ("day", "veh", "stop", "lead", "epoch")


def load(paths):
    """Merge run outputs on the row -> (rows, scales): row dicts as est_vs_filler.load_rows plus every variant;
    scales = the v<scale>_0 variants found, as floats, largest first."""
    by, cols = {}, set()
    for p in paths:
        with F.open_text(p) as f:
            rd = csv.DictReader(f)
            vs = [c[:-5] for c in rd.fieldnames if c.endswith("_live")]
            for r in rd:
                k = tuple(r[c] for c in KEY)
                x = by.get(k)
                if x is None:
                    x = by[k] = {"day": r["day"], "line": r["route_name"], "lead": int(r["lead"]),
                                 "fil": int(r["passio_err"]), "cap": int(r["est_max_min"] or 10),
                                 "kind": r.get("kind") or "filler", "key": k}
                for v in vs:
                    s = r.get(v)
                    x[v] = None if s in (None, "") else (int(float(s)), r[v + "_live"] == "1", int(r[v + "_away"] or 0))
                    cols.add(v)
    if "ship" in cols and "v100_0" not in cols:
        for x in by.values():
            x["v100_0"] = x.get("ship")
        cols.add("v100_0")
    scales = sorted((int(c[1:-2]) / 100 for c in cols if c.startswith("v") and c.endswith("_0")), reverse=True)
    return list(by.values()), scales


def vname(scale):
    return f"v{round(scale * 100)}_0"


def evaluate(rows, variant):
    """-> {lead: dict n (rows the app gives minutes), rows, fil (band B, late1, late2), app (the same)}."""
    out = {}
    for lead in L.PRED_LEADS:
        rs = [x for x in rows if x["lead"] == lead]
        sh = [x for x in rs if E.app_view(x, variant)[1] is not None] if variant else []
        f = E.goal_share({0: [x["fil"] for x in sh]}, lead)
        a = E.goal_share({0: [E.app_view(x, variant)[1] for x in sh]}, lead)
        out[lead] = {"rows": len(rs), "n": len(sh), "fil": f[:3], "app": a[:3]}
    return out


def passes(ev):
    """Rule 1 of the docstring -> (ok, reason)."""
    if ev[300]["n"] < MIN_N:
        return False, f"under {MIN_N} rows 5 min ahead"
    for lead, e in ev.items():
        if e["n"] < MIN_N:
            continue
        m, name = (1, "too late") if lead in GOAL else (2, "late > 2 min")
        if e["app"][m] > e["fil"][m] + (0 if lead in STRICT else TOL):
            return False, f"{name} {100 * e['app'][m]:.1f}% > filler {100 * e['fil'][m]:.1f}% at {lead // 60} min"
        if lead in (300, 600) and e["app"][0] < e["fil"][0]:
            return False, f"band B {100 * e['app'][0]:.0f}% < filler {100 * e['fil'][0]:.0f}% at {lead // 60} min"
    return True, "passes"


def pc(x):
    return "" if x is None else f"{100 * x:.0f}%"


def cell(e):
    if not e["n"]:
        return "no minutes"
    return (f"n {e['n']:5d} B {pc(e['fil'][0]):>4}->{pc(e['app'][0]):>4} late {pc(e['fil'][1]):>4}->{pc(e['app'][1]):>4}"
            f" >2m {pc(e['fil'][2]):>4}->{pc(e['app'][2]):>4}")


def choose(rows, scales, train_to, out=sys.stdout):
    train = [x for x in rows if x["day"] <= train_to]
    test = [x for x in rows if x["day"] > train_to]
    lines = sorted({x["line"] for x in rows}, key=lambda l: -sum(x["line"] == l for x in rows))
    res = {}
    print(f"train {min(x['day'] for x in train)} to {train_to} ({len(train)} filler rows), test "
          f"{min(x['day'] for x in test)} to {max(x['day'] for x in test)} ({len(test)}); scales tried "
          + ", ".join(f"{s:g}" for s in scales) + f"; each cell: filler -> app on the rows the app gives minutes", file=out)
    for line in lines:
        tr = [x for x in train if x["line"] == line]
        te = [x for x in test if x["line"] == line]
        pick, why = None, []
        for s in scales:
            ok, reason = passes(evaluate(tr, vname(s)))
            why.append(f"{s:g}: {reason}")
            if ok:
                pick = s
                break
        ev_te = evaluate(te, vname(pick)) if pick is not None else None
        ok_te, reason_te = passes(ev_te) if pick is not None else (False, "")
        final = pick if pick is not None and ok_te else None
        ship_te = evaluate(te, "v100_0")
        res[line] = {"train_pick": pick, "train_why": why, "test_ok": ok_te, "test_why": reason_te, "final": final,
                     "test_final": evaluate(te, vname(final)) if final is not None else None, "test_ship": ship_te,
                     "train_pick_eval": evaluate(tr, vname(pick)) if pick is not None else None}
        print(f"\n{line}: train pick {('scale %g' % pick) if pick is not None else 'no minutes'} "
              f"({'; '.join(why[:len(why) if pick is None else why.index(next(w for w in why if w.endswith('passes'))) + 1])})",
              file=out)
        if pick is not None:
            print(f"   test with scale {pick:g}: {'passes' if ok_te else 'FAILS: ' + reason_te}", file=out)
        print(f"   FINAL: {('scale %g' % final) if final is not None else 'no minutes'}", file=out)
        for lead in (300, 600):
            print(f"   test {lead // 60:>2} min  shipped  {cell(ship_te[lead])}", file=out)
            if final is not None and final != 1:
                print(f"   test {lead // 60:>2} min  rule     {cell(res[line]['test_final'][lead])}", file=out)
    return res


def as_shown(all_rows, rule_rows, res, train_to, out=sys.stdout):
    """The app as shown on every row of the test days: shipped vs with the rule (filler rows take their line's
    variant; a line with no minutes shows none on its estimates), Passio as sent alongside."""
    var = {k: x for x in rule_rows for k in [x["key"]]}
    test = [x for x in all_rows if x["day"] > train_to]
    print("\nThe app as shown on every predictions.csv row of the test days: band B / too late (minutes shown)", file=out)
    for lead in (300, 600, 900, 1200, 1800):
        rs = [x for x in test if x["lead"] == lead]
        p = E.goal_share({0: [x["fil"] for x in rs]}, lead)
        s_e = [E.app_view(x, "ship")[1] for x in rs]
        s = E.goal_share({0: [e for e in s_e if e is not None]}, lead)
        r_e = []
        for x in rs:
            fin = res.get(x["line"], {}).get("final")
            g = E.app_view(x, "ship")
            if g[0] == "est":
                if fin is None:
                    g = ("far", None)
                elif fin != 1:
                    v = var.get(x["key"])
                    g = E.app_view(v, vname(fin)) if v is not None else g
            r_e.append(g[1])
        r = E.goal_share({0: [e for e in r_e if e is not None]}, lead)
        n = len(rs)
        late_abs = lambda es: sum(1 for e in es if e is not None and e > 0.01 * lead) / n
        late2_abs = lambda es: sum(1 for e in es if e is not None and e > E.LATE_S) / n
        print(f"   {lead // 60:>2} min | Passio as sent {pc(p[0])} / {pc(p[1])} | app shipped {pc(s[0])} / {pc(s[1])} "
              f"({pc(sum(e is not None for e in s_e) / n)}) | app with the rule {pc(r[0])} / {pc(r[1])} "
              f"({pc(sum(e is not None for e in r_e) / n)}) | a late time shown, per row: Passio "
              f"{pc(late_abs([x['fil'] for x in rs]))} (> 2 min {pc(late2_abs([x['fil'] for x in rs]))}), shipped "
              f"{pc(late_abs(s_e))} ({pc(late2_abs(s_e))}), rule {pc(late_abs(r_e))} ({pc(late2_abs(r_e))})", file=out)


def main(argv=None):
    ap = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    ap.add_argument("--rows", nargs="+", required=True, help="est_vs_filler.py run outputs (filler rows, variants)")
    ap.add_argument("--all", help="est_vs_filler.py run --all-rows output (the app as shown on every row)")
    ap.add_argument("--train-to", required=True)
    ap.add_argument("--json")
    a = ap.parse_args(argv)
    rows, scales = load(a.rows)
    res = choose(rows, scales, a.train_to)
    if a.all:
        all_rows, _ = load([a.all])
        as_shown(all_rows, rows, res, a.train_to)
    if a.json:
        Path(a.json).write_text(json.dumps(res, indent=1, default=str), encoding="utf-8")


if __name__ == "__main__":
    main()
