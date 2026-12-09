// Station times on the route page (route.test.html; owner 2026-11-20: "The upcoming arrivals seem to be broken when
// looking at individual routes ... Shouldn't each station have a predicted arrival time when viewing it?"): Passio's
// filler never shows as a live time, every station gets a time (live, est. from a bus of the route, or Scheduled from the
// timetable while the route is scheduled now), each mark is explained in the footer and said to screen readers.
import { test, eq, ok } from "./lib.js";
import { renderRoute, stationTime, stationSay, stationFoot, schedGhosts, ghostText } from "../js/ui/views/route.js";
import { markFiller, timeWords, ETA_NOTES, ETA_WORDS, _resetEta, _setLineScale } from "../js/core/eta.js";
import { clock } from "../js/core/time.js";
import { fixture, NOW } from "./views-fixtures.js";
import { serviceFixture } from "./route-fixtures.js";

/** Riding minutes between two stops of R1 (data/segments.json stand-in): Main & 1st > Library 3, Library > Hospital 4. */
/** The fixture's lines show minutes (core/eta.js per-line rule: unlisted lines get the stops-away words), restored after. */
const LINES = { R1: 1, R2: 1, R3: 1 };
const lines = (fn) => async () => { _setLineScale(LINES); try { return await fn(); } finally { _setLineScale(); } };
const RIDE = { "S1>S2": 3, "S2>S3": 4 };
const ride = (rid, a, b) => (rid === "R1" ? RIDE[`${a}>${b}`] ?? null : null);
const longRide = (rid, a, b) => (rid === "R1" ? { "S1>S2": 3, "S2>S3": 12 }[`${a}>${b}`] ?? null : null);

/** R1 with trip t1 naming bus v1 (as Passio's feeds do: the trip update carries the position's vehicle id). */
const live = (over = {}) => {
  const f = fixture({ routeId: "R1", view: "route", ...over });
  f.trips = f.trips.map((t) => (t.trip.trip_id === "t1" ? { ...t, vehicle: { id: "v1", label: "101" } } : t.trip.trip_id === "t3" ? { ...t, vehicle: { id: "v3", label: "103" } } : t));
  return f;
};
/** R1 with Passio's filler: Library and Hospital carry Main & 1st's time + 2 s and + 4 s (data/live.js marks them). */
const filler = (over = {}) => {
  const f = live(over);
  f.trips = f.trips.map((t) => (t.trip.trip_id === "t1" ? markFiller({ ...t, stop_time_update: [
    { stop_id: "S1", arrival: { time: NOW + 120 } }, { stop_id: "S2", arrival: { time: NOW + 122 } }, { stop_id: "S3", arrival: { time: NOW + 124 } }] }) : t));
  return f;
};
const cells = (h) => {
  const d = document.createElement("div");
  d.innerHTML = h;
  return [...d.querySelectorAll(".v-tlbtn")].map((b) => {
    const e = b.querySelector(".v-tleta"), c = e.cloneNode(true);
    c.querySelector(".v-tlwho")?.remove();
    return { name: b.querySelector(".v-prim").textContent, text: c.textContent, tag: e.querySelector(".v-tlwho")?.textContent || "", cls: e.className, label: b.getAttribute("aria-label") };
  });
};
const foot = (h) => { const d = document.createElement("div"); d.innerHTML = h; return d.querySelector(".v-route > .v-foot")?.textContent || ""; };

/** A night route in service at NOW (Fri 2:00 AM Chicago: Thursday's service runs to 4:29 AM) with a timetable. */
const scheduled = (over = {}) => {
  const svc = serviceFixture();
  svc.routes.R1 = svc.routes.N;
  const mid = NOW - 2 * 3600;   // Chicago midnight
  const timetable = { v: 1, feed: { start: "2027-01-01", end: "2027-02-01" }, services: { S: { days: "1111111", start: "2026-01-01", end: "2027-12-31" } }, dates: {},
    routes: { R1: [{ stops: ["S1", "S2", "S3"], t: [0, 120, 300], starts: { S: [7500, 9300] } }] } };
  const f = fixture({ routeId: "R1", view: "route", service: svc, timetable, ...over });
  f.buses = f.buses.filter((b) => b.trip.route_id !== "R1");
  f.trips = f.trips.filter((t) => t.trip.route_id !== "R1");
  return { f, mid };
};

// Owner 2026-12-08 ("laid out in a confusing way"): with no live bus the stations' Scheduled times jump back where the
// timetable has a bus out (the stations behind it wait for the next trip); the page says where that bus is.
test("route eta: schedGhosts finds where the timetable puts a bus: a Scheduled time later than the next station's", () => {
  const s = (t) => ({ t, kind: "sched" });
  eq(schedGhosts([s(100), s(200), s(300)], false), [], "times in order: no bus out");
  eq(schedGhosts([s(500), s(220), s(400)], false), [0], "passed the first station, heading to the second");
  eq(schedGhosts([s(100), s(200), s(50)], true), [1, 2].filter((i) => i === 1), "a loop: between the 2nd and 3rd");
  eq(schedGhosts([s(300), s(100), s(200)], true), [0], "a loop's wrap (last to first) counts too: 200 < 300 is in order");
  eq(schedGhosts([s(300), { t: 100, kind: "live" }, s(200)], false), [], "only Scheduled times next to each other");
  eq(schedGhosts([s(300), null, s(200)], false), [], "a station without a time breaks the chain");
  eq(schedGhosts([s(9), s(1)], true), [0], "two stations: no wrap back to the first");
  eq(ghostText("Ellis Ave & 57th St", "Levi Hall (W)"), "Scheduled bus between Ellis Ave & 57th St and Levi Hall (W), not live");
});

test("route eta: a scheduled bus out on the route is listed and marked on the rail (dashed, not live), live buses never", lines(() => {
  _resetEta();
  const { f, mid } = scheduled();
  f.timetable.routes.R1[0].starts.S = [7100, 7500, 9300];   // a trip left Main & 1st at 1:58 AM: Library 2:00, Hospital 2:03
  const h = renderRoute(f, NOW, { ride }), c = cells(h);
  eq(c.map((x) => x.text), [clock(mid + 7500), clock(mid + 7220), clock(mid + 7400)], "Main & 1st waits for the next trip");
  const d = document.createElement("div");
  d.innerHTML = h;
  eq([...d.querySelectorAll(".r-ghosts li")].map((li) => li.textContent), ["Scheduled bus between Main & 1st and Library, not live"]);
  eq(d.querySelector(".r-ghosts").getAttribute("aria-label"), "Where the timetable puts the buses");
  const rail = [...d.querySelectorAll(".v-tlstop")].map((li) => !!li.querySelector(".r-bus.is-sched"));
  eq(rail, [true, false, false], "the marker sits on the rail after Main & 1st");
  eq(d.querySelector(".r-bus.is-sched").getAttribute("aria-hidden"), "true", "decorative: the list says it");
  ok(!d.querySelector(".r-ghosts button"), "nothing to pick: it is the timetable, not a bus");
  const lv = renderRoute(live(), NOW, { ride });
  ok(!lv.includes("r-ghosts") && !lv.includes("is-sched\""), "a live bus on the route: its own list, no timetable marker");
}));

test("route eta: Passio's filler is never shown as a live time; those stations get est. times from the bus", lines(() => {
  _resetEta();
  const c = cells(renderRoute(filler(), NOW, { ride }));
  eq(c.map((x) => [x.text, x.tag]), [["2 min", ""], ["~5 min", "est."], ["~9 min", "est."]], "live at its next stop, then the ride: 2 + 3, + 4 min");
  ok(!c.slice(1).some((x) => x.text === "2 min"), "the filler's \"2 min\" at Library and Hospital is gone");
  eq(c[1].label, "Library, next bus in about 5 min, estimated");
  ok(c[1].cls.includes("is-est") && !c[0].cls.includes("is-est"), "est. rows carry their own class (CSS), live rows none");
  _resetEta();
  const raw = cells(renderRoute(filler(), NOW));
  eq(raw[0].text, "2 min", "the real (head) time stays live without ride data");
  ok(!raw.slice(1).some((x) => /min/.test(x.text)), "no ride data: nothing invented");
}));

test("route eta: the footer explains each mark shown, one sentence each", lines(() => {
  _resetEta();
  eq(foot(renderRoute(filler(), NOW, { ride })), `${ETA_NOTES.live} ${ETA_NOTES.est}`);
  eq(cells(renderRoute(live(), NOW, { ride })).map((x) => x.text), ["2 min", "5 min", "10 min"], "real times everywhere: all live");
  eq(foot(renderRoute(live(), NOW, { ride })), "Times are live predictions. Bus positions are approximate.", "only live times: as before");
  eq(stationFoot(new Set(["live", "sched"])), `${ETA_NOTES.live} ${ETA_NOTES.sched}`);
  eq(stationFoot(new Set(["far"])), ETA_NOTES.live, "Not live explains itself");
  eq(stationFoot(new Set(["est"]), "Live data delayed."), `Live data delayed. ${ETA_NOTES.est}`, "a stale feed's note comes first");
}));

test("route eta: an estimate past EST_MAX_MIN says how many stops away the bus is, not live (no minutes)", lines(() => {
  _resetEta();
  const c = cells(renderRoute(filler(), NOW, { ride: longRide }));
  eq([c[2].text, c[2].tag], ["2 stops away", "Not live"], "Hospital at about 17 min");
  eq(c[2].label, "Hospital, next bus is 2 stops away, not live");
  ok(c[2].cls.includes("is-far"), "its own class (smaller words)");
  eq(foot(renderRoute(filler(), NOW, { ride: longRide })), `${ETA_NOTES.live} ${ETA_NOTES.est}`, "Library's est. is still shown");
}));

test("route eta: a route scheduled now with no reporting bus shows the timetable's next time, marked Scheduled", lines(() => {
  _resetEta();
  const { f, mid } = scheduled();
  const h = renderRoute(f, NOW, { ride });
  const c = cells(h);
  eq(c.map((x) => [x.text, x.tag]), [[clock(mid + 7500), "Scheduled"], [clock(mid + 7620), "Scheduled"], [clock(mid + 7800), "Scheduled"]]);
  eq(c[0].label, `Main & 1st, next bus scheduled ${clock(mid + 7500)}, not live`);
  ok(c.every((x) => x.cls.includes("is-sched")), "class is-sched");
  eq(foot(h), `${ETA_NOTES.live} ${ETA_NOTES.sched}`);
  ok(h.includes("can&#39;t confirm it&#39;s running") || h.includes("can't confirm it's running"), "the no-live note stays");
  // the timetable not loaded yet: no times (the page fills in once data/timetable.js has loaded it)
  ok(cells(renderRoute({ ...f, timetable: null }, NOW, { ride })).every((x) => x.text === "" && /no prediction$/.test(x.label)));
  // closed (not scheduled now): no Scheduled times, ever
  const closed = cells(renderRoute({ ...f, service: serviceFixture() }, NOW, { ride }));   // R1 = weekdays 7 AM to 7:25 PM
  ok(closed.every((x) => x.text === "" && x.tag === ""), "a closed route keeps no times");
}));

test("route eta: a station a reporting bus cannot reach gets the timetable's time; the bus's stations keep theirs", lines(() => {
  _resetEta();
  const { f, mid } = scheduled();
  // a bus of R1 heading to Library: Main & 1st is behind it (a line, not a loop)
  f.buses = [...f.buses, { vehicle: { id: "v1", label: "101" }, position: { latitude: 41.791, longitude: -87.6 }, trip: { trip_id: "t1", route_id: "R1" }, timestamp: NOW - 5, stop_id: "S2", current_stop_sequence: 2 }];
  f.trips = [...f.trips, { trip: { trip_id: "t1", route_id: "R1" }, vehicle: { id: "v1", label: "101" }, stop_time_update: [{ stop_id: "S2", stop_sequence: 2, arrival: { time: NOW + 60 } }] }];
  const c = cells(renderRoute(f, NOW, { ride }));
  eq(c.map((x) => [x.text, x.tag]), [[clock(mid + 7500), "Scheduled"], ["1 min", ""], ["~5 min", "est."]]);
  eq(foot(renderRoute(f, NOW, { ride })), `${ETA_NOTES.live} ${ETA_NOTES.est} ${ETA_NOTES.sched}`);
}));

test("route eta: a picked bus shows its own est. times, never another bus's or the timetable's", lines(() => {
  _resetEta();
  const s = filler({ busId: "v1" });
  const c = cells(renderRoute(s, NOW, { ride }));
  eq(c.map((x) => [x.text, x.tag]), [["2 min", ""], ["~5 min", "est."], ["~9 min", "est."]]);
  eq(c[1].label, "Library, Bus 101 in about 5 min, estimated");
  const { f } = scheduled();
  f.buses = [...f.buses, { vehicle: { id: "v1", label: "101" }, position: { latitude: 41.791, longitude: -87.6 }, trip: { trip_id: "t1", route_id: "R1" }, timestamp: NOW - 5, stop_id: "S2", current_stop_sequence: 2 }];
  const p = cells(renderRoute({ ...f, busId: "v1" }, NOW, { ride }));
  eq([p[0].text, p[0].tag], ["", ""], "behind the picked bus: no time (the timetable's would be another bus)");
  eq(p[0].label, "Main & 1st, no prediction for Bus 101");
}));

test("route eta: a stale feed keeps its ~ on live times; est. times keep their mark", lines(() => {
  _resetEta();
  const s = filler({ lastOk: NOW - 200, feedTs: NOW - 200 });
  const c = cells(renderRoute(s, NOW, { ride }));
  eq([c[0].text, c[1].text, c[1].tag], ["~2 min", "~5 min", "est."]);
  eq(c[0].label, "Main & 1st, next bus in about 2 min, a bus is heading here");
  ok(!foot(renderRoute(s, NOW, { ride })).startsWith(ETA_NOTES.live), "the stale note replaces the first sentence");
}));

test("route eta: stationTime and stationSay (the words, iOS RouteDetailView the same)", lines(() => {
  _resetEta();
  const s = filler();
  eq(stationTime(s, "R1", "S2", NOW, { ride }).kind, "est");
  eq(stationTime(s, "R1", "S1", NOW, { ride }).kind, "live");
  eq(stationTime({ ...s, liveLoaded: true, buses: [], trips: [] }, "R1", "S1", NOW, { ride }), null, "nothing reports, not scheduled: null");
  const say = (row) => stationSay("next bus", row, timeWords(row, NOW, false));
  eq(say({ t: NOW + 180, kind: "live" }), "next bus in 3 min");
  eq(say({ t: NOW + 20, kind: "live" }), "next bus now");
  eq(say({ t: NOW + 300, kind: "est", away: 1 }), "next bus in about 5 min, estimated");
  eq(say({ t: NOW + 1500, kind: "est", away: 3 }), "next bus is 3 stops away, not live");
  eq(say({ t: NOW + 1500, kind: "est", away: 0 }), `a bus is heading here, ${ETA_WORDS.notLiveSay}`);
  eq(stationSay("Bus 2", { t: NOW + 1500, kind: "est", away: 0 }, timeWords({ t: NOW + 1500, kind: "est", away: 0 }, NOW)), "Bus 2 is heading here, not live");
  eq(say({ t: NOW + 900, kind: "sched" }), `next bus scheduled ${clock(NOW + 900)}, not live`);
  eq(stationSay("next bus", null, null), "no prediction");
  eq(stationSay("Bus 2", null, null, "Bus 2"), "no prediction for Bus 2");
}));

test("route eta: no dash characters, escaped, and at most one middle dot under a time", lines(() => {
  _resetEta();
  const f = filler();
  f.buses = [...f.buses, { vehicle: { id: "v3", label: "103" }, position: { latitude: 41.7935, longitude: -87.597 }, trip: { trip_id: "t3", route_id: "R1" }, timestamp: NOW - 5, stop_id: "S3", current_stop_sequence: 3 }];
  const h = renderRoute(f, NOW, { ride }), c = cells(h);
  ok(!/[–—]/.test(h.replace(/<[^>]*>/g, "")), "no en / em dash");
  ok(c.every((x) => (x.tag.match(/·/g) || []).length <= 1), c.map((x) => x.tag).join(" | "));
  ok(c.some((x) => x.tag === "est. · Bus 1" || x.tag === "est. · Bus 2"), "an est. on a line with two buses names its bus: " + c.map((x) => x.tag).join(" | "));
}));
