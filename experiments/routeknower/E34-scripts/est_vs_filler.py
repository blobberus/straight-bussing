#!/usr/bin/env python3
"""RouteKnower E34: is the app's own estimate ("~5 min est.") a better thing to show than Passio's filler time?

Since Oct 27, 2026 about half of Passio's trip update entries are filler (the previous listed stop's time + 2 s;
DC-031, tools/passio_filler.py). Since Nov 20 the app never shows filler as a live time: web/js/core/eta.js busTimes
puts the bus's own estimate there instead (scaled between where the bus is and its real live times, timetable ride
times from data/segments.json; past EST_MAX_MIN minutes no minutes at all, "3 stops away, Not live").

For every predictions.csv row whose shown time was filler (arrival A of bus V at stop S, target lead L, so the moment
q = A - L) this rebuilds what a phone had at q and asks the SHIPPED eta.js (no Python port: the module runs in headless
Edge, so the numbers are the app's own):
  - the bus: its newest vehicle report at or before q, at most REPORT_MAX_S old (raw polls: position, stop_id,
    current_stop_sequence, trip, route);
  - its trip updates on display at q (pred-updates archive: per trip id the newest update first seen by q and still
    shown within SHOW_GRACE_S, entries in stop_sequence order), marked by eta.js markFiller as data/live.js does;
  - state: web/data route_stops.json, stops.json, service.json through data/static.js cleanSlice (the app's cleaning).
busTimes(state, bus, q) gives the bus's time at S and its kind (live / est). What the app shows: a live time, or an
estimate up to EST_MAX_MIN minutes ahead ("~N min est."); anything farther shows no minutes ("N stops away").

  python experiments/routeknower/E34-scripts/est_vs_filler.py run --pred-dir DIR --raw-dir DIR2 \
      --predictions predictions.csv archive/predictions-*.csv --arrivals arrivals.csv \
      --from 2026-10-28 --to 2026-11-29 --out e34-rows.csv.gz [--scales 1,0.9 --early 0,60] [--web web]
  python experiments/routeknower/E34-scripts/est_vs_filler.py score --rows e34-rows.csv.gz [--from D --to D]

With --all-rows every predictions.csv row is replayed, not only the filler ones: score then adds "the app as shown
vs Passio as sent" on all rows (GOAL-AND-METHOD 1.4 decision 3, reading c).
DIR / DIR2: release assets pred-updates-<day>.jsonl.gz and raw-polls-<day>.jsonl.gz (data-archive-YYYY-MM).
--scales / --early also run eta.js with EST_RIDE_SCALE / EST_EARLY_S replaced (the rest of web/js is shared);
the shipped module is always variant "ship". Scoring (score): per target lead, on the same filler rows, Passio's
filler as shown vs the app as shown now, by the owner's goal (docs/GOAL-AND-METHOD.md: band B = the allowed error
too early to 1% of the lead too late, gross misses out; too late = shown more than 1% of the lead later than the bus
came; tools/passio_filler.py goal_day) plus "late > 2 min" (docs/PASSIO-FEED-ISSUES.md) and how often the app shows
minutes at all; 95% intervals = bootstrap over whole days. Needs Microsoft Edge (tools/run_browser_tests.py finds it).
"""
import argparse, base64, bisect, csv, gzip, html, json, random, re, shutil, subprocess, sys, tempfile, threading
from collections import Counter, defaultdict
from datetime import date, timedelta
from pathlib import Path

HERE = Path(__file__).resolve().parent
ROOT = HERE.parents[2]
sys.path.insert(0, str(ROOT / "tools"))
import arrivals_lib as L
import passio_filler as F
from build_eta_dataset import load_pred_updates, day_bounds, GROSS

REPORT_MAX_S = 300           # a vehicle report older than this at q gives no bus (core/operating.js ghost: 5 min stale)
WINDOW_S = 7200              # an update first seen more than this before q is not looked at (none stays up that long)
LATE_S = 120

HARNESS = r"""<!doctype html><html><head><meta charset="utf-8"><title>E34</title></head><body><pre id="out"></pre>
<script type="module">
const out = document.getElementById("out");
try {
  const base = location.origin + "/web/js/core/";
  const P = await import(base + "predict.js");
  await P.predict.ready;
  const { cleanSlice } = await import(location.origin + "/web/js/data/static.js");
  const src = await (await fetch(base + "eta.js", { cache: "no-store" })).text();
  const J = (p) => fetch(p, { cache: "no-store" }).then((r) => r.json());
  const [rs, st, sv, job] = await Promise.all([J("/web/data/route_stops.json"), J("/web/data/stops.json"),
    J("/web/data/service.json"), J("/e34/" + new URLSearchParams(location.search).get("job"))]);
  const routeStops = cleanSlice("routeStops", rs), stops = cleanSlice("stops", st), service = cleanSlice("service", sv);
  const mods = [];
  for (const v of job.variants) {
    if (v === null) { mods.push(await import(base + "eta.js")); continue; }
    const [sc, early] = v;
    for (const re of [/export const EST_RIDE_SCALE = [^;]+;/, /export const EST_EARLY_S = [^;]+;/]) if (!re.test(src)) throw new Error("constant not found in eta.js: " + re);
    const code = src.replace(/export const EST_RIDE_SCALE = [^;]+;/, `export const EST_RIDE_SCALE = ${sc};`)
      .replace(/export const EST_EARLY_S = [^;]+;/, `export const EST_EARLY_S = ${early};`)
      .replace(/from\s+"\.\/([^"]+)"/g, (m, f) => `from "${base}${f}"`);
    mods.push(await import(URL.createObjectURL(new Blob([code], { type: "text/javascript" }))));
  }
  const res = [];
  for (const c of job.cases) {
    const row = [];
    for (const M of mods) {
      const trips = c.trips.map((t) => M.markFiller({ trip: t.route ? { trip_id: t.trip, route_id: t.route } : { trip_id: t.trip },
        vehicle: { id: c.bus.vehicle.id }, timestamp: t.made,
        stop_time_update: t.u.map(([seq, id, tm]) => ({ stop_id: id, stop_sequence: seq, arrival: { time: tm }, departure: { time: tm + 1 } })) }));
      const state = { routeStops, stops, service, trips, transitioning: [] };
      const bt = M.busTimes(state, JSON.parse(JSON.stringify(c.bus)), c.now).find((x) => x.stopId === c.target);
      row.push(bt ? [Math.round(bt.t - c.now), bt.kind === "live" ? 1 : 0, bt.away] : null);
    }
    res.push(row);
  }
  out.textContent = JSON.stringify({ ok: true, estMaxMin: mods[0].EST_MAX_MIN, n: res.length, res });
} catch (e) {
  out.textContent = JSON.stringify({ ok: false, error: String(e && e.stack || e) });
}
</script></body></html>"""


# ---------------------------------------------------------------- inputs
def day_files(d, prefix, day):
    """The day's archive file and the day before's (a service day starts at 4 AM; reports and updates can come early)."""
    prev = (date.fromisoformat(day) - timedelta(days=1)).isoformat()
    return [p for p in (Path(d) / f"{prefix}-{x}.jsonl.gz" for x in (prev, day)) if p.exists()]


def load_reports(paths, t0, t1):
    """raw polls -> per vehicle sorted [(vt, lat, lon, stop_id, route, trip, current_stop_sequence, status, bearing,
    speed)] (deduped on vehicle + vt; truth_logger.RawPolls.FIELDS)."""
    seen, by = set(), defaultdict(list)
    for p in paths:
        with gzip.open(p, "rt", encoding="utf-8") as f:
            for ln in f:
                try:
                    poll = json.loads(ln)
                except ValueError:
                    continue
                for v in poll.get("v") or []:
                    try:
                        veh, vt, lat, lon = str(v[0]), int(v[10]), float(v[3]), float(v[4])
                    except (TypeError, ValueError, IndexError):
                        continue
                    if not t0 - 3600 <= vt <= t1 or (veh, vt) in seen:
                        continue
                    seen.add((veh, vt))
                    by[veh].append((vt, lat, lon, None if v[8] is None else str(v[8]), None if v[2] is None else str(v[2]),
                                    None if v[1] is None else str(v[1]), v[7], v[9], v[5], v[6]))
    for v in by.values():
        v.sort(key=lambda x: x[0])
    return by


class Updates:
    """The pred-updates archive (load_pred_updates output) by vehicle, to rebuild the trip updates a phone had."""

    def __init__(self, preds):
        self.by = defaultdict(list)
        for (veh, trip, stop), lst in preds.items():
            for seen, last, made, pred, seq in lst:
                self.by[veh].append((seen, last, made, pred, seq, trip, stop))
        for v in self.by.values():
            v.sort(key=lambda x: x[0])
        self.keys = {veh: [x[0] for x in v] for veh, v in self.by.items()}

    def shown_updates(self, veh, t, grace=L.SHOW_GRACE_S):
        """-> [(trip, made, [(seq, stop, pred)])]: per trip id of the vehicle the newest update on display at t (first
        seen by t, still shown within grace), its entries in stop_sequence order (one version per stop and sequence:
        the one first seen last)."""
        lst, ks = self.by.get(veh), self.keys.get(veh)
        if not lst:
            return []
        on = [x for x in lst[bisect.bisect_left(ks, t - WINDOW_S):bisect.bisect_right(ks, t)] if x[1] >= t - grace]
        newest = {}
        for x in on:
            if x[5] not in newest or x[2] > newest[x[5]]:
                newest[x[5]] = x[2]
        out = []
        for trip, made in newest.items():
            ent = {}
            for x in on:
                if x[5] == trip and x[2] == made:
                    k = (x[4], x[6])
                    if k not in ent or x[0] >= ent[k][0]:
                        ent[k] = x
            es = sorted(ent.values(), key=lambda x: (x[4] is None, x[4] or 0))
            out.append((trip, made, [(x[4], x[6], x[3]) for x in es]))
        return out


def trip_routes(arrivals):
    """arrivals.csv -> {trip_id: route_id} (the most common), for the trip updates' route_id (the archive has none)."""
    c = defaultdict(Counter)
    with F.open_text(arrivals) as f:
        for r in csv.DictReader(f):
            if r.get("trip_id"):
                c[r["trip_id"]][r["route_id"]] += 1
    return {t: x.most_common(1)[0][0] for t, x in c.items()}


def build_cases(day, rows, pred_dir, raw_dir, troute, all_rows=False):
    """-> (cases, meta) for the day's filler rows, or every row with all_rows (meta: the row fields kept in the output,
    case index or None)."""
    t0, t1 = day_bounds(day)
    ups = Updates(load_pred_updates(day_files(pred_dir, "pred-updates", day), t0, t1))
    reps = load_reports(day_files(raw_dir, "raw-polls", day), t0, t1)
    rk = {veh: [x[0] for x in v] for veh, v in reps.items()}
    cases, meta = [], []
    for r in rows:
        if r.get("kind") != "filler" and not all_rows:
            continue
        q = r["epoch"] - r["lead"]
        ks = rk.get(r["veh"])
        i = bisect.bisect_right(ks, q) if ks else 0
        m = {"day": day, "route": r["route"], "route_name": r["route_name"], "stop": r["stop"], "veh": r["veh"],
             "lead": r["lead"], "epoch": r["epoch"], "passio_err": r["err"], "kind": r.get("kind"), "case": None}
        if i and q - reps[r["veh"]][i - 1][0] <= REPORT_MAX_S:
            vt, lat, lon, sid, rid, trip, csq, status, bearing, speed = reps[r["veh"]][i - 1]
            bus = {"vehicle": {"id": r["veh"], "label": r["veh"]}, "trip": {"trip_id": trip, "route_id": rid},
                   "position": {"latitude": lat, "longitude": lon, "bearing": bearing, "speed": speed},
                   "stop_id": sid, "current_stop_sequence": csq, "current_status": status, "timestamp": vt}
            trips = [{"trip": t, "route": troute.get(t), "made": made, "u": [[s, st, p] for s, st, p in ent]}
                     for t, made, ent in ups.shown_updates(r["veh"], q)]
            m["case"] = len(cases)
            cases.append({"now": q, "target": r["stop"], "bus": bus, "trips": trips})
        meta.append(m)
    return cases, meta


# ---------------------------------------------------------------- the shipped JS in headless Edge
class Routes:
    """Request handler factory: /web/... from the checkout's web folder, /e34/... from the job folder."""

    @staticmethod
    def make(jobdir, web):
        from run_browser_tests import Handler

        class H(Handler):
            def translate_path(self, path):
                path = path.split("?", 1)[0]
                if path.startswith("/e34/"):
                    return str(Path(jobdir) / path[len("/e34/"):])
                if path.startswith("/web/"):
                    return str(Path(web) / path[len("/web/"):])
                return str(Path(jobdir) / "none")

            def log_message(self, *a):
                pass
        return H


def run_job(edge, port, name, timeout):
    from run_browser_tests import TILE_BLOCK_PAC
    profile = tempfile.mkdtemp(prefix="sb-e34-")
    pac = base64.b64encode(TILE_BLOCK_PAC.encode()).decode()
    cmd = [edge, "--headless=new", "--disable-gpu", "--no-first-run", "--no-default-browser-check", "--disable-extensions",
           "--disable-background-networking", f"--user-data-dir={profile}", "--virtual-time-budget=600000",
           f"--proxy-pac-url=data:application/x-javascript-config;base64,{pac}", "--dump-dom",
           f"http://127.0.0.1:{port}/e34/harness.html?job={name}"]
    try:
        dom = subprocess.run(cmd, capture_output=True, timeout=timeout).stdout.decode("utf-8", "replace")
    finally:
        shutil.rmtree(profile, ignore_errors=True)
    m = re.search(r'<pre id="out">(.*?)</pre>', dom, re.S)
    if not m:
        raise RuntimeError(f"{name}: no output from the harness")
    got = json.loads(html.unescape(m.group(1)))
    if not got.get("ok"):
        raise RuntimeError(f"{name}: {got.get('error')}")
    return got


def cmd_run(a):
    from run_browser_tests import find_edge, Server
    edge = find_edge()
    if not edge:
        raise SystemExit("Microsoft Edge not found (set EDGE=<path>)")
    variants = [None] + [(float(s), int(e)) for s in (a.scales.split(",") if a.scales else []) for e in a.early.split(",")]
    names = ["ship"] + [f"v{round(s * 100)}_{e}" for s, e in variants[1:]]
    preds = F.read_predictions(a.predictions, a.from_, a.to)
    F.mark_rows(preds, a.pred_dir)
    troute = trip_routes(a.arrivals)
    jobdir = Path(tempfile.mkdtemp(prefix="sb-e34-job-"))
    (jobdir / "harness.html").write_text(HARNESS, encoding="utf-8")
    srv = Server(("127.0.0.1", 0), Routes.make(jobdir, a.web))
    threading.Thread(target=srv.serve_forever, daemon=True).start()
    port = srv.server_address[1]
    allmeta, est_max = [], None
    try:
        for day in sorted(preds):
            if not day_files(a.raw_dir, "raw-polls", day):
                print(f"{day}: no raw polls, skipped", flush=True)
                continue
            cases, meta = build_cases(day, preds[day], a.pred_dir, a.raw_dir, troute, a.all_rows)
            res = []
            for k in range(0, len(cases), a.chunk):
                name = f"job-{day}-{k}.json"
                (jobdir / name).write_text(json.dumps({"variants": variants, "cases": cases[k:k + a.chunk]}), encoding="utf-8")
                for attempt in range(3):          # a headless browser now and then fails to load a module: retry
                    try:
                        got = run_job(edge, port, name, a.timeout)
                        break
                    except (RuntimeError, subprocess.TimeoutExpired) as ex:
                        if attempt == 2:
                            raise
                        print(f"{name}: {str(ex)[:120]}; retrying", flush=True)
                est_max = got["estMaxMin"]
                res.extend(got["res"])
            for m in meta:
                g = res[m["case"]] if m["case"] is not None else [None] * len(variants)
                for nm, x in zip(names, g):
                    m[nm], m[nm + "_live"], m[nm + "_away"] = (x if x else (None, None, None))
                m["est_max_min"] = est_max
            allmeta.extend(meta)
            print(f"{day}: {len(meta)} {'' if a.all_rows else 'filler '}rows, {len(cases)} with a bus report", flush=True)
    finally:
        srv.shutdown()
        shutil.rmtree(jobdir, ignore_errors=True)
    cols = ["day", "route", "route_name", "stop", "veh", "lead", "epoch", "passio_err", "kind", "est_max_min"]
    for nm in names:
        cols += [nm, nm + "_live", nm + "_away"]
    F.write_csv(a.out, allmeta, cols)
    print(f"wrote {len(allmeta)} rows -> {a.out}")


# ---------------------------------------------------------------- scoring
def load_rows(path, day_from=None, day_to=None):
    out = []
    with F.open_text(path) as f:
        rd = csv.DictReader(f)
        variants = [c for c in rd.fieldnames if c.endswith("_live")]
        variants = [c[:-5] for c in variants]
        for r in rd:
            if (day_from and r["day"] < day_from) or (day_to and r["day"] > day_to):
                continue
            x = {"day": r["day"], "line": r["route_name"], "lead": int(r["lead"]), "fil": int(r["passio_err"]),
                 "cap": int(r["est_max_min"] or 10), "kind": r.get("kind") or "filler"}
            for v in variants:
                s = r.get(v)
                x[v] = None if s in (None, "") else (int(float(s)), r[v + "_live"] == "1", int(r[v + "_away"] or 0))
            out.append(x)
    return out, variants


def app_view(x, v, cap=True):
    """-> (what the app shows: 'live' / 'est' / 'far' (no minutes) / 'none', error s or None)."""
    g = x.get(v)
    if g is None:
        return "none", None
    shown, live, _ = g
    if live:
        return "live", shown - x["lead"]
    if cap and shown // 60 > x["cap"]:
        return "far", None
    return "est", shown - x["lead"]


def goal_share(rows_by_day, lead):
    """{day: [err]} -> (band B, too late > 1%, late > 2 min, n) pooled (passio_filler.goal_day)."""
    t = [0] * 7
    for v in rows_by_day.values():
        g = F.goal_day(v, lead)
        t = [a + b for a, b in zip(t, g)]
    return (t[2] / t[1] if t[1] else None, t[4] / t[0] if t[0] else None, t[5] / t[0] if t[0] else None, t[0])


def boot_diff(a_by_day, b_by_day, lead, idx, boots=1000, seed=7):
    """95% interval of (b - a) in measure idx (0 band B, 1 too late, 2 late > 2 min) over whole days."""
    days = sorted(set(a_by_day) | set(b_by_day))
    if len(days) < 2:
        return None
    da = {d: F.goal_day(a_by_day.get(d, []), lead) for d in days}
    db = {d: F.goal_day(b_by_day.get(d, []), lead) for d in days}
    pos = {0: (2, 1), 1: (4, 0), 2: (5, 0)}[idx]
    rnd, out = random.Random(seed), []
    for _ in range(boots):
        pick = [rnd.choice(days) for _ in days]
        sa = [sum(da[d][i] for d in pick) for i in range(7)]
        sb = [sum(db[d][i] for d in pick) for i in range(7)]
        if sa[pos[1]] and sb[pos[1]]:
            out.append(sb[pos[0]] / sb[pos[1]] - sa[pos[0]] / sa[pos[1]])
    out.sort()
    return (out[int(0.025 * len(out))], out[int(0.975 * len(out)) - 1]) if out else None


def pc(x, nd=1):
    return "" if x is None else f"{100 * x:.{nd}f}%"


def iv(t):
    return "" if t is None else f"[{100 * t[0]:+.1f} to {100 * t[1]:+.1f}]"


def score(rows, variant="ship", out=sys.stdout):
    """Per lead: Passio's filler vs the app now, on the same rows. Returns {lead: dict}."""
    res = {}
    days = sorted({x["day"] for x in rows})
    print(f"{len(rows)} filler rows, {len(days)} days ({days[0]} to {days[-1]}); app = eta.js variant '{variant}', "
          f"minutes shown up to EST_MAX_MIN {rows[0]['cap'] if rows else ''}", file=out)
    print("band B = allowed error too early to 1% of the lead too late (gross misses out); too late = > 1% of the lead "
          "later than the bus came; [95% interval of app - filler, points, over days]", file=out)
    for lead in L.PRED_LEADS:
        rs = [x for x in rows if x["lead"] == lead]
        if not rs:
            continue
        how = Counter(app_view(x, variant)[0] for x in rs)
        shown = [x for x in rs if app_view(x, variant)[1] is not None]
        fil_d, app_d, fil_all = defaultdict(list), defaultdict(list), defaultdict(list)
        unc_d, fil_unc = defaultdict(list), defaultdict(list)
        for x in rs:
            fil_all[x["day"]].append(x["fil"])
            e2 = app_view(x, variant, cap=False)[1]
            if e2 is not None:
                unc_d[x["day"]].append(e2)
                fil_unc[x["day"]].append(x["fil"])
        for x in shown:
            fil_d[x["day"]].append(x["fil"])
            app_d[x["day"]].append(app_view(x, variant)[1])
        f, s_, fa, u, fu = (goal_share(fil_d, lead), goal_share(app_d, lead), goal_share(fil_all, lead),
                            goal_share(unc_d, lead), goal_share(fil_unc, lead))
        r = {"n": len(rs), "how": dict(how), "shown": len(shown), "filler_all": fa, "filler": f, "app": s_,
             "d_band": boot_diff(fil_d, app_d, lead, 0), "d_late": boot_diff(fil_d, app_d, lead, 1),
             "d_late2": boot_diff(fil_d, app_d, lead, 2), "uncapped": u, "filler_uncapped": fu,
             "d_band_unc": boot_diff(fil_unc, unc_d, lead, 0), "d_late_unc": boot_diff(fil_unc, unc_d, lead, 1)}
        res[lead] = r
        n = len(rs)
        print(f"\n{lead // 60} min ahead: {n} filler rows; the app shows live {pc(how['live'] / n, 0)}, est. "
              f"{pc(how['est'] / n, 0)}, no minutes ({'stops away'}) {pc(how['far'] / n, 0)}, nothing for this bus "
              f"{pc(how['none'] / n, 0)}", file=out)
        print(f"   filler, all its rows       band B {pc(fa[0]):>6}  too late {pc(fa[1]):>6}  late > 2 min {pc(fa[2]):>6}",
              file=out)
        print(f"   rows the app gives minutes ({len(shown)}):", file=out)
        print(f"     filler                   band B {pc(f[0]):>6}  too late {pc(f[1]):>6}  late > 2 min {pc(f[2]):>6}",
              file=out)
        print(f"     app now                  band B {pc(s_[0]):>6} {iv(r['d_band']):17s} too late {pc(s_[1]):>6} "
              f"{iv(r['d_late']):17s} late > 2 min {pc(s_[2]):>6} {iv(r['d_late2'])}", file=out)
        print(f"   estimate without the {rows[0]['cap']} min cap ({u[3]} rows): band B {pc(u[0]):>6} (filler {pc(fu[0])}) "
              f"{iv(r['d_band_unc'])}, too late {pc(u[1]):>6} (filler {pc(fu[1])}) {iv(r['d_late_unc'])}", file=out)
    return res


def by_line(rows, lead=300, variant="ship", out=sys.stdout):
    print(f"\nper line, {lead // 60} min ahead: filler rows | app shows minutes | band B filler / app | too late "
          f"filler / app (same rows)", file=out)
    g = defaultdict(list)
    for x in rows:
        if x["lead"] == lead:
            g[x["line"]].append(x)
    for line, rs in sorted(g.items(), key=lambda kv: -len(kv[1])):
        sh = [x for x in rs if app_view(x, variant)[1] is not None]
        f = goal_share({0: [x["fil"] for x in sh]}, lead)
        s_ = goal_share({0: [app_view(x, variant)[1] for x in sh]}, lead)
        print(f"   {line[:27]:27s} {len(rs):6d} | {pc(len(sh) / len(rs), 0):>4} | {pc(f[0], 0):>4} / {pc(s_[0], 0):>4} | "
              f"{pc(f[1], 0):>4} / {pc(s_[1], 0):>4}", file=out)


def variants_table(rows, variants, out=sys.stdout):
    if len(variants) < 2:
        return
    print("\nvariants (EST_RIDE_SCALE x 100 _ EST_EARLY_S), rows the app gives minutes: band B / too late by lead "
          + "/".join(str(l // 60) for l in L.PRED_LEADS), file=out)
    for v in variants:
        bs, ls = [], []
        for lead in L.PRED_LEADS:
            e = [app_view(x, v)[1] for x in rows if x["lead"] == lead and app_view(x, v)[1] is not None]
            g = goal_share({0: e}, lead)
            bs.append(pc(g[0], 0))
            ls.append(pc(g[1], 0))
        print(f"   {v:10s} band B {'/'.join(bs)} | too late {'/'.join(ls)}", file=out)


def as_shown(rows, variant="ship", out=sys.stdout):
    """Every predictions.csv row (run --all-rows): Passio as the feed sent it vs the app as it shows the same bus at the
    same stop now (live times not filler, its estimate elsewhere, no minutes past EST_MAX_MIN). Returns {lead: dict}."""
    res = {}
    days = sorted({x["day"] for x in rows})
    print(f"\nThe app as shown vs Passio as sent, every predictions.csv row ({len(rows)}, {len(days)} days): band B / too "
          "late; [95% interval of app - Passio, points]", file=out)
    print("   lead | rows | filler | app shows: live / est. / no minutes / nothing | Passio, all rows | Passio, rows "
          "the app gives minutes | app", file=out)
    for lead in L.PRED_LEADS:
        rs = [x for x in rows if x["lead"] == lead]
        if not rs:
            continue
        how = Counter(app_view(x, variant)[0] for x in rs)
        pa, pm, ap = defaultdict(list), defaultdict(list), defaultdict(list)
        for x in rs:
            pa[x["day"]].append(x["fil"])
            e = app_view(x, variant)[1]
            if e is not None:
                pm[x["day"]].append(x["fil"])
                ap[x["day"]].append(e)
        a_, m_, s_ = goal_share(pa, lead), goal_share(pm, lead), goal_share(ap, lead)
        n = len(rs)
        res[lead] = {"n": n, "how": dict(how), "filler_share": sum(x["kind"] == "filler" for x in rs) / n,
                     "passio_all": a_, "passio_same": m_, "app": s_, "d_band": boot_diff(pm, ap, lead, 0),
                     "d_late": boot_diff(pm, ap, lead, 1)}
        r = res[lead]
        print(f"   {lead // 60:>2} min | {n:6d} | {pc(r['filler_share'], 0):>4} | {pc(how['live'] / n, 0):>4} / "
              f"{pc(how['est'] / n, 0):>4} / {pc(how['far'] / n, 0):>4} / {pc(how['none'] / n, 0):>4} | {pc(a_[0])} / "
              f"{pc(a_[1])} | {pc(m_[0])} / {pc(m_[1])} | {pc(s_[0])} {iv(r['d_band'])} / {pc(s_[1])} {iv(r['d_late'])}",
              file=out)
    return res


def cmd_score(a):
    rows, variants = load_rows(a.rows, a.from_, a.to)
    fil = [x for x in rows if x["kind"] == "filler"]
    res = {"filler_rows": score(fil, a.variant)}
    by_line(fil, 300, a.variant)
    variants_table(fil, variants)
    if len(fil) < len(rows):
        res["as_shown"] = as_shown(rows, a.variant)
    if a.json:
        Path(a.json).write_text(json.dumps(res, indent=1, default=str), encoding="utf-8")


def main(argv=None):
    ap = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    sub = ap.add_subparsers(dest="cmd", required=True)
    r = sub.add_parser("run")
    r.add_argument("--pred-dir", required=True)
    r.add_argument("--raw-dir", required=True)
    r.add_argument("--predictions", nargs="+", required=True)
    r.add_argument("--arrivals", required=True, help="arrivals.csv (trip -> route for the trip updates)")
    r.add_argument("--from", dest="from_", required=True)
    r.add_argument("--to", required=True)
    r.add_argument("--out", required=True)
    r.add_argument("--scales", default="", help="EST_RIDE_SCALE values to try besides the shipped module, e.g. 1,0.9")
    r.add_argument("--early", default="0", help="EST_EARLY_S values (s) with --scales")
    r.add_argument("--web", default=str(ROOT / "web"))
    r.add_argument("--all-rows", action="store_true", help="every predictions.csv row, not only the filler ones "
                   "(score's 'the app as shown' table)")
    r.add_argument("--chunk", type=int, default=2500)
    r.add_argument("--timeout", type=int, default=900)
    s = sub.add_parser("score")
    s.add_argument("--rows", required=True)
    s.add_argument("--from", dest="from_")
    s.add_argument("--to")
    s.add_argument("--variant", default="ship")
    s.add_argument("--json")
    a = ap.parse_args(argv)
    {"run": cmd_run, "score": cmd_score}[a.cmd](a)


if __name__ == "__main__":
    main()
