// The posted schedule on the route page (owner 2026-12-08: "the bus schedules especially 53st are laid out in a confusing
// way. They are also not following the posted proper schedule on the UChicago bus schedule."): core/schedule.js postedOf,
// scheduleRows, untimedWindows, timesRows, untimedText and the view's source line. iOS Kit PostedScheduleTests: the same cases.
import { test, eq, ok } from "./lib.js";
import { postedOf, scheduleRows, untimedWindows, timesRows, untimedText, headwayLine, clockMin, isScheduledNow, isListedNow, hoursKey, scheduledUntil } from "../js/core/schedule.js";
import { isOperating } from "../js/core/operating.js";
import { inListedHours } from "../js/core/offroute.js";
import { sourceFoot, headwayNote } from "../js/ui/views/route.js";

const day = { first: "16:00", last: "24:00", trips: 1, buses: Array(24).fill(1), spans: [["16:00", "24:00"]] };
const svc = (posted, extra = {}) => ({ ...extra, routes: { N: { days: { mon: day }, exceptions: [], posted } } });
const NORTH = { days: ["mon", "tue", "wed", "thu", "fri", "sat", "sun"], hours: [["16:00", "24:00"]], from: "8579", last: "23:30",
  windows: [{ from: "16:00", to: "21:00", every: [15, 30] }, { from: "21:00", to: "24:00", every: 30, set: true }], text: "Every day, 4pm-12am" };
const NIGHT_DEPS = [...Array(20).keys()].map((i) => 960 + 15 * i).concat([1260, 1290, 1320, 1350, 1380, 1410]);   // 4:00 PM .. 8:45 PM every 15, then :00 / :30

test("posted: postedOf reads the block as minutes, drops junk, null without one", () => {
  const p = postedOf(svc(NORTH), "N");
  eq([p.hours, p.last, p.from, p.days.length], [[[960, 1440]], 1410, "8579", 7]);
  eq(p.windows, [{ from: 960, to: 1260, every: 15, max: 30, set: false }, { from: 1260, to: 1440, every: 30, max: null, set: true }]);
  eq(postedOf(svc(undefined), "N"), null, "no posted block");
  eq(postedOf(svc({ windows: [{ from: "x", to: "9:00" }] }), "N"), null, "no usable window");
  const odd = postedOf(svc({ ...NORTH, last: "late", windows: [{ from: "06:30", to: "22:00", every: 25 }, { from: "05:40", to: "09:40" }, { from: "9:00", to: "8:00", every: 5 }] }), "N");
  eq(odd.windows.map((w) => [w.from, w.every, w.set]), [[340, null, false], [390, 25, false]], "sorted, a backwards window dropped, approximate pace not set");
  eq(odd.last, null);
  eq(postedOf({ routes: { N: { days: {}, posted: NORTH } } }, "M"), null, "another route");
});

test("posted: scheduleRows follow the posted windows, time range first in headwayLine's words", () => {
  const rows = scheduleRows(postedOf(svc(NORTH), "N"), NIGHT_DEPS).map((s) => headwayLine(s, clockMin));
  eq(rows.map((r) => [r.when, r.text, r.say]), [["4:00 to 9:00 PM", "Every 15 to 30 min", "Every 15 to 30 minutes, 4:00 to 9:00 PM"],
    ["9:00 PM to 12:00 AM", "Every 30 min", "Every 30 minutes, 9:00 PM to 12:00 AM"]]);
  const dcc = postedOf(svc({ hours: [["06:30", "22:00"]], windows: [{ from: "06:30", to: "22:00", every: 25 }] }), "N");
  eq(scheduleRows(dcc, [390, 415, 440]).map((s) => headwayLine(s).text), ["About every 25 min"], "posted 'approximately every 25 minutes'");
  const mm = postedOf(svc({ hours: [["05:40", "09:40"], ["15:30", "18:40"]], windows: [{ from: "05:40", to: "09:40" }, { from: "15:30", to: "18:40" }] }), "N");
  const deps = [340, 350, 360, 370, 380, 930, 940, 950, 960, 970];
  eq(scheduleRows(mm, deps).map((s) => headwayLine(s).say), ["Every 10 minutes, 5:40 to 6:20 AM", "Every 10 minutes, 3:30 to 4:10 PM"], "no posted pace: the timetable's, window by window");
  eq(scheduleRows(null, [420, 450, 480, 510]).map((s) => s.kind), ["every"], "no posted schedule: the timetable's paces (hourlyHeadways)");
  eq(scheduleRows(postedOf(svc(NORTH), "N"), []), [], "no departures that day: nothing to list");
});

test("posted: the times table lists set times only; a window with a posted pace and no set times is one row", () => {
  const p = postedOf(svc(NORTH), "N");
  eq(untimedWindows(p).map((w) => [w.from, w.to]), [[960, 1260]]);
  const rows = timesRows(p, NIGHT_DEPS);
  eq(rows.map((r) => (r.note ? `note ${r.note.from}-${r.note.to}` : `${r.h}: ${r.times.join(",")}`)), ["note 960-1260", "21: 1260,1290", "22: 1320,1350", "23: 1380,1410"],
    "9:00 PM is the first set time (a departure on a window's edge belongs to the window after it)");
  eq(untimedText(rows[0].note), "Every 15 to 30 min, no set times");
  eq(untimedText({ every: 25, max: null }), "About every 25 min, no set times");
  const red = postedOf(svc({ hours: [["06:30", "21:00"]], windows: [{ from: "06:30", to: "21:00", every: [10, 20] }] }), "N");
  eq(timesRows(red, [390, 400, 1260]).map((r) => !!r.note), [true], "the last departure at the end of the only window stays inside it");
  eq(timesRows(red, [390, 400, 1268]).map((r) => !!r.note), [true], "a departure after the posted end (the Red Line's 9:08 PM at its stop) is the last window's tail, not a set time");
  eq(timesRows(red, [385, 400]).map((r) => !!r.note), [true], "one before the posted start belongs to the first window");
  eq(timesRows(p, [...NIGHT_DEPS, 1445]).slice(-1).map((r) => `${r.h}: ${r.times.join(",")}`), ["24: 1445"],
    "after the end of a window with set times it is still listed (a set-time trip reaching the stop late)");
  eq(timesRows(null, [420, 450]).map((r) => r.h), [7], "no posted schedule: every departure by hour (hourRows)");
});

test("posted: the source line and the disclaimer say where the schedule comes from; only the University's page is linked", () => {
  const p = postedOf(svc(NORTH), "N");
  const good = sourceFoot({ posted: { source: "https://safety-security.uchicago.edu/en/transportation/shuttle-services", checked: "2026-12-08" } }, p);
  ok(good.includes('<a href="https://safety-security.uchicago.edu/en/transportation/shuttle-services" target="_blank" rel="noopener">posted schedule</a>'), good);
  ok(good.startsWith("Hours and how often: the University's ") && good.includes("(checked Dec 8, 2026)") && good.includes("Passio's timetable"), good);
  const bad = sourceFoot({ posted: { source: "https://evil.example/x", checked: "soon" } }, p);
  ok(!bad.includes("<a") && !bad.includes("checked"), "any other address: no link; a bad date: none shown");
  ok(!sourceFoot({ posted: { source: 'https://safety-security.uchicago.edu/"><img>', checked: "" } }, p).includes("<a"), "no markup through the address");
  for (const checked of ["2026-13-08", "2026-00-08", "2026-12-00"])
    ok(!/undefined|checked/.test(sourceFoot({ posted: { source: "https://safety-security.uchicago.edu/x", checked } }, p)), `${checked}: no date at all, never "undefined"`);
  eq(sourceFoot({}, null), "Hours and bus counts come from the official published schedule. Live service may differ.");
  eq(headwayNote("Harper Court", true), "Posted schedule, times at Harper Court. Buses often don't keep to this schedule, so go by the live times when buses are running.");
  ok(!/[–—]/.test(good + bad), "no dash characters");
});

// Posted hours for riders, Passio's listed hours for the display rules tuned on them (2026-12-08): the 53rd's posted
// 7 AM to 6 PM, Passio's 7:00 AM to 7:25 PM kept as "listed" (tools/build_gtfs.py posted_service).
const WD = { first: "07:00", last: "18:00", trips: 28, buses: Array(24).fill(1), spans: [["07:00", "18:00"]], listed: [["07:00", "19:25"]] };
const EXPRESS = { routes: { E: { days: { mon: WD, tue: WD, wed: WD, thu: WD, fri: WD, sat: null, sun: null }, exceptions: [] } } };
const WED = (h, m) => Date.UTC(2026, 9, 14, h + 5, m) / 1000;   // Wed 2026-10-14, Chicago CDT

test("posted: riders read the posted hours; the display rules read Passio's listed hours", () => {
  eq([isScheduledNow(EXPRESS, "E", WED(17, 50)), isScheduledNow(EXPRESS, "E", WED(18, 5))], [true, false], "posted: until 6:00 PM");
  eq(scheduledUntil(EXPRESS, "E", WED(17, 50)), "18:00");
  eq([isListedNow(EXPRESS, "E", WED(18, 5)), isListedNow(EXPRESS, "E", WED(19, 30))], [true, false], "listed: until 7:25 PM");
  eq(hoursKey(EXPRESS, "E", "2026-10-14", "wed"), "07:00-19:25", "the learned files (idle.json, service_seen.json) keep their key");
  eq(inListedHours(EXPRESS, "E", WED(18, 5)), true, "an operator detour alert still counts after the posted end");
  const bus = { position: { latitude: 41.8, longitude: -87.6 }, timestamp: WED(18, 5), trip: { route_id: "E", trip_id: "t" }, vehicle: { id: "v" } };
  ok(isOperating(bus, { routes: { E: {} }, service: EXPRESS, trips: [], feedTs: WED(18, 5), nowS: WED(18, 5), staticLoaded: true }),
    "a bus finishing the 6:00 PM trip stays shown with no Passio prediction");
  ok(!isOperating({ ...bus, timestamp: WED(19, 40) }, { routes: { E: {} }, service: EXPRESS, trips: [], feedTs: WED(19, 40), nowS: WED(19, 40), staticLoaded: true }),
    "past Passio's listed hours with no prediction: not in service, as before");
  const plain = { routes: { E: { days: { wed: { first: "07:00", last: "18:00", spans: [["07:00", "18:00"]] } }, exceptions: [] } } };
  eq([isListedNow(plain, "E", WED(18, 5)), hoursKey(plain, "E", "2026-10-14", "wed")], [false, "07:00-18:00"], "no listed hours: the day's own");
  eq(isListedNow({ routes: {} }, "E", WED(12, 0)), null, "no schedule data");
});

test("posted: on a break day only the posted schedule removes, riders see no service and the display rules keep Passio's hours", () => {
  const SAT = (d, h, m) => Date.UTC(2026, 11, d, h + 6, m) / 1000;   // December 2026, Chicago CST
  const sls = { routes: { S: { days: { sat: { first: "18:00", last: "24:30", spans: [["18:00", "24:30"]], listed: [["18:00", "24:55"]] } },
    exceptions: [{ date: "2026-12-19", type: "removed", days: "sat", hours: null, listed: [["18:00", "24:55"]] },
                 { date: "2026-12-26", type: "removed", days: "sat", hours: null }] } } };
  eq([isScheduledNow(sls, "S", SAT(12, 20, 0)), isScheduledNow(sls, "S", SAT(19, 20, 0))], [true, false], "Sat Dec 19, a break day: no service for riders");
  eq([isListedNow(sls, "S", SAT(19, 20, 0)), isListedNow(sls, "S", SAT(19, 24, 40)), isListedNow(sls, "S", SAT(19, 17, 0))], [true, true, false],
    "the display rules: Passio's 6 PM to 12:55 AM that night too, after midnight included");
  eq(hoursKey(sls, "S", "2026-12-19", "sat"), "18:00-24:55", "idle.json and service_seen.json keep their key");
  eq([isListedNow(sls, "S", SAT(26, 20, 0)), hoursKey(sls, "S", "2026-12-26", "sat")], [false, ""], "a removal Passio has too: none, as before");
  const bus = { position: { latitude: 41.8, longitude: -87.6 }, timestamp: SAT(19, 20, 0), trip: { route_id: "S", trip_id: "t" }, vehicle: { id: "v" } };
  ok(isOperating(bus, { routes: { S: {} }, service: sls, trips: [], feedTs: SAT(19, 20, 0), nowS: SAT(19, 20, 0), staticLoaded: true }),
    "a South Loop bus reporting on a break night stays shown with no Passio prediction, as before Dec 8");
});
