// The route page's Schedule card (owner 2026-11-09: "Every 30 minutes between x times", with a disclaimer that buses
// often don't keep to it; 2026-12-08: "laid out in a confusing way ... not following the posted proper schedule"): the
// week's hours, "How often" (time range first), the last bus, all times, then the bars. Renders with
// ui/views/route.js and checks the layout with route.css.
import { test, eq, ok } from "./lib.js";
import { renderRoute, renderService, headwayNote, sourceFoot } from "../js/ui/views/route.js";
import { fixture } from "./views-fixtures.js";
import { serviceFixture, utc } from "./route-fixtures.js";

const WED_10AM = utc("2026-10-14T15:00:00Z"), WED_10PM = utc("2026-10-15T03:00:00Z");
const withAt = (svc, rid, at) => { svc.routes[rid].at = at; return svc; };
const svcState = (over = {}) => fixture({ routeId: "R1", service: withAt(serviceFixture(), "R1", "S2"), ...over });
const text = (h) => { const b = document.createElement("div"); b.innerHTML = h; return b.textContent.replace(/\s+/g, " "); };
const rows = (h) => {
  const box = document.createElement("div");
  box.innerHTML = h;
  return [...box.querySelectorAll(".r-frow")].map((li) => ({
    say: li.querySelector(".v-sr")?.textContent, k: li.querySelector(".r-fk")?.textContent, w: li.querySelector(".r-fw")?.textContent,
    hidden: [...li.querySelectorAll(".r-fk, .r-fw")].every((x) => x.getAttribute("aria-hidden") === "true"),
  }));
};

test("route page: the Schedule card lists the week, then how often (time range first), then the bus counts", () => {
  const h = renderRoute(svcState(), WED_10AM);
  const week = h.indexOf('class="r-week"'), list = h.indexOf("How often, today"), bars = h.indexOf("Scheduled buses by hour, today"), foot = h.indexOf("official published schedule");
  ok(week > 0 && list > week && bars > list && foot > bars, "week, how often, bus counts, the section's footnote: " + JSON.stringify({ week, list, bars, foot }));
  ok(h.includes('<h2 class="r-h" id="r-svc-h">Schedule</h2>'), "one section named Schedule");
  ok(h.includes('<h3 class="r-h4" id="r-freq-h">How often, today</h3>'), "the card's title style");
  ok(h.includes('<ul class="r-flist" aria-labelledby="r-freq-h">'), "the list is named by its title");
  const r = rows(h);
  eq(r.map((x) => `${x.w} | ${x.k}`), ["7:00 to 8:00 AM | Every 30 min", "8:00 to 10:30 AM | Every 15 min", "10:30 AM to 6:00 PM | Every 30 min", "7:00 PM | 1 trip"]);
  const li = dom(h).querySelector(".r-frow");
  ok(li.querySelector(".r-fw").compareDocumentPosition(li.querySelector(".r-fk")) & Node.DOCUMENT_POSITION_FOLLOWING, "the time range comes first, like the posted page");
  eq(r.map((x) => x.say), ["Every 30 minutes, 7:00 to 8:00 AM", "Every 15 minutes, 8:00 to 10:30 AM", "Every 30 minutes, 10:30 AM to 6:00 PM", "1 trip, 7:00 PM"], "one natural sentence per row");
  ok(r.every((x) => x.hidden), "the visible halves are hidden from screen readers (the sentence carries them)");
  ok(text(h).includes("Timetable only, times at Library. Buses often don't keep to this schedule, so go by the live times when buses are running."), "disclaimer names the stop the times are for");
  ok(h.includes('<p class="r-fnote"><svg class="ic"'), "the disclaimer is the card's last row with an info glyph");
  ok(!/[\u2013\u2014]/.test(text(h)), "no dash characters (docs/DESIGN.md Copy)");
});

test("route page: a closed route shows the Schedule with the hours, before the stops", () => {
  const h = renderRoute(svcState({ buses: [] }), WED_10PM);
  const list = h.indexOf("How often, today"), stops = h.indexOf('id="r-stops-h"');
  ok(list > 0 && stops > list, "hours (with the list) first, then the Stops heading: " + JSON.stringify({ list, stops }));
  eq((h.match(/id="r-freq-h"/g) || []).length, 1, "once");
});

test("route page: how often shows without bars (one bus all day); without departures the card keeps the week alone", () => {
  const svc = withAt(serviceFixture(), "R1", "S2");
  for (const k of ["mon", "tue", "wed", "thu", "fri"]) svc.routes.R1.days[k].buses = svc.routes.R1.days[k].buses.map((n) => (n ? 1 : 0));
  let h = renderService(svcState({ service: svc }), "R1", WED_10AM);
  ok(!h.includes("Scheduled buses by hour") && h.includes("How often, today"), "no bars worth drawing, the list still shows");
  const old = withAt(serviceFixture(), "R1", "S2");
  for (const k of ["mon", "tue", "wed", "thu", "fri"]) delete old.routes.R1.days[k].dep;   // a cached service.json from before dep
  h = renderService(svcState({ service: old }), "R1", WED_10AM);
  ok(h.includes("Scheduled buses by hour, today") && h.includes('class="r-week"') && !h.includes("r-flist") && !h.includes("r-fnote"), "the week and the bars, no empty how-often list");
  const noAt = serviceFixture();
  ok(text(renderService(svcState({ service: noAt }), "R1", WED_10AM)).includes("Timetable only. Buses often"), "no reference stop: no stop name");
  eq(headwayNote(""), "Timetable only. Buses often don't keep to this schedule, so go by the live times when buses are running.");
});

test("route page: the card and the bars follow calendar changes and the service day, the same day", () => {
  const s = svcState();
  const extra = renderService(s, "D", utc("2026-10-10T15:00:00Z"));   // the extra Saturday, every 20 min
  ok(extra.includes("How often, today"), "the calendar change's own day");
  eq(rows(extra).map((x) => x.say), ["Every 20 minutes, 10:00 AM to 2:00 PM"]);
  ok(!extra.includes("Scheduled buses by hour"), "no bus counts for that day: no bars (never the regular Saturday's or Monday's)");
  const hol = renderService(s, "D", utc("2026-11-26T16:00:00Z"));      // Thanksgiving off
  ok(hol.includes("How often, weekdays") && hol.includes("Scheduled buses by hour, weekdays"), "a cancelled day: the weekday's regular timetable, named, the card and the bars alike");
  ok(text(hol).includes("Holiday schedule today: no service") && rows(hol).length > 0 && !rows(hol).some((x) => x.k === "No service"), "says so above the regular schedule");
  const night = renderService(s, "N", utc("2026-10-08T07:00:00Z"));    // Thu 2 AM = Wednesday's night service
  ok(night.includes("How often, Wednesday"), "after midnight: yesterday's service day by name");
  eq(rows(night).map((x) => x.say), ["Every 15 minutes, 4:00 to 11:00 PM", "Every 30 minutes, 11:00 PM to 4:00 AM"]);
  const sun = renderService(s, "R1", utc("2026-10-11T15:00:00Z"));      // a weekday route on Sunday
  ok(sun.includes("How often, weekdays") && sun.includes("Scheduled buses by hour, weekdays"), "the weekday schedule, card and bars");
  ok(text(sun).includes("No service today. Next service Monday.") && !sun.includes('class="seg'), "said once above it; no empty weekend tab");
});

test("route page: the Schedule card escapes the stop name", () => {
  const s = svcState();
  s.stops = { ...s.stops, S2: { ...s.stops.S2, name: '<img src=x onerror="alert(1)">' } };
  const h = renderService(s, "R1", WED_10AM);
  ok(!h.includes("<img") && h.includes("times at &lt;img src=x onerror="), "escaped");
  ok(text(h).includes('times at <img src=x onerror="alert(1)">.'), "reads as the plain name");
});

test("route page: the Schedule card fits 320 px at 200% text, rows never overflow", () => {
  const root = document.documentElement, was = root.style.fontSize;
  const box = document.createElement("div");
  box.style.cssText = "position:absolute;left:-10000px;top:0;width:288px";   // 320 minus the sheet's 16 pt insets
  box.innerHTML = renderService(svcState(), "R1", WED_10AM);
  document.body.appendChild(box);
  try {
    for (const size of ["100%", "200%"]) {
      root.style.fontSize = size;
      const card = box.querySelector(".r-freq"), cr = card.getBoundingClientRect();
      ok(card.scrollWidth <= card.clientWidth + 1, `${size}: no sideways scroll (${card.scrollWidth} > ${card.clientWidth})`);
      for (const el of card.querySelectorAll(".r-fk, .r-fw, .r-fnote")) {
        const r = el.getBoundingClientRect();
        ok(r.right <= cr.right + 0.5 && r.left >= cr.left - 0.5, `${size}: "${el.textContent}" inside the card`);
      }
      eq(getComputedStyle(card.querySelector(".r-fw")).fontVariantNumeric, "tabular-nums", "tabular times");
    }
  } finally { root.style.fontSize = was; box.remove(); }
});

test("route page: the Schedule card on real data (service.json + stops.json, the posted schedule)", async () => {
  const [svc, stops] = await Promise.all(["service", "stops"].map(async (f) => (await fetch(`../data/${f}.json`, { cache: "no-store" })).json()));
  const s = fixture({ service: svc, stops });
  let shown = 0;
  for (const rid of Object.keys(svc.routes)) {
    const h = renderService(s, rid, WED_10AM);
    if (!h.includes("r-flist")) continue;
    shown++;
    const r = rows(h);
    ok(r.length > 0 && r.every((x) => /^(About every|Every) \d+ min$|^Every \d+ to \d+ min$|^\d trips?$|^No service$/.test(x.k) && /\d:\d\d/.test(x.w)), rid + " " + JSON.stringify(r));
    const at = svc.routes[rid].posted?.from || svc.routes[rid].at;
    if (at) ok(text(h).includes(`times at ${stops[at].name}.`), rid + " names its stop");
    if (svc.routes[rid].posted) ok(text(h).includes("Posted schedule") && text(h).includes("the University's posted schedule"), rid + " says the posted schedule");
  }
  ok(shown > 0, "some routes show how often");
  // the 53rd Street Express (owner 2026-12-08): the posted hours and paces, no 7 PM trip, the last bus and its stop
  const x = dom(renderService(s, "4346", WED_10AM));
  eq([...x.querySelectorAll(".r-wrow")].map((w) => w.textContent), ["Mon-Fri7:00 AM to 6:00 PM", "Sat-SunNo service"]);
  eq(rows(x.innerHTML).map((r) => `${r.w} | ${r.k}`), ["7:00 to 8:00 AM | Every 30 min", "8:00 to 10:30 AM | Every 15 min", "10:30 AM to 6:00 PM | Every 30 min"]);
  eq(x.querySelector(".r-flast").textContent, "Last bus 6:00 PM from Harper Court (NE Corner)");
  const n = dom(renderService({ ...s, freq: { rid: "1075", open: true } }, "1075", WED_10PM - 3600));   // North, Wed 9 PM
  eq(rows(n.innerHTML).map((r) => `${r.w} | ${r.k}`), ["4:00 to 9:00 PM | Every 15 to 30 min", "9:00 PM to 12:00 AM | Every 30 min"]);
  ok(n.querySelector("#r-ftimes tr.is-untimed") && !n.querySelector("#r-ftimes tr.is-untimed .r-tm"), "4 to 9 PM: one row, no set times posted, never Passio's minutes");
  eq([...n.querySelectorAll("#r-ftimes tbody tr:not(.is-untimed) th > span:first-child")].map((t) => t.textContent), ["9 PM", "10 PM", "11 PM"]);
  eq(n.querySelector("#r-ftimes tbody tr:not(.is-untimed) .r-tms").textContent.replace("Next", ""), ":00:30", "9 PM: on the hour and half-past");
  const early = dom(renderService({ ...s, freq: { rid: "1075", open: true } }, "1075", WED_10AM + 4 * 3600));   // North, Wed 2 PM
  eq(early.querySelector(".r-fnext").textContent, "Buses from 4:00 PM, every 15 to 30 min, no set times",
    "before 4 PM the next bus comes in the window with no set times, not at 9:00 PM");
  eq(early.querySelectorAll("#r-ftimes .r-tm.is-next").length, 0, "9:00 PM is not marked Next while buses come from 4 PM");
  const inside = dom(renderService({ ...s, freq: { rid: "1075", open: true } }, "1075", WED_10AM + 8 * 3600));   // North, Wed 6 PM
  eq([inside.querySelector(".r-fnext").textContent, inside.querySelectorAll("#r-ftimes .r-tm.is-next").length], ["Now: Every 15 to 30 min, no set times", 0],
    "inside the window with no set times 9:00 PM is not marked Next either");
});

test("route page: every route's Schedule card at every hour of a week of real data reads cleanly", async () => {
  // a sweep over the committed web/data (the posted schedule): no "undefined", "NaN" or "null" in the words, Show all
  // times except where every window has a posted pace and no set times (Midway Metra posts no pace: Passio's times),
  // opened tables with exactly one line above them, a Next mark only
  // with a "Next scheduled bus" line, and "Now:" only inside a window with no set times
  const [svc, stops] = await Promise.all(["service", "stops"].map(async (f) => (await fetch(`../data/${f}.json`, { cache: "no-store" })).json()));
  const MON = utc("2026-12-07T06:00:00Z");   // Mon Dec 7, 12:00 AM CST
  let cards = 0;
  for (const rid of Object.keys(svc.routes)) {
    const posted = svc.routes[rid].posted;
    const untimed = !!posted && posted.windows.every((w) => !w.set && w.every != null);
    for (let hr = 0; hr < 7 * 24; hr += 1) {
      const t = MON + hr * 3600 + 7 * 60;   // :07 past each hour
      const b = document.createElement("div");
      b.innerHTML = renderService(fixture({ service: svc, stops, freq: { rid, open: true } }), rid, t);
      const words = b.textContent;
      ok(!/undefined|NaN|\bnull\b/.test(words), `${rid} ${hr}: ${words.match(/.{0,40}(undefined|NaN|null).{0,20}/)?.[0]}`);
      if (!b.querySelector(".r-freq .r-flist")) continue;
      cards++;
      const more = b.querySelector(".r-fmore");
      if (untimed) ok(!more, `${rid} ${hr}: Show all times on a route with no set times`);
      const next = b.querySelectorAll(".r-fnext");
      if (b.querySelector("#r-ftimes") && b.querySelector("#r-ftimes tr.is-now")) ok(next.length === 1, `${rid} ${hr}: ${next.length} lines above the table`);
      const line = next[0] ? next[0].textContent : "";
      if (b.querySelector("#r-ftimes .r-tm.is-next")) ok(line.startsWith("Next scheduled bus "), `${rid} ${hr}: Next mark with "${line}"`);
      if (line.startsWith("Now: ")) ok(!!b.querySelector("#r-ftimes tr.is-untimed.is-now"), `${rid} ${hr}: "${line}" outside a window with no set times`);
    }
  }
  ok(cards > 300, `${cards} cards checked`);
});

// ---- All times by hour (owner 2026-11-09: "expandable to show exactly what time of day the bus can be expected. The table
// should highlight the current time. It can break it down between the weekday and weekend.")
const WED_1005 = utc("2026-10-14T15:05:00Z"), WED_1930 = utc("2026-10-15T00:30:00Z");
const dom = (h) => { const b = document.createElement("div"); b.innerHTML = h; return b; };
const opened = (over = {}) => svcState({ freq: { rid: "R1", open: true, tab: null }, ...over });

test("times table: collapsed by default, a 44 px Show all times button with aria-expanded; opened, the table by hour", () => {
  let b = dom(renderService(svcState(), "R1", WED_1005));
  let btn = b.querySelector(".r-fmore");
  eq([btn.textContent.trim(), btn.getAttribute("aria-expanded"), btn.hasAttribute("aria-controls"), !!b.querySelector("#r-ftimes")], ["Show all times", "false", false, false]);
  eq(btn.dataset.action, "route:freqopen");
  b = dom(renderService(opened(), "R1", WED_1005));
  btn = b.querySelector(".r-fmore");
  eq([btn.textContent.trim(), btn.getAttribute("aria-expanded"), btn.getAttribute("aria-controls")], ["Hide times", "true", "r-ftimes"]);
  const rows = [...b.querySelectorAll("#r-ftimes tbody tr")];
  eq(rows.map((r) => r.querySelector("th [aria-hidden]").textContent), ["7 AM", "8 AM", "9 AM", "10 AM", "11 AM", "12 PM", "1 PM", "2 PM", "3 PM", "4 PM", "5 PM", "6 PM", "7 PM"]);
  eq(rows[1].querySelector(".r-tms").textContent, ":00:15:30:45", "minutes after the hour");
  ok(b.querySelector("#r-ftimes caption").textContent.includes("Scheduled times at Library, by hour"), "the table names its stop");
  ok(b.querySelector(".r-fnote") && b.querySelector(".r-fnote").compareDocumentPosition(b.querySelector("#r-ftimes")) & Node.DOCUMENT_POSITION_PRECEDING, "the disclaimer stays, under the table");
  eq(renderService(svcState({ freq: { rid: "R2", open: true } }), "R1", WED_1005).includes("r-ftimes"), false, "another route's open state does not apply");
});

test("times table: today's tab marks the current hour (Now) and the next bus (Next), in words for screen readers too", () => {
  const b = dom(renderService(opened(), "R1", WED_1005));   // Wed 10:05 AM: buses 10:00, 10:15, 10:30
  const now = b.querySelectorAll("#r-ftimes tr.is-now");
  eq(now.length, 1);
  eq([now[0].querySelector("th .v-sr").textContent, now[0].querySelector(".r-tnow").textContent], ["10 AM, now", "Now"]);
  eq(now[0].querySelector("td .v-sr").textContent, "10:00 AM, 10:15 AM, next, 10:30 AM");
  const next = b.querySelectorAll("#r-ftimes .r-tm.is-next");
  eq([next.length, next[0].textContent], [1, ":15Next"], "one Next, outlined and labeled");
  eq(b.querySelector(".r-fnext").textContent, "Next scheduled bus 10:15 AM");
  const late = dom(renderService(opened(), "R1", WED_1930));   // 7:30 PM: the 7:00 PM bus was the last
  eq([late.querySelector(".r-fnext").textContent, late.querySelectorAll(".r-tm.is-next").length], ["No more scheduled buses today.", 0]);
  eq(late.querySelector("tr.is-now th .v-sr").textContent, "7 PM, now");
});

test("times table: after midnight a night route's 12 AM row is on the evening's service day, marked now", () => {
  const s = svcState({ routeId: "N", freq: { rid: "N", open: true } });
  const b = dom(renderService(s, "N", utc("2026-10-08T05:10:00Z")));   // Thu 12:10 AM CDT
  ok(b.querySelector("#r-freq-h").textContent === "How often, Wednesday", b.querySelector("#r-freq-h").textContent);
  const hours = [...b.querySelectorAll("#r-ftimes th [aria-hidden]")].map((x) => x.textContent);
  eq([hours[0], hours[7], hours[8], hours[hours.length - 1]], ["4 PM", "11 PM", "12 AM", "4 AM"]);
  eq(b.querySelector("tr.is-now th .v-sr").textContent, "12 AM, now");
  eq(b.querySelector(".r-fnext").textContent, "Next scheduled bus 12:30 AM");
});

test("times table: the highlight is today's only; tabs only for days with service", () => {
  const svc = withAt(serviceFixture(), "R1", "S2");
  svc.routes.R1.days.sat = { ...svc.routes.R1.days.mon, dep: [600, 60, 60, 60] };   // Saturdays 10 AM to 1 PM, hourly
  const s = svcState({ service: svc, freq: { rid: "R1", open: true, tab: "sat" } });
  const b = dom(renderService(s, "R1", WED_1005));
  eq([...b.querySelectorAll(".seg button")].map((x) => [x.textContent, x.getAttribute("aria-pressed")]), [["Weekday", "false"], ["Saturday", "true"]], "no Sunday tab: no service then (the week rows say so)");
  eq(b.querySelector("#r-freq-h").textContent, "How often, Saturdays");
  eq([b.querySelectorAll("tr.is-now").length, b.querySelectorAll(".is-next").length, !!b.querySelector(".r-fnext")], [0, 0, false], "no Now / Next on another day");
  eq([...b.querySelectorAll("#r-ftimes th [aria-hidden]")].map((x) => x.textContent), ["10 AM", "11 AM", "12 PM", "1 PM"]);
  ok(b.querySelector(".r-bars") === null || renderService(s, "R1", WED_1005).includes("Scheduled buses by hour, Saturdays"), "the bars follow the tab");
  const sun = dom(renderService(svcState({ service: svc, freq: { rid: "R1", open: true, tab: "sun" } }), "R1", WED_1005));
  eq(sun.querySelector(".seg button[aria-pressed=true]").textContent, "Weekday", "an unknown or empty tab falls back to today's");
  const we = dom(renderService(svcState({ freq: { rid: "R1", tab: "sat-sun" } }), "R1", WED_1005));
  eq([we.querySelector("#r-freq-h").textContent, we.querySelectorAll(".seg button").length], ["How often, today", 0], "weekend without service: no tabs at all, today's weekday schedule");
});

test("times table: calendar changes, today's tab says so", () => {
  const extra = dom(renderService(svcState(), "D", utc("2026-10-10T15:00:00Z")));
  eq(extra.querySelector(".r-fday").textContent, "Extra service today");
  eq(extra.querySelector(".r-fk").textContent, "Every 20 min");
  const hol = dom(renderService(svcState(), "D", utc("2026-11-26T16:00:00Z")));
  eq(hol.querySelector(".r-fday").textContent, "Holiday schedule today: no service");
});

test("times table: 320 px at 200% text, rows and the button fit; the button is at least 44 px tall", () => {
  const root = document.documentElement, was = root.style.fontSize;
  const box = document.createElement("div");
  box.style.cssText = "position:absolute;left:-10000px;top:0;width:288px";
  box.innerHTML = renderService(opened(), "R1", WED_1005);
  document.body.appendChild(box);
  try {
    for (const size of ["100%", "200%"]) {
      root.style.fontSize = size;
      const card = box.querySelector(".r-freq"), cr = card.getBoundingClientRect();
      ok(card.scrollWidth <= card.clientWidth + 1, `${size}: no sideways scroll`);
      for (const el of card.querySelectorAll(".r-ftab th, .r-tm, .seg button")) {
        const r = el.getBoundingClientRect();
        ok(r.right <= cr.right + 0.5 && r.left >= cr.left - 0.5, `${size}: "${el.textContent}" inside the card`);
      }
      ok(box.querySelector(".r-fmore").getBoundingClientRect().height >= 44, `${size}: 44 px button`);
    }
  } finally { root.style.fontSize = was; box.remove(); }
});

// Owner 2026-11-30: "Bus scheudle over day each day in the histogram breakdown should show the amount (integer) above each
// bar." Every bar has its count, dense days (more than 14 hours) and empty hours (0, muted) included, and the numbers
// fit at 393 px without running into each other, also at 200% text.
test("route hourly: every bar of Scheduled buses by hour shows its count, dense days and 0 included, and they fit", () => {
  const b = Array(24).fill(0);
  for (let h = 6; h <= 23; h++) b[h] = h === 13 || h === 14 ? 0 : h >= 16 && h <= 19 ? 3 : h >= 8 && h <= 10 ? 2 : 1;
  b[0] = 1;
  const long = { first: "06:30", last: "24:25", trips: 40, buses: b, spans: [["06:30", "12:45"], ["15:00", "24:25"]] };
  const svc = serviceFixture();
  svc.routes.R1 = { days: { mon: long, tue: long, wed: long, thu: long, fri: long, sat: long, sun: long }, exceptions: [] };
  const h = renderService(svcState({ service: svc }), "R1", WED_10AM);
  const host = document.createElement("div");
  host.style.cssText = "width:361px;position:absolute;left:0;top:0";   // the sheet's content width on a 393 px phone
  host.innerHTML = h;
  document.body.appendChild(host);
  try {
    const bars = [...host.querySelectorAll(".r-bars .r-bar")];
    eq(bars.length, 19, "6 AM to 12 AM: 19 hours, a dense day");
    ok(host.querySelector(".r-bars").classList.contains("is-dense"));
    const nums = bars.map((x) => x.querySelector(".r-barn")?.textContent);
    eq(nums, ["1", "1", "2", "2", "2", "1", "1", "0", "0", "1", "3", "3", "3", "3", "1", "1", "1", "1", "1"], "every bar its integer");
    ok(bars.every((x) => /^\d+$/.test(x.querySelector(".r-barn").textContent)), "never blank");
    eq(bars.filter((x) => x.querySelector(".r-barn").classList.contains("is-zero")).length, 2, "the two empty hours: 0, muted");
    ok(host.querySelector(".r-bars").getAttribute("aria-hidden") === "true" && host.querySelector(".r-bartext"), "decorative; the list says it for screen readers");
    const fits = () => {
      const r = bars.map((x) => x.querySelector(".r-barn").getBoundingClientRect());
      return r.every((x, i) => x.width > 0 && x.height > 0 && (i === 0 || r[i - 1].right <= x.left + 0.5));
    };
    ok(fits(), "no number runs into the next at 393 px");
    const root = document.documentElement, before = root.style.fontSize;
    root.style.fontSize = "34px";   // 200% text
    try { ok(fits(), "no number runs into the next at 200% text"); } finally { root.style.fontSize = before; }
    // a day of 14 hours or fewer: the numbers at the caption size, the same rule
    const short = renderService(svcState(), "R1", WED_10AM);
    const d = document.createElement("div");
    d.innerHTML = short;
    ok([...d.querySelectorAll(".r-bar .r-barn")].every((x) => /^\d+$/.test(x.textContent)), "a short day too");
  } finally { host.remove(); }
});
