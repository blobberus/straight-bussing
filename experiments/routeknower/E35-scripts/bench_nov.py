#!/usr/bin/env python3
"""E35 (2026-11-30): the data repo's test bench on November, out of sample.

E26 (2026-11-01) tested on Oct 20 to 30 and picked `deep_safe`'s five quantiles on those same days. This reruns the
bench's models on days none of them has seen: test Mon Nov 2 to Sun Nov 29, two ways.
- weekly: refit before every Monday on every earlier day (the rolling weeks of docs/GOAL-AND-METHOD.md 5.3);
- frozen: fit once on Oct 12 to Nov 1 and never again (does an October model hold up as Passio and the season change?).
Scoring is the bench's (algorithm-test/scoring.py, evaluate.py): one sample per arrival and goal bin among rows where
Passio showed a time, band B and "too late" against Passio on the same rows, 95% intervals from resampling whole days.
Periods: all test days, class days (Nov 2 to 20), Thanksgiving Break (Nov 21 to 29, data/calendar.json), class
weekdays and weekends. Per route on class days (ship gate rule 3, routes with 300+ samples in a bin).

  git clone --depth 1 https://github.com/blobberus/straight-bussing-data <tmp>/data-repo
  python <tmp>/data-repo/algorithm-test/fetch.py --to 2026-11-29
  python experiments/routeknower/E35-scripts/bench_nov.py --bench <tmp>/data-repo/algorithm-test \
      [--models gbm_q15,deep_q15,deep_safe] [--test-from 2026-11-02] [--test-to 2026-11-29] --out <dir>

Needs numpy, pandas, PyTorch (CPU) like the bench. Read-only for both repos; writes <dir>/E35-bench.md and .json.
"""
import argparse, json, sys, time
from datetime import date, timedelta
from pathlib import Path

import numpy as np
import pandas as pd

BREAK = ("2026-11-21", "2026-11-29")


def main(argv=None):
    ap = argparse.ArgumentParser(description=__doc__.split("\n\n")[0])
    ap.add_argument("--bench", required=True, help="the data repo's algorithm-test folder")
    ap.add_argument("--cache", help="forecast tables (default: <bench>/cache)")
    ap.add_argument("--models", default="timetable_delay,gbm_q15,deep_q15,deep_safe")
    ap.add_argument("--test-from", default="2026-11-02")
    ap.add_argument("--test-to", default="2026-11-29")
    ap.add_argument("--out", required=True)
    a = ap.parse_args(argv)
    bench = Path(a.bench).resolve()
    sys.path.insert(0, str(bench))
    import dataset as D          # noqa: E402
    import scoring as S          # noqa: E402
    import predictors as P       # noqa: E402
    import models                # noqa: E402,F401  (registers the learned models)
    import evaluate as EV        # noqa: E402

    cache = a.cache or str(bench / "cache")
    t0 = time.time()
    sample, train_all = D.load_all(cache), D.load_train_all(cache=cache)
    print(f"loaded {len(sample):,} samples, {len(train_all):,} training rows in {time.time() - t0:.0f} s", flush=True)
    sample = sample[sample["service_day"] <= a.test_to]
    test = sample[sample["service_day"] >= a.test_from].copy()
    tdays = sorted(test["service_day"].unique())
    weeks = sorted({(date.fromisoformat(d) - timedelta(days=date.fromisoformat(d).weekday())).isoformat() for d in tdays})
    names = [n.strip() for n in a.models.split(",") if n.strip()]
    learned = [n for n in names if n not in ("passio", "timetable", "timetable_delay")]
    test["pred_passio"], test["fb_passio"] = test["passio_epoch"].to_numpy(float), False
    for n in names:
        if n in learned:
            continue
        p = P.REGISTRY[n]().predict(test)
        fb = np.isnan(p)
        test["pred_" + n], test["fb_" + n] = np.where(fb, test["passio_epoch"].to_numpy(float), p), fb
    cols = ["passio"] + [n for n in names if n not in learned]
    log = []
    for n in learned:
        frozen = None
        for mode in ("weekly", "frozen"):
            test[f"pred_{n}_{mode}"], test[f"fb_{n}_{mode}"] = np.nan, False
        for w in weeks:
            wend = (date.fromisoformat(w) + timedelta(days=7)).isoformat()
            rows = (test["service_day"] >= w) & (test["service_day"] < wend)
            t1 = time.time()
            m = P.REGISTRY[n]().fit(train_all[train_all["service_day"] < w])
            fitted = time.time() - t1
            if frozen is None:
                frozen = m
            for mode, mm in (("weekly", m), ("frozen", frozen)):
                p = mm.predict(test[rows])
                fb = np.isnan(p)
                test.loc[rows, f"pred_{n}_{mode}"] = np.where(fb, test.loc[rows, "passio_epoch"].to_numpy(float), p)
                test.loc[rows, f"fb_{n}_{mode}"] = fb
            msg = (f"{n} week {w}: fit on {int((train_all['service_day'] < w).sum()):,} rows "
                   f"({train_all.loc[train_all['service_day'] < w, 'service_day'].nunique()} days) in {fitted:.0f} s")
            print(msg, flush=True)
            log.append(msg)
        cols += [f"{n}_weekly", f"{n}_frozen"]

    is_break = (test["service_day"] >= BREAK[0]) & (test["service_day"] <= BREAK[1])
    wkend = pd.to_datetime(test["service_day"]).dt.weekday >= 5
    periods = [("All test days", np.ones(len(test), bool)), ("Class days (Nov 2 to 20)", ~is_break),
               ("Thanksgiving Break (Nov 21 to 29)", is_break), ("Class weekdays", ~is_break & ~wkend),
               ("Class weekends", ~is_break & wkend)]
    md = [f"# E35: the bench on November ({tdays[0]} to {tdays[-1]}, {len(tdays)} test days, {len(test):,} samples)", "",
          "weekly = refit every Monday on every earlier day; frozen = fit once on the days before the first test day. "
          "Cells: band B, then the change against Passio in points with the 95% interval over days (gate rule 1 needs "
          "the whole interval above 0 in every bin up to 30 min); `late` = too late by more than 1% of the lead and its "
          "change against Passio (gate rule 2: never more often). A model's missing predictions fall back to Passio.", ""]
    md += ["Fits: "] + [f"- {x}" for x in log] + [""]
    js = {}
    for pname, mask in periods:
        g0 = test[mask]
        if g0.empty:
            continue
        md += [f"## {pname} ({g0['service_day'].nunique()} days, {len(g0):,} samples)", "",
               "| model | " + " | ".join(f"{b[2]} min" for b in S.GOAL_BINS) + " |", "|---|" + "---|" * len(S.GOAL_BINS)]
        for c in cols:
            cells = []
            for b in S.GOAL_BINS:
                g = g0[g0["bin"] == b[2]]
                if g.empty:
                    cells.append("")
                    continue
                lead = g["lead_s"].to_numpy()
                s = S.score((g["pred_" + c] - g["actual_epoch"]).to_numpy(), lead)
                ref = S.score((g["passio_epoch"] - g["actual_epoch"]).to_numpy(), lead)
                if c == "passio":
                    cells.append(f"{100 * s['band_b']:.1f}%; late {100 * s['too_late']:.1f}%")
                else:
                    pa, pr = EV.per_day_rates(g, "pred_" + c), EV.per_day_rates(g, "passio_epoch")
                    cb, cl = EV.boot_diff(pa, pr, 0), EV.boot_diff(pa, pr, 2)
                    f = lambda x: f" ({100 * x[0]:+.1f} to {100 * x[1]:+.1f})" if x else ""
                    cells.append(f"{100 * s['band_b']:.1f}% ({100 * (s['band_b'] - ref['band_b']):+.1f}{f(cb)}); "
                                 f"late {100 * s['too_late']:.1f}% ({100 * (s['too_late'] - ref['too_late']):+.1f}{f(cl)})")
                    js.setdefault(pname, {}).setdefault(c, {})[b[2]] = {
                        **s, "passio_band_b": ref["band_b"], "passio_too_late": ref["too_late"],
                        "band_b_vs_passio_ci": cb, "too_late_vs_passio_ci": cl, "fallback": float(g["fb_" + c].mean())}
            md.append(f"| {c} | " + " | ".join(cells) + " |")
        md.append("")
    cls = test[~is_break].copy()
    route_cols = [c for c in cols if c != "passio"]
    md.append(EV.by_route(cls, ["passio"] + route_cols).replace(
        "## Per route", "## Class days, per route"))
    out = Path(a.out)
    out.mkdir(parents=True, exist_ok=True)
    (out / "E35-bench.md").write_text("\n".join(md) + "\n", encoding="utf-8")
    (out / "E35-bench.json").write_text(json.dumps(js, indent=1), encoding="utf-8")
    print("\n".join(md))
    print(f"done in {time.time() - t0:.0f} s", flush=True)


if __name__ == "__main__":
    main()
