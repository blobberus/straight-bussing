// ui/views/route.js render tests (bus rail, hours & service).
import { test, eq, ok } from "./lib.js";
import { renderRoute, renderService, busPositions, routeClosed, routeStatusText } from "../js/ui/views/route.js";
import { fixture, NOW } from "./views-fixtures.js";
import { serviceFixture, utc } from "./route-fixtures.js";

const D = "to";   // clock ranges: "7:00 AM to 7:25 PM" (no dash characters, docs/DESIGN.md "Copy")
const svcState = (over = {}) => fixture({ routeId: "R1", service: serviceFixture(), ...over });

test("route rail: bus approaching the first stop of a line route", () => {
  const p = busPositions(fixture({ routeId: "R1" }), "R1", NOW);
  eq(p.length, 1);
  eq([p[0].next, p[0].prev, p[0].stale], [0, null, false]);
  eq(p[0].text, "Bus 101 approaching Main & 1st");
});

test("route rail: bus between two stops, fraction by distance, stale labeled", () => {
  const s = fixture({ routeId: "R1" });
  s.buses = [{ vehicle: { id: "v9", label: "12" }, position: { latitude: 41.7915, longitude: -87.6 }, trip: { trip_id: "t1", route_id: "R1" }, timestamp: NOW - 300, stop_id: "S2" }];
  const [b] = busPositions(s, "R1", NOW);
  eq([b.prev, b.next], [0, 1]);
  ok(b.frac > 0.6 && b.frac < 0.9, "closer to Library: " + b.frac);
  ok(b.stale && b.text.startsWith("Bus 12 between Main & 1st and Library, heading to Library, location from"), b.text);
  const h = renderRoute(s, NOW);
  ok(h.includes('class="r-bus is-stale"'), "stale marker");
  ok(h.includes("Bus 12 heading here &middot; seen"), "stale pill says when it was seen");
  ok(h.includes("between Main &amp; 1st and Library"), "bus list text escaped");
});

test("route rail: loop routes wrap (first stop's previous is the last stop)", () => {
  const s = fixture({ routeId: "R2" });
  const [b] = busPositions(s, "R2", NOW);
  eq([b.next, b.prev], [0, 2]);
  ok(b.text.includes("between Far Stop and Hospital"), b.text);
  const h = renderRoute(s, NOW);
  ok(h.includes("Loop: continues to Hospital"));
  ok(h.includes("is-loopend"));
  eq((h.match(/class="r-seg"/g) || []).length, 3, "loop: a rail segment after every stop");
  eq((renderRoute(fixture({ routeId: "R1" }), NOW).match(/class="r-seg"/g) || []).length, 2, "line: none after the last stop");
});

test("route: the Schedule section from schedule data", () => {
  const h = renderRoute(svcState(), NOW);                     // NOW = Fri 2:00 AM CST
  ok(h.includes('<h2 class="r-h" id="r-svc-h">Schedule</h2>'));
  ok(h.includes("Mon-Fri") && h.includes("Sat-Sun") && h.includes("No service"));
  ok(!/[–—]/.test(h), "no en / em dash in the route view");
  ok(h.includes("Not scheduled now"), "2 AM is outside 7 AM - 7:25 PM");
  ok(h.includes(`<span class="r-k">Today</span> 7:00 AM ${D} 7:25 PM`));
  ok(h.includes("Scheduled buses by hour, today"));
  ok(h.includes("<li>8 AM to 11 AM: 3 buses</li>"), "accessible text for the bars, one group per line");
  ok(h.includes("official published schedule"), "labeled as schedule data");
  ok(h.includes("No schedule changes in the next 30 days."));
});

test("route: after midnight the status line shows the service day, never 'Today No service · Scheduled now'", () => {
  const night = { first: "06:30", last: "24:25", trips: 9, buses: Array(24).fill(1), spans: [["06:30", "24:25"]] };
  const svc = serviceFixture();
  svc.routes.R1 = { days: { fri: night }, exceptions: [] };
  const t = Date.parse("2026-10-10T05:10:00Z") / 1000;   // Sat 12:10 AM CDT
  const h = renderRoute(svcState({ service: svc, lastOk: t, feedTs: t }), t);
  ok(h.includes(`<span class="r-k">Friday service</span> 6:30 AM ${D} 12:25 AM`) && h.includes("Scheduled now"), h.slice(0, 600));
  ok(!h.includes(`<span class="r-k">Today</span> No service`), "not the calendar date's 'No service'");
});

test("route: route alerts listed under schedule changes, escaped", () => {
  const alerts = [{ header_text: { translation: [{ text: "Detour on <53rd>", language: "en" }] }, active_period: [{ start: NOW - 60, end: NOW + 3600 }], informed_entity: [{ route_id: "R1" }] },
    { header_text: "Other route", informed_entity: [{ route_id: "R2" }] }];
  const h = renderService(svcState({ alerts }), "R1", NOW);
  ok(h.includes("Service alert</span> Detour on &lt;53rd&gt;"));
  ok(!h.includes("No schedule changes"), "no \"No schedule changes\" line under a listed alert");
  ok(!h.includes("Other route"));
  ok(renderService(fixture({ alerts }), "R1", NOW).includes("Detour"), "alerts shown even without schedule data");
  eq(renderService(fixture({}), "R1", NOW), "", "no schedule + no alerts = no section");
});

test("route: an alert naming Passio's own route id shows on its route (DC-009: the North alert named 38734)", () => {
  const base = fixture().routes, routes = { ...base, R1: { ...base.R1, alias_ids: ["38734"] } };
  const north = { header_text: "The North route will run every 30 minutes", active_period: [], informed_entity: [{ route_id: "38734" }] };
  ok(renderService(svcState({ routes, alerts: [north] }), "R1", NOW).includes("Service alert</span> The North route will run every 30 minutes"), "on its route");
  ok(!renderService(svcState({ routes, alerts: [north] }), "R2", NOW).includes("North route"), "never on another route");
  ok(!renderService(svcState({ alerts: [north] }), "R1", NOW).includes("North route"), "no alias data: not placed on a route");
});

test("route: hidden note honors journeys; hostile names escaped", () => {
  ok(renderRoute(fixture({ routeId: "R1", hiddenRoutes: ["R1"] }), NOW).includes("hidden from the map"));
  const j = renderRoute(fixture({ routeId: "R1", journey: { rids: ["R2"], label: "x", kind: "plan" } }), NOW);
  ok(j.includes("not part of the current journey") && !j.includes('data-action="routes:toggle"'));
  const x = renderRoute(fixture({ routeId: "R3" }), NOW);
  ok(!x.includes("<script>") && !x.includes("javascript:"), "escaped");
});

test("route detail: each stop row reads as ONE element: name, next bus in N min / no prediction, bus heading here (iOS parity)", () => {
  const s = fixture({ routeId: "R1" });
  s.trips = s.trips.filter((t) => t.trip.trip_id === "t1").map((t) => ({ ...t, stop_time_update: t.stop_time_update.slice(0, 2) }));   // S3: no prediction
  s.buses = [{ ...s.buses[0], stop_id: "S2", timestamp: NOW - 200 }];   // a stale bus heading to Library
  const host = document.createElement("div");
  host.innerHTML = renderRoute(s, NOW);
  const rows = [...host.querySelectorAll("li.v-tlstop")];
  eq(rows.length, 3);
  const labels = rows.map((li) => {
    const b = li.querySelectorAll("button, a, [tabindex]");
    eq(b.length, 1, "one focusable element per stop");
    for (const n of li.querySelectorAll("*")) {
      if (b[0].contains(n) || n.contains(b[0])) continue;
      ok(n.closest('[aria-hidden="true"]'), "anything outside the button is hidden from screen readers: " + n.className);
    }
    return b[0].getAttribute("aria-label");
  });
  eq(labels[0], "Main & 1st, next bus in 2 min");
  ok(/^Library, next bus in 5 min, a bus is heading here, seen \d+ min ago$/.test(labels[1]), labels[1]);
  eq(labels[2], "Hospital, no prediction");
});

// Owner 2026-10-27: "if a specific route that is running is closed, display the hours and service menu first
// (before the actual stops)". R1 in the fixture runs weekdays 7:00 AM to 7:25 PM.
const WED_10AM = utc("2026-10-14T15:00:00Z"), WED_10PM = utc("2026-10-15T03:00:00Z");
const order = (h) => ({ svc: h.indexOf('class="r-svc"'), tl: h.indexOf('class="v-tl r-tl"'), head: h.indexOf('id="r-stops-h"') });

test("route view: a closed route shows the Schedule before the stops, under a Stops heading", () => {
  const s = svcState({ buses: [] });
  eq(routeClosed(s, "R1", WED_10PM), true, "no bus and not scheduled at 10 PM");
  const h = renderRoute(s, WED_10PM), o = order(h);
  ok(o.svc > 0 && o.head > o.svc && o.tl > o.head, "hours, then the Stops heading, then the stops: " + JSON.stringify(o));
  ok(h.includes('<h2 class="r-h r-stops-h" id="r-stops-h">Stops</h2>'), "visible Stops heading");
  eq((h.match(/class="r-svc"/g) || []).length, 1, "the Schedule once");
  ok(h.indexOf("Not running right now") < o.svc, "the status line stays on top");
  ok(!/[–—]/.test(h.replace(/<[^>]*>/g, "")), "no dash characters in the text");
});

test("route view: a running or scheduled route keeps the stops first", () => {
  const running = svcState();   // its bus is running
  eq(routeClosed(running, "R1", WED_10AM), false);
  let o = order(renderRoute(running, WED_10AM));
  ok(o.tl > 0 && o.svc > o.tl && o.head < 0, "running: stops, then hours, no extra heading");
  const silent = svcState({ buses: [] });   // scheduled now, but no bus sends its location: open, stops first
  eq(routeClosed(silent, "R1", WED_10AM), false, "scheduled now = not closed");
  o = order(renderRoute(silent, WED_10AM));
  ok(o.tl > 0 && o.svc > o.tl, "scheduled: stops first");
  eq(routeClosed(running, "R1", WED_10PM), false, "a bus running outside the timetable = open");
  o = order(renderRoute(running, WED_10PM));
  ok(o.tl > 0 && o.svc > o.tl, "extra service: stops first");
});

// Owner 2026-10-29: on a closed route the operator's "UGo Bus Route Assistance" numbers must not come first; the hours
// and the scheduled buses by hour do. The help stays on the page (rider safety), right after the hours.
const ASSIST = { id: "a1", header_text: { translation: [{ text: "UGo Bus Route Assistance" }] },
  description_text: { translation: [{ text: "If you do not see arrival times or buses on route in the app, please contact (773) 573-7201 for assistance." }] },
  informed_entity: [{ agency_id: "1068" }], active_period: [{ start: 0, end: 4102444800 }] };

test("route view: a closed route shows hours and buses by hour before the route assistance numbers", () => {
  const s = svcState({ buses: [], alerts: [ASSIST] });
  const h = renderRoute(s, WED_10PM), o = order(h);
  const help = Math.min(...["v-opalerts", "v-calls", "v-official"].map((c) => h.indexOf(`class="${c}"`)).filter((i) => i >= 0));
  ok(help > 0, "the no-bus help is still on the page");
  ok(h.indexOf("Scheduled buses by hour") > o.svc && h.indexOf("Scheduled buses by hour") < help, "buses by hour before the help");
  ok(o.svc > 0 && help > o.svc && o.head > help && o.tl > o.head, "status, hours, help, Stops: " + JSON.stringify({ ...o, help }));
  ok(h.indexOf("Not running right now") < o.svc && h.indexOf('class="r-today"') < o.svc, "the status and Today lines stay on top");
  ok(h.includes("773.702.8181"), "the official number stays");
});

test("route view: an open route with no bus reporting keeps the help right after the status", () => {
  const s = svcState({ buses: [], alerts: [ASSIST] });   // scheduled at 10 AM, no bus sends its location
  const h = renderRoute(s, WED_10AM), o = order(h);
  const help = Math.min(...["v-opalerts", "v-calls", "v-official"].map((c) => h.indexOf(`class="${c}"`)).filter((i) => i >= 0));
  ok(help > 0 && help < o.tl && o.svc > o.tl, "help, stops, hours: " + JSON.stringify({ ...o, help }));
});

// Owner 2026-11-06 (core/offroute.js): a bus more than a block off its route is hidden from the map but still tracked
test("route view: buses more than a block off the route get one quiet line; the scheduled note stays honest", () => {
  const away = (id, rid) => ({ vehicle: { id, label: id }, position: { latitude: 41.82, longitude: -87.64 }, trip: { trip_id: "x", route_id: rid }, timestamp: WED_10AM - 5 });
  const lineOf = (h) => (h.match(/<p class="v-sec r-away">([^<]*)<\/p>/) || [])[1];
  const quiet = renderRoute(svcState({ buses: [], away: [away("v7", "R1")], lastOk: WED_10AM, feedTs: WED_10AM }), WED_10AM);
  eq(lineOf(quiet), "1 bus is away from the route and hidden from the map.");
  ok(quiet.includes("No bus is on this route right now, so we can&#39;t confirm it&#39;s running. Call 773.702.8181 before you rely on it.")
    || quiet.includes("No bus is on this route right now, so we can't confirm it's running. Call 773.702.8181 before you rely on it."), "the scheduled note: no bus ON the route (one does send its location)");
  ok(!quiet.includes("sending its location"), "never 'no bus is sending its location' while one is away");
  ok(quiet.indexOf('class="v-sec r-away"') < quiet.indexOf('class="v-sec r-nolive"'), "the away line comes first");
  ok(!quiet.includes("bus running") && !quiet.includes("buses running"), "an away bus is never counted as running");
  const two = renderRoute(svcState({ away: [away("v7", "R1"), away("v8", "R1"), away("v9", "R2")], lastOk: WED_10AM, feedTs: WED_10AM }), WED_10AM);
  eq(lineOf(two), "2 buses are away from the route and hidden from the map.", "this route's away buses only, next to its running one");
  ok(two.includes("1 bus running"), "the running bus is still counted: " + (two.match(/<p class="v-status">.*?<\/p>/) || [""])[0]);
  eq(lineOf(renderRoute(svcState({ away: [away("v9", "R2")], lastOk: WED_10AM, feedTs: WED_10AM }), WED_10AM)), undefined, "another route's away bus: no line");
  const none = renderRoute(svcState({ buses: [], away: [], lastOk: WED_10AM, feedTs: WED_10AM }), WED_10AM);
  ok(!none.includes("r-away") && none.includes("No bus on this route is sending its location"), "none away: the usual note");
  const outage = renderRoute(svcState({ buses: [], away: [away("v7", "R1")], failed: true, lastOk: WED_10AM - 600 }), WED_10AM);
  ok(!outage.includes("r-away") && outage.includes("Live status unavailable"), "a feed outage: no away line, the outage wording");
});

test("route view: closed route without listed stops puts the hours above the empty state; no schedule = no change", () => {
  const s = svcState({ buses: [], routeStops: { R2: ["S3", "S2", "S4", "S3"], R3: ["S1", "S3"] } });
  const h = renderRoute(s, WED_10PM);
  ok(h.indexOf('class="r-svc"') > 0 && h.indexOf('class="r-svc"') < h.indexOf("No stops listed"), "hours before the empty state");
  const none = fixture({ routeId: "R1", buses: [] });   // no service data: nothing to put first
  const hn = renderRoute(none, WED_10PM);
  ok(!hn.includes("r-svc") && !hn.includes("r-stops-h"), "no Schedule, no Stops heading");
});

test("route view: the order flips at the service boundary and back (render is a pure function of state and time)", () => {
  const s = svcState({ buses: [] });
  const before = renderRoute(s, utc("2026-10-15T00:20:00Z")), after = renderRoute(s, utc("2026-10-15T00:30:00Z"));   // 7:20 PM / 7:30 PM CDT
  ok(order(before).svc > order(before).tl, "7:20 PM: still scheduled, stops first");
  ok(order(after).svc < order(after).tl, "7:30 PM: closed, hours first");
  eq(renderRoute(s, utc("2026-10-15T00:30:00Z")), after, "same input, same HTML (no flicker between polls)");
});

test("route header (DESIGN-SPEC 10.6): buses running, else never Not running when we cannot know", () => {
  const s = fixture({ routeId: "R1" });
  ok(/^\d+ bus(es)?$/.test(routeStatusText(s, "R1", NOW)) || routeStatusText(s, "R1", NOW) === "Not running" || routeStatusText(s, "R1", NOW) === "No live location", routeStatusText(s, "R1", NOW));
  eq(routeStatusText(fixture({ buses: [], failed: true, lastOk: NOW - 600 }), "R1", NOW), "Status unknown", "feed outage");
  eq(routeStatusText(fixture({ liveLoaded: false, buses: [] }), "R1", NOW), "", "before the first poll: nothing");
  eq(routeStatusText(fixture(), "nope", NOW), "", "unknown route");
});

test("route status line: '2 buses running · 53RD' stays on one line at 393 pt (the short name is inline, not a block under a dangling dot)", () => {
  const s = fixture({ routeId: "R1" });
  const box = document.createElement("div");
  box.style.cssText = "position:absolute;left:-10000px;top:0;width:361px";   // 393 minus the sheet's 16 pt insets
  box.innerHTML = renderRoute(s, NOW);
  document.body.appendChild(box);
  try {
    const p = box.querySelector(".v-status"), short = p && p.querySelector(".v-sec");
    ok(p && short, "status line with the short name");
    eq(getComputedStyle(short).display, "inline", "the short name flows in the line");
    const lh = parseFloat(getComputedStyle(p).lineHeight);
    ok(p.getBoundingClientRect().height < lh * 1.5, `one line (${Math.round(p.getBoundingClientRect().height)} px for a ${lh} px line): "${p.textContent.trim()}"`);
  } finally { box.remove(); }
});
