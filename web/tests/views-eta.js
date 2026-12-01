// Station times on the stop page and the shared rows (views.test.html; owner 2026-11-20: "Shouldn't each station have a
// predicted arrival time when viewing it?"): live Passio times (never its filler), est. from a bus of the route, and
// the timetable's Scheduled time for a route scheduled now that no bus gives a time at the stop. Each kind is shown in
// words in the row (never color alone), explained under the list and said to screen readers.
import { test, eq, ok } from "./lib.js";
import { renderStop, stopRows, metaStop, SCHED_ONLY_NOTE } from "../js/ui/views/stop.js";
import { stationEta, kindTag, stationWhen, arrivalRow } from "../js/ui/components.js";
import { markFiller, ETA_NOTES, _resetEta, _setLineScale } from "../js/core/eta.js";
import { clock } from "../js/core/time.js";
import { fixture, NOW } from "./views-fixtures.js";
import { serviceFixture } from "./route-fixtures.js";

/** The fixture's lines show minutes (core/eta.js per-line rule: unlisted lines get the stops-away words), restored after. */
const LINES = { R1: 1, R2: 1, R3: 1 };
const lines = (fn) => async () => { _setLineScale(LINES); try { return await fn(); } finally { _setLineScale(); } };
const ride = (rid, a, b) => (rid === "R1" ? { "S1>S2": 3, "S2>S3": 4 }[`${a}>${b}`] ?? null : null);
/** The fixture with each trip update naming its bus (as Passio's feeds do) and Passio's filler on R1 after Main & 1st. */
const base = (over = {}) => {
  const f = fixture({ view: "stop", stopId: "S2", ...over });
  f.trips = f.trips.map((t) => ({ ...t, vehicle: { id: { t1: "v1", t2: "v2", t3: "v3", t4: "v4" }[t.trip.trip_id], label: t.vehicle.label } }));
  f.trips = f.trips.map((t) => (t.trip.trip_id === "t1" ? markFiller({ ...t, stop_time_update: [
    { stop_id: "S1", arrival: { time: NOW + 120 } }, { stop_id: "S2", arrival: { time: NOW + 122 } }, { stop_id: "S3", arrival: { time: NOW + 124 } }] }) : t));
  return f;
};
/** R1 scheduled now (Fri 2:00 AM: Thursday night's service) with a timetable; no R1 bus reports. */
const sched = (over = {}) => {
  const svc = serviceFixture();
  svc.routes.R1 = svc.routes.N;
  const timetable = { v: 1, feed: { start: "2027-01-01", end: "2027-02-01" }, services: { S: { days: "1111111", start: "2026-01-01", end: "2027-12-31" } }, dates: {},
    routes: { R1: [{ stops: ["S1", "S2", "S3"], t: [0, 120, 300], starts: { S: [7500, 9300] } }] } };
  const f = base({ stopId: "S1", service: svc, timetable, ...over });
  f.buses = f.buses.filter((b) => b.trip.route_id !== "R1");
  f.trips = f.trips.filter((t) => t.trip.route_id !== "R1");
  return { f, mid: NOW - 2 * 3600 };
};
const rows = (h) => {
  const d = document.createElement("div");
  d.innerHTML = h;
  return [...d.querySelectorAll(".v-arrivals .row.arr")].map((r) => ({ eta: r.querySelector(".eta")?.textContent.replace(/\s+/g, " ").trim(), sec: r.querySelector(".sec")?.textContent || "", cls: r.querySelector(".eta")?.className || "", label: r.getAttribute("aria-label") }));
};
const text = (h, sel) => { const d = document.createElement("div"); d.innerHTML = h; return [...d.querySelectorAll(sel)].map((e) => e.textContent); };

test("stop eta: Passio's filler is never a live time; the bus's own estimate takes its place, marked est.", lines(() => {
  _resetEta();
  const s = base();
  eq(stopRows(s, "S2", NOW, { ride }).map((r) => [r.rid, r.kind, r.t - NOW]), [["R2", "live", 240], ["R1", "est", 300]]);
  const r = rows(renderStop(s, NOW, { ride }));
  eq(r.map((x) => x.eta), ["4 min", "~5 min"]);
  ok(/Live/.test(r[0].sec) && !/est\./.test(r[0].sec), "the live row keeps its Live label");
  ok(r[1].sec.startsWith("est.") && !/Live/.test(r[1].sec), "the est. row says est. in the Live label's place: " + r[1].sec);
  ok(r[1].cls.includes("est") && !r[0].cls.includes("est"), "its time in the est. style");
  eq(r[1].label, "Route R1, Red Line, arrives in about 5 minutes, estimated");
  eq(text(renderStop(s, NOW, { ride }), ".v-etanote"), [ETA_NOTES.est], "the mark is explained under the list");
  _resetEta();
  eq(stopRows(s, "S2", NOW).map((r) => [r.rid, r.kind, r.status || ""]), [["R2", "live", ""], ["R1", "none", "Running, no time here yet"]], "no ride data: nothing invented (the filler stays hidden); the running line says so");
}));

test("stop eta: a route scheduled now that no bus gives a time here shows the timetable's next time, marked Scheduled", lines(() => {
  _resetEta();
  const { f, mid } = sched();
  const r = rows(renderStop(f, NOW, { ride }));
  eq(r.map((x) => x.eta), [clock(mid + 7500), "6 min"], "Scheduled 2:05 AM, then R3's live time (400 s), by time");
  ok(r[0].sec.startsWith("Scheduled") && r[0].cls.includes("sched"), r[0].sec);
  eq(r[0].label, `Route R1, Red Line, scheduled ${clock(mid + 7500)}, not live`);
  const h = renderStop(f, NOW, { ride });
  eq(text(h, ".v-etanote"), [ETA_NOTES.sched]);
  eq(text(h, ".v-schednote"), [], "a live time is there too: no only-scheduled note");
  // hidden routes get no Scheduled time
  eq(stopRows({ ...f, hiddenRoutes: ["R1"] }, "S1", NOW, { ride }).map((x) => x.rid), ["R3"]);
  // not scheduled now (R1 = weekdays 7 AM to 7:25 PM): no Scheduled time
  eq(stopRows({ ...f, service: serviceFixture() }, "S1", NOW, { ride }).map((x) => x.kind), ["live"]);
  // the timetable not loaded yet: none (the page fills in once data/timetable.js has it)
  eq(stopRows({ ...f, timetable: null }, "S1", NOW, { ride }).map((x) => [x.kind, x.status || ""]), [["live", ""], ["none", "Scheduled now, no live location"]], "until it loads: the line says it is scheduled");
}));

test("stop eta: only Scheduled times: the note says no bus confirms them, with the official number", lines(() => {
  _resetEta();
  const { f, mid } = sched();
  f.trips = f.trips.filter((t) => t.trip.route_id !== "R3");
  const h = renderStop(f, NOW, { ride });
  eq(rows(h).map((x) => x.eta), [clock(mid + 7500)]);
  eq(text(h, ".v-schednote"), [SCHED_ONLY_NOTE]);
  ok(SCHED_ONLY_NOTE.includes("773.702.8181"), "the official number");
  ok(!h.includes("No upcoming arrivals"), "never 'no arrivals' over a timetable time");
}));

test("stop eta: the shared row parts say the kind in words", lines(() => {
  const now = NOW;
  eq(stationEta({ t: now + 300, kind: "est", away: 1 }, { now }).replace(/<[^>]*>/g, ""), "~5 min");
  ok(stationEta({ t: now + 20, kind: "est", away: 0 }, { now }).includes("~1<"), "an estimate is never Now");
  ok(stationEta({ t: now + 1500, kind: "est", away: 3 }, { now }).includes(">3 stops away<"), "past 10 min: words");
  eq(stationEta({ t: now + 1500, kind: "est" }, { now }), "", "past 10 min without away: nothing");
  ok(stationEta({ t: now + 900, kind: "sched" }, { now }).includes(clock(now + 900)), "Scheduled: the clock time");
  eq(stationEta({ t: now + 180, kind: "live" }, { now }).replace(/<[^>]*>/g, ""), "3 min", "live: as before");
  eq(stationEta({ t: now + 180 }, { now, stale: true }).replace(/<[^>]*>/g, ""), "~3 min", "no kind = live; stale keeps ~");
  eq([kindTag({ t: now + 300, kind: "est", away: 1 }, now), kindTag({ t: now + 1500, kind: "est", away: 3 }, now), kindTag({ t: now + 300, kind: "sched" }, now), kindTag({ t: now + 300 }, now)], ["est.", "Not live", "Scheduled", ""]);
  eq(stationWhen({ t: now + 60, kind: "est", away: 0 }, now), "arrives in about 1 minute, estimated");
  eq(stationWhen({ t: now + 1500, kind: "est", away: 2 }, now), "2 stops away, not live");
  eq(stationWhen({ t: now + 1500, kind: "est", away: 0 }, now), "a bus is heading here, not live");
  eq(stationWhen({ t: now + 10, kind: "live" }, now), "arriving now");
  // a hostile route name stays escaped in an est. row
  const h = arrivalRow({ rid: "R3", t: now + 300, kind: "est", away: 1 }, fixture({}), { now, action: "route:open" });
  ok(!h.includes("<script>") && h.includes("est."), "escaped");
}));

test("stop eta: the collapsed header names the next live time (an estimate gets est., never the live dot)", lines(() => {
  _resetEta();
  const s = base();
  ok(/^B · 4 min$/.test(metaStop(s, NOW)), metaStop(s, NOW));
  const { f } = sched();
  f.trips = f.trips.filter((t) => t.trip.route_id !== "R3");
  eq(metaStop(f, NOW), "", "a Scheduled time is not the next bus in the header");
}));

test("nearby eta: compact rows say the kind in words; no leave time where no minutes are shown", lines(async () => {
  const { guidedRow, favoritesHTML, subText, whenSay } = await import("../js/ui/views/nearby-cards.js");
  _resetEta();
  const s = base(), now = NOW, txt = (h) => { const d = document.createElement("div"); d.innerHTML = h; return d.textContent.replace(/\s+/g, " "); };
  const near = guidedRow({ rid: "R1", t: now + 300, kind: "est", away: 1, vehicleId: "v1" }, s, now, 2);
  ok(/est\./.test(txt(near)) && /Leave in 3 min, est\./.test(txt(near)), "an est. within 10 min keeps its leave time: " + txt(near));
  const far = guidedRow({ rid: "R1", t: now + 1500, kind: "est", away: 3, vehicleId: "v1" }, s, now, 2);
  ok(/3 stops away/.test(txt(far)) && /Not live/.test(txt(far)) && !/Leave/.test(txt(far)), "past 10 min: words, Not live, no leave time: " + txt(far));
  eq(subText(s, { rid: "R1", t: now + 60, kind: "live" }, "Bus 2", now), "Red Line · Bus 2");
  eq(subText(s, { rid: "R1", t: now + 300, kind: "est", away: 1 }, "Bus 2", now), "est. · Red Line, Bus 2", "one middle dot at most");
  eq(subText(s, { rid: "R1", t: now + 300, kind: "est", away: 1 }, "", now), "est. · Red Line");
  eq(whenSay({ t: now + 240, kind: "live" }, now, false), "in 4 minutes");
  eq(whenSay({ t: now + 240, kind: "live" }, now, true), "in 4 minutes, estimate");
  eq(whenSay({ t: now + 300, kind: "est", away: 1 }, now, false), "arrives in about 5 minutes, estimated");
  // a favorite whose next "time" was Passio's filler: the filler never shows, the next real time does
  const fav = favoritesHTML({ ...s, favStops: ["S2"] }, now);
  ok(/in 4 minutes/.test(fav) && !/in 2 minutes/.test(fav), "R1's filler 2 min at Library is not the next bus; Blue Loop's live 4 min is");
}));

test("my routes eta: a favorite's next time is never Passio's filler", lines(async () => {
  const { renderMyRoutes } = await import("../js/ui/views/myroutes.js");
  _resetEta();
  const h = renderMyRoutes({ ...base(), view: "myroutes", favStops: ["S2"] }, NOW);
  const d = document.createElement("div");
  d.innerHTML = h;
  const row = [...d.querySelectorAll("button")].find((b) => b.dataset.action === "stop:open" && b.dataset.id === "S2");
  ok(row, "the favorite row");
  ok(/in 4 min/.test(row.getAttribute("aria-label")) && !/in 2 min/.test(row.getAttribute("aria-label")), row.getAttribute("aria-label"));
}));

test("stop lines (owner 2026-11-30): every line serving the stop shows its next time and which bus, never a blank", () => {
  _resetEta();
  // the shipped per-line rule: the fixture's R1 is not in the table, so its estimate is the stops-away words
  const s = base();
  const r = rows(renderStop(s, NOW, { ride }));
  eq(r.map((x) => [x.eta, x.sec]), [["4 min", "Live · Bus 202"], ["1 stop away", "Not live · Bus 101"]], "each line: its time and its bus");
  eq(r[1].label, "Route R1, Red Line, 1 stop away, not live");
  // a line's next row always stays, past the row limit
  eq(stopRows(s, "S2", NOW, { ride, max: 1 }).map((x) => x.rid), ["R2", "R1"]);
  // later buses of a line fill the list by time (Bus 1 and Bus 2 both listed)
  const two = base({ stopId: "S1" });
  two.buses = [...two.buses, { vehicle: { id: "v3", label: "103" }, position: { latitude: 41.7935, longitude: -87.597 }, trip: { trip_id: "t3", route_id: "R1" }, timestamp: NOW - 5, stop_id: "S3", current_stop_sequence: 3 }];
  const rr = stopRows(two, "S1", NOW, { ride }).filter((x) => x.rid === "R1");
  eq(rr.map((x) => [x.kind, x.vehicleId, x.t - NOW]), [["live", "v1", 120], ["live", "v3", 1500]]);
  ok(text(renderStop(two, NOW, { ride }), ".v-arrivals .sec").some((t) => t.includes("Bus 2")), "the second bus is named too");
  // a running line with no time here: a row that says so and opens the line
  const quiet = base({ stopId: "S1" });
  quiet.trips = [];
  const d = document.createElement("div");
  d.innerHTML = renderStop(quiet, NOW, { ride });
  const nt = d.querySelector(".row.arr.is-notime");
  ok(nt && nt.dataset.action === "route:open" && nt.dataset.id === "R1", "opens the line");
  eq(nt.querySelector(".sec").textContent, "Running, no time here yet");
  eq(nt.getAttribute("aria-label"), "Route R1, Red Line, running, no time here yet");
});
