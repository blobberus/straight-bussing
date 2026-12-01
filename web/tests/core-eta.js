// Tests for core/eta.js (station times, owner 2026-11-20). Real feed pattern in eta-fixtures.js.
import { test, eq, ok, near } from "./lib.js";
import { markFiller, busTimes, stationTimes, stationList, scheduledAt, SAME_VISIT_S, EST_LINE_SCALE, estMinutes, lineRideScale, estFar, _setLineScale, timeWords, awayWords, FILLER_S, ETA_WORDS, ETA_NOTES, EST_MAX_MIN, EST_RIDE_SCALE, EST_EARLY_S, _resetEta } from "../js/core/eta.js";
import { clock } from "../js/core/time.js";
import { T0, routeStops, stops, tripUpdates, vehicles, ride } from "./eta-fixtures.js";

const NOW = T0 + 5;
const real = (extra = {}) => ({ routeStops, stops, trips: tripUpdates().map(markFiller), buses: vehicles(), service: {}, transitioning: [], ...extra });
const busOf = (S, vid) => S.buses.find((b) => b.vehicle.id === vid);
const fl = (tu) => tu.stop_time_update.map((u) => !!u.filler);
const at = (S, stop, opts = {}) => stationTimes(S, stop, { now: NOW, ride, ...opts });

test("markFiller: 0 to 3 s after the previous listed time is filler, the head of a run is not", () => {
  eq(FILLER_S, 3);
  const T = 1_800_000_000, a = (id, t) => ({ stop_id: id, arrival: { time: t } });
  const tu = { stop_time_update: [a("a", T + 100), a("b", T + 102), a("c", T + 105), a("d", T + 109), { stop_id: "e" },
    { stop_id: "f", departure: { time: T + 109 } }, a("g", T + 90), a("h", String(T + 92)), null, a("i", T + 300)] };
  eq(markFiller(tu), tu, "the same object back");
  eq(tu.stop_time_update.map((u) => (u ? !!u.filler : null)), [false, true, true, false, false, true, false, true, null, false],
    "+2 and +3 s filler; +4 s, earlier, untimed and later entries not; an untimed entry does not break the run");
  markFiller(tu);
  eq(tu.stop_time_update.map((u) => (u ? !!u.filler : null)), [false, true, true, false, false, true, false, true, null, false], "idempotent");
  const stale = { stop_time_update: [{ ...a("x", T), filler: true }, a("y", T + 60)] };
  eq(fl(markFiller(stale)), [false, false], "a stale mark on a real time is cleared");
  for (const bad of [null, undefined, {}, { stop_time_update: null }, { stop_time_update: [1, "x"] }]) markFiller(bad);
  ok(true, "no throw on bad input");
});

test("markFiller on the real feed: 53rd Street Express trip 681004 is one head and 13 filler entries", () => {
  const [prev, cur, b2, t53, t53n] = tripUpdates().map(markFiller);
  eq(fl(t53), [false, ...Array(13).fill(true)]);
  eq(fl(t53n), [false], "a one-entry trip update is its own head");
  eq(fl(cur), [false, true, false, true, false, false, false, false, false, false, true], "Apostolic/Drexel: real times with filler between");
  eq(fl(b2), [false, true, true, true, true, true, true, true, true, false, true, true], "two heads, the rest filler");
  eq(fl(prev), [false]);
});

test("busTimes: 53rd Street Express, one lap from the stop the bus heads to; the trip's first stop behind it is no anchor", () => {
  _resetEta();
  const S = real(), b = busOf(S, "4326"), out = busTimes(S, b, NOW, ride);
  eq(out.map((x) => x.stopId), ["8629", "138837", "8630", "8612", "8589", "8631", "8632", "161844", "8594", "8624", "8599", "8626", "8596", "8811", "8628", "8595"],
    "from Ellis Garage (its next stop) round the loop, each stop once");
  eq(out.map((x) => x.idx), [4, 5, 6, 7, 8, 9, 10, 11, 12, 13, 14, 15, 0, 1, 2, 3], "index in the route's stop order");
  // Harper Court's +12.5 min is listed at stop_sequence 1, the trip's first stop, which the bus (at sequence 5) has left
  eq(out.filter((x) => x.kind === "live").map((x) => [x.stopId, x.t - T0]), [["8595", 1586]], "only its next trip's head is live");
  eq(out.map((x) => x.away), [...Array(16).keys()], "away = stops before it");
  ok(out.every((x, k) => x.t >= NOW && (k === 0 || x.t >= out[k - 1].t)), "never before now or the stop before");
  // the first live time is 15 stops ahead: the stops before it are scaled between the bus (now) and it, not all "now"
  const mins = out.slice(0, 15).map((x) => Math.floor((x.t - NOW) / 60));
  ok(new Set(mins).size >= 12, "the 15 stops before Ellis & 53rd get different minutes: " + mins);
  ok(out[0].t - NOW < 60, "Ellis Garage (about 100 m ahead) in under a minute");
  near((out[11].t - NOW) / (1586 - 5), (0.4 + 15) / 23.4, 0.03, "Lake Park & 55th: scaled by the scheduled ride to Ellis & 53rd's live time");
  eq(busTimes(S, b, NOW, ride), out, "same inputs: the same answer");
});

test("busTimes: a time listed out of travel order is not used (Apostolic/Drexel bus 4318)", () => {
  _resetEta();
  const S = real(), out = busTimes(S, busOf(S, "4318"), NOW, ride);
  eq(out.map((x) => x.stopId), ["8611", "8614", "133007", "8612", "8613", "8615", "8616", "8617", "8609", "8630"]);
  eq(out.filter((x) => x.kind === "live").map((x) => [x.stopId, x.t - T0]), [["133007", 457]], "Kenwood & 63rd is live");
  const g = out.find((x) => x.stopId === "8612");
  eq(g.kind, "est", "Goldblatt's +3 min (stop_sequence 1, the trip's first stop; the bus is at 8) is not this lap's time");
  ok(g.t > T0 + 457, "after Kenwood & 63rd: " + (g.t - T0));
  near(g.t - T0, 457 + 463, 2, "Kenwood & 63rd's live time + the scheduled ride");
  ok(out.every((x, k) => k === 0 || x.t >= out[k - 1].t), "in order");
});

test("busTimes: Apostolic/Drexel bus 4317, its current and next trip merged; filler stops estimated between real times", () => {
  _resetEta();
  const S = real(), out = busTimes(S, busOf(S, "4317"), NOW, ride), by = Object.fromEntries(out.map((x) => [x.stopId, x]));
  eq(out.filter((x) => x.kind === "live").map((x) => [x.stopId, x.t - T0]),
    [["8612", 24], ["8615", 636], ["8617", 668], ["8609", 704], ["8630", 778], ["8611", 909], ["8614", 1044], ["133007", 1324]]);
  eq([by["8613"].kind, by["8616"].kind], ["est", "est"]);
  ok(by["8613"].t > T0 + 24 && by["8613"].t < T0 + 636, "Wyler between Goldblatt and Bernard Mitchell");
  ok(by["8616"].t > T0 + 636 && by["8616"].t < T0 + 668);
  ok(by["8613"].t - T0 !== 26, "never the filler +2 s");
});

test("busTimes: a line with no trip update at all (Red Line/Arts Block) gets estimates from where the bus is", () => {
  _resetEta();
  const S = real(), out = busTimes(S, busOf(S, "4325"), NOW, ride);
  eq(out.length, 11, "every stop of the loop once");
  eq(out[0].stopId, "67598");
  ok(out.every((x) => x.kind === "est"), "all estimates");
  ok(out.every((x, k) => k === 0 || x.t > out[k - 1].t), "increasing");
  near(out[out.length - 1].t - out[0].t, 900 - 33, 10, "a lap minus the last segment, by the scheduled segments");
  eq(busTimes(S, busOf(S, "4325"), NOW, () => null), [], "no ride data: nothing invented");
});

test("busTimes: a line route lists only the stops ahead; off-list, transitioning and bad buses give []", () => {
  _resetEta();
  const S = { routeStops: { L: ["a", "b", "c", "d"] }, stops: {}, trips: [], buses: [], service: {} };
  const b = { vehicle: { id: "v" }, trip: { trip_id: "t", route_id: "L" }, stop_id: "c", position: {} };
  const r1 = (rid, x, y) => ({ a: 0, b: 1, c: 2, d: 3 }[y] - { a: 0, b: 1, c: 2, d: 3 }[x]);
  eq(busTimes(S, b, NOW, r1).map((x) => [x.stopId, x.idx]), [["c", 2], ["d", 3]]);
  eq(busTimes(S, { ...b, stop_id: "zz" }, NOW, r1), [], "heading to a stop not on its route, no trip update");
  eq(busTimes(S, null, NOW, r1), []);
  eq(busTimes({}, b, NOW, r1), []);
  _resetEta();
  const R = real({ transitioning: ["4326"] });
  eq(busTimes(R, busOf(R, "4326"), NOW, ride), [], "transitioning to a new line: shown without its times");
});

test("busTimes: estimates past the last live time stop once the route is not scheduled then", () => {
  _resetEta();
  // Fri Nov 20 12:37 PM; Apostolic/Drexel listed until 12:44 PM only
  const svc = { routes: { "6126": { days: { fri: { first: "10:00", last: "12:44" } }, exceptions: [] } } };
  const S = real({ service: svc }), out = busTimes(S, busOf(S, "4318"), NOW, ride);
  const end = T0 + (12 * 60 + 44) * 60 - (12 * 3600 + 37 * 60 + 17);
  eq(out.map((x) => x.stopId), ["8611", "8614", "133007"], "the tail after Kenwood & 63rd's live time (12:44 PM) is left out");
  ok(out.every((x) => x.kind === "live" || x.t < end || out.indexOf(x) <= 2), "no estimate after the end past the last live time");
  eq(out.find((x) => x.stopId === "133007").kind, "live", "the live time stays");
});

test("busTimes: a time at a stop the bus already passed is no anchor (AP/DX bus 4538, Nov 17 1:03 PM)", () => {
  _resetEta();
  // mid-trip at sequence 10 (Apostolic Lot): Passio still lists the trip's first stop, Goldblatt, at +7.0 min (the bus came
  // at +16.6) and Kenwood & 63rd at +11.9 (it came at +10.3)
  const T = NOW, u = (seq, id, dt) => ({ stop_sequence: seq, stop_id: id, arrival: { time: T + dt } });
  const bus = { vehicle: { id: "4538", label: "1700" }, trip: { trip_id: "t", route_id: "6126" }, stop_id: "8614", current_stop_sequence: 10, position: {} };
  const S = real({ buses: [bus], trips: [{ trip: { trip_id: "t", route_id: "6126" }, vehicle: { id: "4538", label: "1700" },
    stop_time_update: [u(1, "8612", 420), u(11, "133007", 714)] }] });
  const out = busTimes(S, bus, T, ride), by = Object.fromEntries(out.map((x) => [x.stopId, x]));
  eq([by["133007"].kind, by["133007"].t - T], ["live", 714], "the real head is the anchor");
  eq(by["8612"].kind, "est");
  ok(by["8612"].t > T + 714, "Goldblatt after Kenwood & 63rd, not at +7 min");
  eq(at(S, "8612", { routeId: "6126" }).map((x) => x.kind), ["est"], "the stop's live row at +7 is dropped too");
  // without current_stop_sequence: the trip's first stop is behind while the bus is not heading there
  _resetEta();
  const S2 = { ...S, buses: [{ ...bus, current_stop_sequence: undefined }] };
  eq(busTimes(S2, S2.buses[0], T, ride).find((x) => x.stopId === "8612").kind, "est");
  _resetEta();
  const S3 = { ...S, buses: [{ ...bus, stop_id: "8612", current_stop_sequence: 1 }] };
  eq(busTimes(S3, S3.buses[0], T, ride)[0], { stopId: "8612", idx: 0, t: T + 420, kind: "live", away: 0 }, "heading to it: its time");
});

test("stationTimes: live rows, an est. row for each bus without one; a time out of travel order gives way", () => {
  _resetEta();
  const S = real();
  const g = at(S, "8612", { routeId: "6126" });
  eq(g.map((x) => [x.vehicleId, x.kind]), [["4317", "live"], ["4318", "est"]], "Goldblatt: Bus 4317 live, 4318 estimated (its +3 min was out of order)");
  eq(g[0].t, T0 + 24);
  eq(Object.keys(g[0]).sort(), ["bus", "kind", "rid", "t", "tripId", "vehicleId"]);
  const w = at(S, "8613", { routeId: "6126" });
  eq(w.map((x) => x.kind), ["est", "est"], "Wyler had only filler times: two estimates");
  ok(w[0].t < w[1].t && w[0].vehicleId === "4317");
  eq(at(S, "8596", { routeId: "4346" }).map((x) => x.kind), ["est"], "Harper Court: its time at the trip's first stop (passed) gives way to an estimate");
  eq(at(S, "8811", { routeId: "4346" }).map((x) => x.kind), ["est"], "53rd & Kenwood: filler before, an estimate now");
  eq(at(S, "8612", { hidden: ["6126"] }).map((x) => x.rid), ["4346"], "hidden routes left out");
  eq(at(S, "8612").map((x) => x.rid).sort(), ["4346", "6126", "6126"], "every route at the stop");
  eq(at(S, "nope"), []);
  eq(stationTimes(null, "8612", { now: NOW }), []);
});

test("busTimes + stationTimes: the next trip's time at a stop just ahead is its next lap, not this one", () => {
  _resetEta();
  const T = NOW, r1 = () => 1;
  // loop a > b > c > a; the bus is on trip t1 heading to b; its next trip t2 (from a) lists c in 30 min
  const S = { routeStops: { R: ["a", "b", "c", "a"] }, stops: {}, service: {},
    buses: [{ vehicle: { id: "v", label: "7" }, trip: { trip_id: "t1", route_id: "R" }, stop_id: "b", position: {} }],
    trips: [{ trip: { trip_id: "t1", route_id: "R" }, vehicle: { id: "v", label: "7" }, stop_time_update: [{ stop_id: "b", arrival: { time: T + 60 } }] },
      { trip: { trip_id: "t2", route_id: "R" }, vehicle: { id: "v", label: "7" }, stop_time_update: [{ stop_id: "c", arrival: { time: T + 1800 } }] }] };
  eq(busTimes(S, S.buses[0], T, r1).map((x) => [x.stopId, x.kind, x.t - T]), [["b", "live", 60], ["c", "est", 120], ["a", "est", 180]],
    "c this lap is an estimate after b");
  eq(stationTimes(S, "c", { now: T, ride: r1 }).map((x) => [x.kind, x.t - T]), [["est", 120], ["live", 1800]], "the next lap's live row stays after it");
  // the next trip's own first stops are this lap's
  S.trips[1].stop_time_update.unshift({ stop_id: "a", arrival: { time: T + 300 } });
  _resetEta();
  eq(busTimes(S, S.buses[0], T, r1).map((x) => [x.stopId, x.kind, x.t - T]), [["b", "live", 60], ["c", "est", 180], ["a", "live", 300]]);
  // no update of its current trip: every entry may be this lap's
  S.trips.shift();
  S.trips[0].stop_time_update = [{ stop_id: "c", arrival: { time: T + 240 } }];
  _resetEta();
  eq(busTimes(S, S.buses[0], T, r1).find((x) => x.stopId === "c"), { stopId: "c", idx: 2, t: T + 240, kind: "live", away: 1 });
});

test("busTimes: the real 4318 pattern of 1 PM, a next-lap time at its very next stop does not hide its six real times", () => {
  _resetEta();
  const T = NOW, u = (seq, id, dt) => ({ stop_sequence: seq, stop_id: id, arrival: { time: T + dt } });
  const S = real({ buses: [{ ...busOf(real(), "4318"), stop_id: "8613", current_stop_sequence: 2, trip: { trip_id: "501470", route_id: "6126" } }],
    trips: [{ trip: { trip_id: "501470", route_id: "6126" }, vehicle: { id: "4318", label: "1652" },
      stop_time_update: [u(3, "8615", 9), u(4, "8616", 36), u(5, "8617", 46), u(7, "8630", 148), u(8, "8611", 297), u(11, "133007", 601)] },
    { trip: { trip_id: "501471", route_id: "6126" }, vehicle: { id: "4318", label: "1652" }, stop_time_update: [u(2, "8613", 1835)] }].map(markFiller) });
  const out = busTimes(S, S.buses[0], T, ride);
  eq(out.filter((x) => x.kind === "live").map((x) => x.stopId), ["8615", "8616", "8617", "8630", "8611", "133007"]);
  eq(out[0].stopId, "8613"); eq(out[0].kind, "est");
  ok(out[0].t <= T + 9, "Wyler before Bernard Mitchell");
});

test("stationTimes: a transitioning bus has no time at all", () => {
  _resetEta();
  const S = real({ transitioning: ["4317"] });
  eq(at(S, "8612", { routeId: "6126" }).map((x) => x.vehicleId), ["4318"]);
});

test("scheduledAt: the next timetable time at the stop, null without a timetable", () => {
  _resetEta();
  const mid = T0 - (12 * 3600 + 37 * 60 + 17);   // Chicago midnight of Fri Nov 20
  const tt = { v: 1, feed: { start: "2026-11-08", end: "2026-12-09" }, services: { S: { days: "1111111", start: "2026-01-01", end: "2027-12-31" } }, dates: {},
    routes: { "5699": [{ stops: routeStops["5699"], t: [0, 79, 103, 143, 351, 407, 485, 528, 608, 665, 867, 900], starts: { S: [45000, 46800] } }] } };
  const S = { timetable: tt };
  eq(scheduledAt(S, "5699", "138836", T0), { t: mid + 45000 + 867, kind: "sched" }, "the 12:30 trip at Midway Plaisance, 12:44 PM");
  eq(scheduledAt(S, "5699", "67600", T0), { t: mid + 46800 + 143, kind: "sched" }, "the 12:30 trip passed it: the 1:00 trip");
  eq(scheduledAt(S, "5699", "67598", T0).t, mid + 45000 + 900, "the loop's end stop: the 12:30 trip arriving back");
  eq(scheduledAt({}, "5699", "67600", T0), null, "not loaded");
  eq(scheduledAt(S, "1075", "67600", T0), null, "route not in it");
  eq(scheduledAt(S, "5699", "zzz", T0), null, "stop not on it");
  eq(scheduledAt(S, "5699", "67600", mid + 86400 * 400), null, "nothing in the next 4 hours past the timetable's services");
});

test("timeWords: live, est. and Scheduled words, the screen reader sentence and one place for the words", () => {
  eq(ETA_WORDS, { est: "est.", sched: "Scheduled", estSay: "estimated", schedSay: "scheduled, not live", notLive: "Not live", notLiveSay: "not live" });
  ok(ETA_NOTES.est.startsWith("est. = ") && ETA_NOTES.sched.startsWith("Scheduled = "));
  ok(Object.values(ETA_NOTES).every((s) => !/[–—]|·.*·/.test(s)), "no dash characters, no stacked dots");
  const T = 1_800_000_000;
  eq(timeWords({ t: T + 190, kind: "live" }, T), { text: "3 min", tag: "", say: "in 3 min", now: false, far: false });
  eq(timeWords({ t: T + 20, kind: "live" }, T), { text: "Now", tag: "", say: "now", now: true, far: false });
  eq(timeWords({ t: T + 190, kind: "live" }, T, true), { text: "~3 min", tag: "", say: "in about 3 min", now: false, far: false });
  eq(timeWords({ t: T + 310 }, T).text, "5 min", "no kind = live");
  eq(timeWords({ t: T + 1800, kind: "live" }, T).text, "30 min", "a live time far ahead stays a time");
  eq(timeWords({ t: T + 310, kind: "est", away: 3 }, T), { text: "~5 min", tag: "est.", say: "in about 5 min, estimated", now: false, far: false });
  eq(timeWords({ t: T + 10, kind: "est" }, T).text, "~1 min", "an estimate never says Now");
  eq(timeWords({ t: T + EST_MAX_MIN * 60 + 59, kind: "est", away: 4 }, T).text, `~${EST_MAX_MIN} min`, "up to EST_MAX_MIN: minutes");
  eq(timeWords({ t: T + EST_MAX_MIN * 60 + 60, kind: "est", away: 4 }, T), { text: "4 stops away", tag: "Not live", say: "4 stops away, not live", now: false, far: true },
    "past it: stops away, not live");
  eq(timeWords({ t: T + 1800, kind: "est" }, T), null, "past it without a stop count: nothing");
  eq([awayWords(0), awayWords(1).text, awayWords(7).text], [{ text: "Heading here", say: "a bus is heading here" }, "1 stop away", "7 stops away"]);
  eq([EST_MAX_MIN, EST_RIDE_SCALE, EST_EARLY_S], [10, 1, 0], "interim tuning (lead 2026-11-20) until E33's values");
  eq(timeWords({ t: T + 3600, kind: "sched" }, T), { text: clock(T + 3600), tag: "Scheduled", say: `scheduled ${clock(T + 3600)}, not live`, now: false, far: false });
  eq(timeWords(null, T), null);
  eq(timeWords({ t: NaN }, T), null);
});

test("real feed: every station of the three lines gets a time; 53rd Street Express no longer shows one minute at many stops", () => {
  _resetEta();
  const S = real();
  for (const rid of ["4346", "6126", "5699"]) {
    const ids = [...new Set(routeStops[rid])];
    const rows = ids.map((id) => at(S, id, { routeId: rid })[0]);
    ok(rows.every(Boolean), rid + ": a time at every station");
  }
  const ids = [...new Set(routeStops["4346"])], mins = ids.map((id) => Math.floor((at(S, id, { routeId: "4346" })[0].t - NOW) / 60));
  const most = Math.max(...[...new Set(mins)].map((m) => mins.filter((x) => x === m).length));
  ok(most <= 2, "at most two stations share a minute (was 14 at one): " + mins);
});

test("stationList: an estimate past EST_MAX_MIN only for a route with no sooner time in the list (2026-11-30)", () => {
  const T = 1_800_000_000, far = (rid, min, away) => ({ rid, t: T + min * 60, kind: "est", away });
  const rows = [{ rid: "A", t: T + 60, kind: "live" }, { rid: "B", t: T + 120, kind: "est", away: 1 }, far("A", 14, 6), far("C", 15, 7), far("C", 18, 9), far("B", 20, 9), { rid: "A", t: T + 1500, kind: "live" }];
  eq(stationList(rows, T).map((r) => [r.rid, (r.t - T) / 60]), [["A", 1], ["B", 2], ["C", 15], ["A", 25]], "A and B have sooner times; C keeps its first far row; live rows all stay");
  eq(stationList([], T), []);
  eq(stationList(null, T), []);
  ok(stationList(rows, T) !== rows, "a new array");
});

// Per-line rule (lead decision 2026-11-30, RouteKnower E34b, experiments/routeknower/E34-scripts/per_line_rule.py)
test("per-line rule: the table, and an unknown line shows no minutes", () => {
  eq(EST_LINE_SCALE, { "4346": 1, "1078": 1, "5703": 1, "5704": 0.7 }, "53rd Street Express, Central, Midway Metra at 1; Downtown Campus Connector at 0.7");
  ok(Object.isFrozen(EST_LINE_SCALE), "one frozen table");
  eq(["4346", "1078", "5703", "5704", 5704].map(estMinutes), [true, true, true, true, true]);
  eq(["1075", "1076", "1077", "5699", "6126", "5700", "5701", "5702", "5715", "5716", "9536", "12345", null, undefined, ""].map(estMinutes), Array(15).fill(false), "every other line, and any line not listed: no minutes");
  eq([lineRideScale("5704"), lineRideScale("4346"), lineRideScale("1075"), lineRideScale("nope")], [0.7, 1, EST_RIDE_SCALE, EST_RIDE_SCALE]);
});

test("per-line rule: a line without minutes shows the stops-away words at every lead; listed lines keep the 10 min cap", () => {
  const T = 1_800_000_000, est = (rid, min, away) => ({ rid, t: T + min * 60, kind: "est", away });
  const w = (row) => { const x = timeWords(row, T); return [x.text, x.tag, x.far]; };
  eq(w(est("1075", 2, 1)), ["1 stop away", "Not live", true], "North at 2 min: no minutes");
  eq(w(est("6126", 1, 0)), ["Heading here", "Not live", true], "Apostolic/Drexel, its next stop");
  eq(w(est("9536", 3, 2)), ["2 stops away", "Not live", true], "a line not in the table");
  eq(w(est("4346", 5, 2)), ["~5 min", "est.", false], "53rd Street Express keeps minutes");
  eq(w(est("5704", 4, 1)), ["~4 min", "est.", false], "the Downtown Campus Connector keeps minutes");
  eq(w(est("4346", EST_MAX_MIN + 3, 6)), ["6 stops away", "Not live", true], "past EST_MAX_MIN: words on a listed line too");
  eq(w({ t: T + 120, kind: "live", rid: "1075" }), ["2 min", "", false], "Passio's real (non-filler) times are unchanged");
  eq(timeWords(est("1075", 2), T), null, "no minutes and no stop count: nothing");
  eq([estFar(est("1075", 2, 1), T), estFar(est("4346", 2, 1), T), estFar({ t: T + 120, kind: "est", away: 1 }, T)], [true, false, false], "a row without rid (tests) goes by EST_MAX_MIN alone");
  eq(stationList([est("1075", 2, 1), est("1075", 5, 3), est("4346", 4, 2), est("4346", 6, 3)], T).map((r) => [r.rid, (r.t - T) / 60]), [["1075", 2], ["4346", 4], ["4346", 6]], "a no-minutes line: one stops-away row in a list");
});

test("per-line rule: the Downtown Campus Connector's ride scale 0.7 shortens its estimates", () => {
  const T = 1_800_000_000;
  const S = { routeStops: { "5704": ["a", "b", "c", "d"], "4346": ["a", "b", "c", "d"] },
    stops: { a: { lat: 41.78, lon: -87.6 }, b: { lat: 41.79, lon: -87.6 }, c: { lat: 41.8, lon: -87.6 }, d: { lat: 41.81, lon: -87.6 } }, trips: [] };
  const bus = (rid) => ({ vehicle: { id: "v" + rid, label: "1" }, trip: { trip_id: "t" + rid, route_id: rid }, stop_id: "b", position: { latitude: 41.79, longitude: -87.6 }, timestamp: T });
  const ten = () => 10;   // the timetable: 10 min between stops
  _resetEta();
  const dcc = busTimes(S, bus("5704"), T, ten).map((x) => [x.stopId, (x.t - T) / 60]);
  const x53 = busTimes(S, bus("4346"), T, ten).map((x) => [x.stopId, (x.t - T) / 60]);
  eq(x53, [["b", 0], ["c", 10], ["d", 20]], "scale 1: the timetable's minutes");
  eq(dcc, [["b", 0], ["c", 7], ["d", 14]], "scale 0.7");
  _setLineScale({ "5704": 1 });
  eq(busTimes(S, bus("5704"), T, ten).map((x) => (x.t - T) / 60), [0, 10, 20], "the table is the one place: at 1 the same as the 53rd");
  _setLineScale();
  eq(busTimes(S, bus("5704"), T, ten).map((x) => (x.t - T) / 60), [0, 7, 14], "restored");
});

test("stationTimes: a bus's own live time just after its estimate is the same visit: one row, Passio's time (2026-11-30)", () => {
  const T = 1_800_000_000;
  const S = { routeStops: { "5703": ["a", "b", "c"] }, stops: { a: { lat: 41.78, lon: -87.6 }, b: { lat: 41.79, lon: -87.6 }, c: { lat: 41.8, lon: -87.6 } },
    buses: [{ vehicle: { id: "v1", label: "1" }, trip: { trip_id: "cur", route_id: "5703" }, stop_id: "b", position: { latitude: 41.785, longitude: -87.6 }, timestamp: T }],
    // Passio files the bus's time at its next stop under its NEXT trip (seq 1), so busTimes estimates that stop
    trips: [{ trip: { trip_id: "cur", route_id: "5703" }, vehicle: { id: "v1" }, stop_time_update: [{ stop_id: "a", stop_sequence: 1, arrival: { time: T - 10 } }] },
      { trip: { trip_id: "next", route_id: "5703" }, vehicle: { id: "v1" }, stop_time_update: [{ stop_id: "b", stop_sequence: 2, arrival: { time: T + 50 } }, { stop_id: "c", stop_sequence: 3, arrival: { time: T + 700 } }] }],
    service: {} };
  const ride = () => 1;
  _resetEta();
  const rows = stationTimes(S, "b", { now: T, ride });
  eq(rows.map((r) => [r.kind, r.vehicleId, r.t - T]), [["live", "v1", 50]], "one row for the bus: its live time");
  eq(SAME_VISIT_S, 180);
});
