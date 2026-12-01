/**
 * @module ui/views/route
 * Route detail: status line + today's scheduled hours, stop timeline in route order with the next ETA
 * per stop, a parallel "bus rail" showing where each bus is between stops and which way it flows
 * (route order = travel direction, loops wrap), then "Hours & service" from the official schedule
 * (week, calendar changes, route alerts, scheduled buses by hour). While the route is closed (routeClosed: no bus
 * running and not scheduled now) "Hours & service" comes first, under a "Stops" heading for the timeline (owner
 * 2026-10-27), and the no-bus help (operator's route assistance number, 773.702.8181) follows it instead of coming
 * first (owner 2026-10-29: hours and scheduled buses by hour first). The map focuses on the route (core/visibility.js mapFocus); route:open, and a tap on the route's
 * line on the map (main.js onLineTap), also fit the map to the route shape.
 * Station times (owner 2026-11-20: "Shouldn't each station have a predicted arrival time when viewing it?"; core/eta.js,
 * stationTime): every station shows one time of three kinds: a live Passio time ("3 min"; Passio's filler never counts),
 * else an estimate from where a bus of the route is ("~5 min" over "est."; past EST_MAX_MIN "3 stops away" over "Not
 * live"), else, while the route is scheduled now, the timetable's next time there ("1:15 PM" over "Scheduled"). The
 * footer explains each mark shown (ETA_NOTES). A closed route keeps no times.
 * Bus numbers (owner 2026-10-30, core/busnum.js): a route with 2 or more buses names them "Bus 1", "Bus 2"; a bus
 * picked in "Where the buses are" (or the bus menu's "See the whole route") is picked (store.busId): every station
 * then shows THAT bus's own time for one lap (core/eta.js busTimes: live, else est.; none where its lap does not reach;
 * never another bus's or the timetable's), under "Showing Bus 2's times" with "Show the next bus at each stop". Leaving
 * the page or the bus going away clears it (main.js). Not picked, each station's next time names its bus on a line
 * with several ("3 min" over "Bus 2", "~5 min" over "est. · Bus 2", spoken "Bus 2 in 3 min"; owner 2026-11-06,
 * core/busnum.js arrivalBusName); one bus on the line: no name.
 * Line replaces line (owner 2026-11-02, ui/router.js replaceSelf): another route opened from this page (a map line or bus
 * tap) takes this page's place in the back stack, so Back returns to the menu the first route page was opened from.
 */
import { registerView } from "../router.js";
import { registerAction } from "../actions.js";
import { esc, safeColor, textOn } from "../../core/esc.js";
import { nowS, minsUntil, ago, clockOfDay, clock24 } from "../../core/time.js";
import { hav } from "../../core/geo.js";
import { staleLevel, staleNote, runningText, runningCount, activeAlerts, alertText, alertRouteIds, liveUnknown } from "../../core/arrivals.js";
import { effectiveHidden } from "../../core/visibility.js";
import { serviceHoursAt, isScheduledNow, weekSummary, upcomingChanges, hourBuses, groupHours, hourLabel, routeService, scheduleDay, departures, hourlyHeadways, headwayLine,
  scheduleTabs, hourRows, nowMinute, nextDeparture, allDay, localParts } from "../../core/schedule.js";
import { svg } from "../icons.js";
import { emptyState, skeleton, OFFICIAL_PHONE, liveDotHTML, segmented } from "../components.js";
import { noLiveStatus, scheduledNoLive } from "../../core/operating.js";
import { awayCount, awayText } from "../../core/offroute.js";
import { noBusHelpHTML } from "./alerts.js";
import { busKey, numberMap, busName, selectedBus, arrivalBusName, COUNT_NOTE } from "../../core/busnum.js";
import { TRANSITION_TEXT } from "../../core/seen.js";
import { stationTimes, busTimes, scheduledAt, timeWords, ETA_NOTES, ETA_WORDS } from "../../core/eta.js";

const STALE_BUS_S = 60;
const DAY_NAME = { mon: "Monday", tue: "Tuesday", wed: "Wednesday", thu: "Thursday", fri: "Friday", sat: "Saturday", sun: "Sunday" };
const INFO = svg("info", 15);
const CHEVRON = '<svg class="r-chev" viewBox="0 0 10 6" width="10" height="6" aria-hidden="true" focusable="false"><path d="M1 1l4 4 4-4" fill="none" stroke="currentColor" stroke-width="1.6" stroke-linecap="round" stroke-linejoin="round"/></svg>';

/**
 * Ordered unique stop ids of a route (a loop's repeated last stop is dropped).
 * @param {string[]} list routeStops[rid]
 * @returns {string[]}
 */
export function stopOrder(list) {
  const out = [];
  for (const id of list || []) if (!out.includes(id)) out.push(id);
  return out;
}

/**
 * ETA label for the timeline.
 * @param {number|undefined} t unix seconds
 * @param {number} now
 * @param {boolean} stale
 * @returns {string}
 */
export function etaLabel(t, now, stale) {
  if (!t) return "";
  const m = minsUntil(t, now);
  return m < 1 ? "Now" : (stale ? "~" : "") + m + " min";
}

/**
 * The time a route page shows at one station (owner 2026-11-20; core/eta.js). A picked bus: its own for one lap
 * (busTimes: live, else est.), past its lap its own later live time (its next trip, stationTimes), else null. Else the route's next (stationTimes: a live Passio
 * time, filler never; else the est. of a bus of the route); none and `sched` (the route is scheduled now): the
 * timetable's next time there (scheduledAt, kind 'sched'; null until data/timetable.json has loaded).
 * @param {object} state store state
 * @param {string} rid
 * @param {string} sid
 * @param {number} now unix seconds
 * @param {{picked?:object|null, own?:object[]|null, sched?:boolean, ride?:Function}} [o] own: busTimes of the picked bus
 *   (once per render); ride: riding minutes between two stops (tests; default core/eta.js defaultRide)
 * @returns {{t:number, kind:'live'|'est'|'sched', away?:number, rid?:string, vehicleId?:string|null, tripId?:string|null}|null}
 */
export function stationTime(state, rid, sid, now, o = {}) {
  if (o.picked) {
    const mine = (o.own || busTimes(state, o.picked, now, o.ride)).find((x) => x.stopId === sid), k = busKey(o.picked);
    return (mine && { ...mine, rid }) || stationTimes(state, sid, { routeId: rid, now, ride: o.ride }).find((a) => a.kind === "live" && a.vehicleId === k) || null;
  }
  const row = stationTimes(state, sid, { routeId: rid, now, ride: o.ride })[0];
  if (row) return row;
  return o.sched ? scheduledAt(state, rid, sid, now) : null;
}

/**
 * What a screen reader hears for a station's time (one sentence with the stop's name; iOS RouteDetailView the same):
 * "next bus in 3 min", "Bus 2 in about 5 min, estimated", "next bus is 3 stops away, not live", "a bus is heading
 * here, not live", "next bus scheduled 1:15 PM, not live"; no time: "no prediction" ("no prediction for Bus 2").
 * @param {string} who "next bus", "Bus 2"
 * @param {{kind?:string, away?:number}|null} row
 * @param {{say:string, far:boolean}|null} tw timeWords(row, ...)
 * @param {string} [pname] the picked bus's name
 * @returns {string}
 */
export function stationSay(who, row, tw, pname = "") {
  if (!tw) return pname ? `no prediction for ${pname}` : "no prediction";
  if (tw.far) return Number(row.away) > 0 ? `${who} is ${tw.say}` : `${who === "next bus" ? "a bus" : who} is heading here, ${ETA_WORDS.notLiveSay}`;
  return `${who} ${tw.say}`;
}

/**
 * Where each live bus of a route is along the stop order.
 * @param {object} state
 * @param {string} rid
 * @param {number} now
 * @returns {{label:string, next:number, prev:number|null, frac:number, stale:boolean, seen:number, text:string}[]}
 *   next/prev are indexes into stopOrder(routeStops[rid]); frac 0..1 from prev toward next (by distance)
 */
export function busPositions(state, rid, now) {
  const list = state.routeStops?.[rid] || [], ids = stopOrder(list);
  const loop = list.length > 2 && list[0] === list[list.length - 1];
  const name = (i) => state.stops?.[ids[i]]?.name || ids[i];
  const out = [], nums = numberMap(state);   // the map badges' numbers (store.busNums: a bus missing from a poll keeps its place)
  const trans = new Set((state.transitioning || []).map(String));   // off its route on its way to a new line (core/seen.js)
  for (const b of state.buses || []) {
    if (b?.trip?.route_id !== rid || !b.stop_id) continue;
    const next = ids.indexOf(b.stop_id);
    if (next < 0) continue;
    const prev = next > 0 ? next - 1 : loop && ids.length > 1 ? ids.length - 1 : null;
    const p = b.position || {}, here = { lat: Number(p.latitude), lon: Number(p.longitude) };
    let frac = 0.5;
    const a = prev === null ? null : state.stops?.[ids[prev]], n = state.stops?.[ids[next]];
    if (a && n && Number.isFinite(here.lat) && Number.isFinite(here.lon)) {
      const dp = hav(a, here), dn = hav(here, n);
      if (dp + dn > 0) frac = Math.min(0.9, Math.max(0.1, dp / (dp + dn)));
    }
    const seen = Number(b.timestamp) || 0, stale = !!seen && now - seen > STALE_BUS_S;
    const num = nums.get(busKey(b)) || 0, called = busName(b, nums);
    const label = num ? called : String(b.vehicle?.label || b.vehicle?.id || "");
    const tr = trans.has(String(b.vehicle?.id ?? ""));
    let text = tr ? `${called}: ${TRANSITION_TEXT}`   // off its line: where Passio says it heads next would mislead
      : `${called} ` + (prev === null ? `approaching ${name(next)}` : `between ${name(prev)} and ${name(next)}, heading to ${name(next)}`);
    if (stale) text += `, location from ${ago(seen, now)}`;
    out.push({ key: busKey(b), num, name: called, label, next, prev, frac, stale, seen, text, tr });
  }
  return out;
}

/** One rail marker (decorative: the bus list above the timeline carries the same text). */
function busMarker(b, color, fg, top, picked) {
  return `<span class="r-bus${b.stale ? " is-stale" : ""}${picked ? " is-picked" : ""}" style="top:${top};background:${color};color:${fg}" aria-hidden="true">${esc(b.label || "Bus")}</span>`;
}

/**
 * "Hours & service" section (schedule data only).
 * @param {object} state
 * @param {string} rid
 * @param {number} now
 * @returns {string}
 */
export function renderService(state, rid, now) {
  const svc = state.service, alerts = activeAlerts(state, now).filter((a) => alertRouteIds(a, state.routes).includes(rid));   // Passio's own ids too (DC-009)
  if (!routeService(svc, rid) && !alerts.length) return "";
  let h = '<section class="r-svc" aria-labelledby="r-svc-h"><h2 class="r-h" id="r-svc-h">Hours &amp; service</h2>';
  const week = weekSummary(svc, rid);
  if (week.length) {
    h += '<dl class="v-card r-week">';
    for (const w of week) h += `<div class="r-wrow"><dt>${esc(w.days)}</dt><dd>${esc(w.label)}</dd></div>`;
    h += "</dl>";
  }
  const changes = upcomingChanges(svc, rid, now);
  if (changes.length || alerts.length) {
    h += '<h3 class="r-h3">Schedule changes</h3><ul class="v-card r-changes">';
    for (const a of alerts) h += `<li><span class="r-tag">Service alert</span> ${esc(alertText(a.header_text) || alertText(a.description_text) || "Service alert")}</li>`;
    for (const c of changes) h += `<li><span class="r-k">${esc(c.label)}</span> ${esc(c.text)}</li>`;
    h += "</ul>";
  } else if (routeService(svc, rid)) h += '<p class="v-sec r-nochange">No schedule changes in the next 30 days.</p>';
  const day = scheduleDay(svc, rid, now);   // the bars and the list show the same day
  if (day) {
    const when = day.today ? (day.yesterday ? DAY_NAME[day.key] : "today") : DAY_NAME[day.key] + "s";
    h += renderBuses(day.day, when);
  }
  h += renderHeadways(state, rid, now);
  if (routeService(svc, rid)) h += '<p class="v-foot">Hours and bus counts come from the official published schedule. Live service may differ.</p>';
  return h + "</section>";
}

/** The note under "Schedule by hour" (owner 2026-11-09: "a disclaimer that the bus schedules don't often follow this schedule"; iOS RouteText.headwayNote). */
export function headwayNote(stopName) {
  return `Timetable only${stopName ? `, times at ${stopName}` : ""}. Buses often don't keep to this schedule, so go by the live times when buses are running.`;
}

const PLURAL = { Weekday: "weekdays", Weekend: "weekends", "Every day": "every day" };
/** The section title's day for a tab: "today", "Wednesday" (after midnight, the evening's service), "weekends", "Saturdays". */
function tabWhen(tab, key) {
  if (tab.today) return tab.yesterday ? DAY_NAME[key] : "today";
  return PLURAL[tab.label] || (tab.keys.length === 1 ? DAY_NAME[tab.keys[0]] + "s" : tab.label);
}

/**
 * The expanded times table (owner 2026-11-09: "show exactly what time of day the bus can be expected ... highlight the
 * current time"): one row per hour of the service day, the hour on the left ("7 AM", or "07" on a 24 hour clock), its
 * departures as minutes on the right (":00 :30"), like a printed timetable. On today's tab the current hour's row is
 * tinted and labeled "Now" and the next departure is outlined and labeled "Next" (words, not color alone); the render tick
 * keeps both current. Screen readers hear "7 AM, now" and "7:00, 7:30, next".
 */
function timesTable(tab, deps, name, now) {
  const rows = hourRows(deps);
  let cur = -1, next = null, h = "";
  if (tab.today) {
    const nm = nowMinute(deps, localParts(now).min, tab.yesterday, allDay(tab.day));
    cur = Math.floor(nm / 60);
    next = nextDeparture(deps, nm);
    h += `<p class="r-fnext">${next === null ? "No more scheduled buses today." : esc(`Next scheduled bus ${clockOfDay(next)}`)}</p>`;
  }
  const h24 = clock24(), hourText = (x) => (h24 ? String(x % 24).padStart(2, "0") : hourLabel(x));
  h += `<table class="r-ftab"><caption class="v-sr">${esc(`Scheduled times${name ? ` at ${name}` : ""}, by hour`)}</caption><tbody>`;
  for (const r of rows) {
    const isNow = r.h === cur;
    const say = r.times.map((m) => clockOfDay(m) + (m === next ? ", next" : "")).join(", ");
    const mins = r.times.map((m) => `<span class="r-tm${m === next ? " is-next" : ""}">:${String(m % 60).padStart(2, "0")}${m === next ? '<span class="r-tnext">Next</span>' : ""}</span>`).join("");
    h += `<tr${isNow ? ' class="is-now"' : ""}><th scope="row"><span aria-hidden="true">${esc(hourText(r.h))}</span><span class="v-sr">${esc(hourLabel(r.h) + (isNow ? ", now" : ""))}</span>${isNow ? '<span class="r-tnow" aria-hidden="true">Now</span>' : ""}</th>`
      + `<td><span class="v-sr">${esc(say)}</span><span class="r-tms" aria-hidden="true">${mins}</span></td></tr>`;
  }
  return h + "</tbody></table>";
}

/**
 * "Schedule by hour" (owner 2026-11-09: "Every 30 minutes between x times", under the bus counts): how often the
 * timetable sends a bus, one line per range (core/schedule.js hourlyHeadways, times in the device's 12 / 24 hour style),
 * then the disclaimer. Each line is one sentence for screen readers ("Every 30 minutes, 7:00 to 10:00 AM").
 * Follow-up (owner 2026-11-09: "expandable to show exactly what time of day the bus can be expected. The table should
 * highlight the current time. It can break it down between the weekday and weekend."): day tabs by the data
 * (core/schedule.js scheduleTabs; today's selected), "Show all times" / "Hide times" (a 44 px button with aria-expanded,
 * collapsed on every visit: store.freq is never saved and main.js clears it off the route page), the times table.
 */
function renderHeadways(state, rid, now) {
  const t = scheduleTabs(state.service, rid, now), days = Object.values(routeService(state.service, rid)?.days || {});
  if (!t || !(days.some((d) => departures(d).length) || t.tabs.some((x) => departures(x.day).length))) return "";   // no departures known (an older service.json)
  const f = state.freq && state.freq.rid === rid ? state.freq : null;
  const tab = t.tabs.find((x) => x.id === (f && f.tab)) || t.tabs.find((x) => x.id === t.selected);
  const deps = departures(tab.day), segs = hourlyHeadways(deps);
  const at = routeService(state.service, rid)?.at, name = at ? state.stops?.[at]?.name || "" : "";
  const open = !!(f && f.open) && segs.length > 0;
  let h = `<h3 class="r-h3" id="r-freq-h">Schedule by hour, ${esc(tabWhen(tab, t.key))}</h3><div class="v-card r-freq">`;
  if (t.tabs.length > 1) h += `<div class="r-ftabs">${segmented(t.tabs.map((x) => ({ id: x.id, label: x.label, on: x.id === tab.id })), { action: "route:freqday", label: "Timetable day" })}</div>`;
  if (tab.note) h += `<p class="r-fday">${esc(tab.note)}</p>`;
  if (!segs.length) {
    const next = tab.next ? `Next service ${DAY_NAME[tab.next]}` : "";
    h += `<ul class="r-flist" aria-labelledby="r-freq-h"><li class="r-frow is-none"><span class="v-sr">${esc("No service" + (next ? ". " + next : ""))}</span><span class="r-fk" aria-hidden="true">No service</span><span class="r-fw" aria-hidden="true">${esc(next)}</span></li></ul>`;
  } else {
    h += '<ul class="r-flist" aria-labelledby="r-freq-h">';
    for (const s of segs) {
      const l = headwayLine(s, clockOfDay);
      h += `<li class="r-frow${s.kind === "none" ? " is-none" : ""}"><span class="v-sr">${esc(l.say)}</span><span class="r-fk" aria-hidden="true">${esc(l.text)}</span><span class="r-fw" aria-hidden="true">${esc(l.when)}</span></li>`;
    }
    h += "</ul>";
    h += `<button type="button" class="r-fmore" data-action="route:freqopen" aria-expanded="${open}"${open ? ' aria-controls="r-ftimes"' : ""}>${open ? "Hide times" : "Show all times"}${CHEVRON}</button>`;
    if (open) h += `<div class="r-ftimes" id="r-ftimes">${timesTable(tab, deps, name, now)}</div>`;
  }
  return h + `<p class="r-fnote">${INFO}<span>${esc(headwayNote(name))}</span></p></div>`;
}

/**
 * Scheduled buses by hour for one day entry (core/schedule.js scheduleDay): bars + text. Every bar has its count above it
 * (owner 2026-11-30: "should show the amount (integer) above each bar"), on days with more than 14 hours too (smaller
 * there) and 0 for an empty hour (muted); the bars are decorative, the list under them says the same for screen readers.
 */
function renderBuses(day, when) {
  const list = hourBuses(day);
  if (!list.length) return "";
  const max = Math.max(...list.map((x) => x.buses));
  if (max <= 1 && list.every((x) => x.buses === list[0].buses)) return "";
  const span = (list[list.length - 1].hour - list[0].hour + 24) % 24 + 1, by = new Map(list.map((x) => [x.hour, x.buses]));
  const bars = Array.from({ length: span }, (_, i) => { const hr = (list[0].hour + i) % 24; return { hour: hr, buses: by.get(hr) || 0 }; });
  const groups = groupHours(list).map((g) => `${hourLabel(g.from)} to ${hourLabel(g.to)}: ${g.buses} bus${g.buses > 1 ? "es" : ""}`);
  let h = `<h3 class="r-h3">Scheduled buses by hour, ${esc(when)}</h3><div class="v-card r-hours"><div class="r-bars${bars.length > 14 ? " is-dense" : ""}" aria-hidden="true">`;
  for (const x of bars) h += `<span class="r-bar"><span class="r-barn${x.buses ? "" : " is-zero"}">${x.buses}</span><span class="r-barfill${x.buses ? "" : " is-zero"}" style="height:${Math.round((x.buses / max) * 70)}%"></span><span class="r-barh">${x.hour % 3 === 0 ? esc(hourLabel(x.hour).replace(" ", "")) : ""}</span></span>`;
  return h + `</div><ul class="v-sec r-bartext">${groups.map((g) => `<li>${esc(g)}</li>`).join("")}</ul></div>`;
}

/**
 * Is the route closed right now (owner 2026-10-27: then "Hours & service" comes before the stops)? No bus of it is
 * running and the schedule does not say it runs now. A scheduled route whose buses send no location stays open
 * (its stops come first, under the "can't confirm" note), and so does a running bus outside the timetable.
 * @param {object} state
 * @param {string} rid
 * @param {number} now unix seconds
 * @returns {boolean}
 */
export function routeClosed(state, rid, now) {
  return !runningCount(state, rid) && isScheduledNow(state.service, rid, now) !== true;
}

/**
 * The collapsed header's trailing summary on a route page (DESIGN-SPEC 10.6; the iPhone app's routeStatus): "2 buses",
 * "Status unknown" in a feed outage, "No live location" for a scheduled route with no reporting bus, else "Not running".
 * Never "Not running" when we cannot know (ship checklist 1).
 * @param {object} state
 * @param {string} rid
 * @param {number} [now]
 * @returns {string}
 */
export function routeStatusText(state, rid, now = nowS()) {
  if (!state || !state.routes || !state.routes[rid] || !state.staticLoaded) return "";
  const n = runningCount(state, rid);
  if (n > 0) return `${n} bus${n === 1 ? "" : "es"}`;
  if (!state.liveLoaded) return "";
  if (liveUnknown(state, now)) return "Status unknown";
  if (scheduledNoLive(state, rid, now)) return "No live location";
  return "Not running";
}

/**
 * The note under a scheduled route with no bus on the map (iOS Kit RouteText.noLiveNote, same words). A bus more than a
 * block off the route (core/offroute.js, store.away) does send its location, so the note then says no bus is ON the route.
 * @param {number} away buses of the route more than a block off it
 * @returns {string}
 */
export function noLiveNote(away) {
  return `${away > 0 ? "No bus is on this route right now" : "No bus on this route is sending its location"}, so we can't confirm it's running. Call ${OFFICIAL_PHONE} before you rely on it.`;
}

/** Status line under the title: buses running + today's scheduled hours; buses hidden for being more than a block off. */
function statusHtml(state, rid, r, n, now) {
  const unknown = liveUnknown(state, now), quiet = !n && !unknown && noLiveStatus(state, rid, now);   // scheduled, silent: not "not running"
  const idle = unknown ? "Live status unavailable" : quiet || "Not running right now";   // a feed outage is not "not running"
  const lvl = staleLevel(state, now), away = unknown ? 0 : awayCount(state.away, rid);
  let h = `<p class="v-status">${n ? liveDotHTML(lvl) : ""}${n ? esc(runningText(n, lvl)) : esc(idle)}${r.short && r.long ? ` &middot; <span class="v-sec">${esc(r.short)}</span>` : ""}</p>`;
  if (away) h += `<p class="v-sec r-away">${esc(awayText(away))}</p>`;   // still tracked; shown again once back within a block
  if (quiet) h += `<p class="v-sec r-nolive">${esc(noLiveNote(away))}</p>`;
  // the service day, not the calendar date: at 12:10 AM a route running until 12:25 AM reads "Friday service ...
  // · Scheduled now", never "Today No service · Scheduled now" (iOS RouteDetailView)
  const sh = serviceHoursAt(state.service, rid, now), today = sh && sh.hours;
  if (today) {
    const on = isScheduledNow(state.service, rid, now);
    const note = today.exception === "removed" ? (today.first ? " (reduced schedule)" : " (schedule change)") : today.exception === "added" ? " (extra service)" : "";
    h += `<p class="v-sec r-today"><span class="r-k">${sh.yesterday ? esc(DAY_NAME[sh.dayKey] + " service") : "Today"}</span> ${esc(today.label)}${esc(note)}${on === null ? "" : ` &middot; <span class="r-sched${on ? " is-on" : ""}">${on ? "Scheduled now" : "Not scheduled now"}</span>`}</p>`;
  }
  return h;
}

/**
 * Render the route view.
 * @param {object} state store state (routeId selects the route)
 * @param {number} [now] unix seconds
 * @param {{ride?:Function}} [o] ride: riding minutes between two stops for the est. times (tests; default data/segments.json)
 * @returns {string}
 */
export function renderRoute(state, now = nowS(), o = {}) {
  if (!state.staticLoaded) return skeleton(6);
  const rid = state.routeId, r = state.routes?.[rid];
  if (!r) return emptyState("Route not found", "This route is not in the current schedule.") + '<button type="button" class="v-btn v-btn--secondary v-btn--block" data-action="route:all">See all routes</button>';
  const color = safeColor(r.color), fg = textOn(color), n = runningCount(state, rid);
  const hidden = effectiveHidden(state).includes(rid), level = staleLevel(state, now), stale = level !== "";
  const list = state.routeStops?.[rid] || [], ids = stopOrder(list);
  const loop = list.length > 2 && list[0] === list[list.length - 1];
  let h = '<div class="v-route">' + statusHtml(state, rid, r, n, now);
  const pos = state.liveLoaded && ids.length ? busPositions(state, rid, now) : [];
  // the live count and bus numbers come from Passio's feed (owner 2026-11-11): one quiet line, under the bus list or the count
  const countNote = n > 0 || pos.length ? `<p class="v-sec r-count">${esc(COUNT_NOTE)}</p>` : "";
  if (!pos.length) h += countNote;
  if (hidden) h += state.journey
    ? '<div class="v-note"><span class="v-grow v-sec">This route is not part of the current journey, so it is hidden on the map.</span></div>'
    : `<div class="v-note"><span class="v-grow v-sec">This route is hidden from the map and arrival times.</span><button type="button" class="v-btn v-btn--quiet" data-action="routes:toggle" data-id="${esc(rid)}">Show</button></div>`;
  const help = !n && state.liveLoaded && !(state.buses || []).length ? noBusHelpHTML(state, now, { rid }) : "";
  // closed: hours (and scheduled buses by hour), then the no-bus help, then the stops; open: help, stops, hours
  const svc = renderService(state, rid, now), first = !!svc && routeClosed(state, rid, now);
  if (!first) h += help;
  if (!ids.length) return h + (first ? svc + help : "") + emptyState("No stops listed", "The schedule has no stops for this route.") + (first ? "" : svc) + "</div>";
  if (first) h += svc + help + '<h2 class="r-h r-stops-h" id="r-stops-h">Stops</h2>';
  const busAt = new Map(), railAt = new Map();
  for (const b of pos) {
    if (!busAt.has(b.next)) busAt.set(b.next, []);
    busAt.get(b.next).push(b);
    const host = b.prev === null ? b.next : b.prev;   // marker lives in the row it is leaving
    if (!railAt.has(host)) railAt.set(host, []);
    railAt.get(host).push(b);
  }
  const picked = selectedBus(state), pk = busKey(picked), pname = picked ? busName(picked, numberMap(state)) : "";
  const ptr = !!picked && (state.transitioning || []).map(String).includes(String(picked.vehicle?.id ?? ""));   // a tapped transitioning bus says so
  // a tapped transitioning bus says so (its own times are off: core/seen.js TRANSITION_TIMES)
  const pnote = ptr ? `<span class="r-trans">${esc(TRANSITION_TEXT)}</span>` : esc(`Showing ${pname}'s times`);
  if (picked) h += `<div class="v-note r-busnote" role="status"><span class="v-grow v-sec">${pnote}</span><button type="button" class="v-btn v-btn--quiet" data-action="route:allbuses">Show the next bus at each stop</button></div>`;
  if (pos.length) h += `<ul class="r-buslist" aria-label="Where the buses are">${pos.map((b) => `<li${b.stale ? ' class="is-stale"' : ""}><button type="button" class="r-busbtn${b.key === pk ? " is-picked" : ""}" data-action="route:bus" data-id="${esc(b.key)}" aria-pressed="${b.key === pk}" aria-label="${esc(`${b.text}. ${b.key === pk ? "Showing its times" : "Show its times"}`)}"><span class="r-dot" style="background:${color}" aria-hidden="true"></span><span class="v-grow">${esc(b.text)}</span></button></li>`).join("")}</ul>${countNote}`;
  h += `<ol class="v-tl r-tl" style="--rc:${color}" aria-label="Stops on ${esc(r.long || r.short || "route")}, in travel order">`;
  // a time at every station (core/eta.js): a picked bus's own times only (never another bus's or the timetable's);
  // Scheduled only while the route is scheduled now (a closed route keeps no times)
  const own = picked && state.liveLoaded ? busTimes(state, picked, now, o.ride) : null, sched = !picked && isScheduledNow(state.service, rid, now) === true;
  const kinds = new Set();
  ids.forEach((sid, i) => {
    const row = state.liveLoaded ? stationTime(state, rid, sid, now, { picked, own, sched, ride: o.ride }) : null;
    const tw = timeWords(row, now, stale), name = state.stops?.[sid]?.name || sid;
    if (tw) kinds.add(tw.far ? "far" : row.kind);
    const num = !picked && tw && row.kind !== "sched" ? arrivalBusName(state, row) : "";   // which bus comes next, on a line with several (picked: the note says)
    const here = busAt.get(i) || [];
    const pill = here.map((b) => `<span class="v-tlbus${b.stale ? " is-stale" : ""}${b.key === pk ? " is-picked" : ""}" style="background:${color};color:${fg}">${esc(b.name)} heading here${b.stale ? ` &middot; seen ${esc(ago(b.seen, now))}` : ""}</span>`).join("");
    // one element for screen readers (iOS RouteDetailView): name, its time in words (stationSay), the bus heading here
    const who = picked ? pname : num || "next bus", heading = !!tw && tw.far && !(Number(row.away) > 0);
    const old = here.find((b) => b.stale), label = `${name}, ${stationSay(who, row, tw, picked ? pname : "")}${here.length && !heading ? ", a bus is heading here" : ""}${here.length && old ? `, seen ${ago(old.seen, now)}` : ""}`;
    const sub = [tw ? tw.tag : "", num].filter(Boolean).join(" \u00b7 ");   // "est. · Bus 2" (one middle dot at most, DESIGN.md 1b)
    const cls = !tw ? "" : tw.now ? " is-now" : tw.far ? " is-far" : row.kind === "est" ? " is-est" : row.kind === "sched" ? " is-sched" : "";
    const last = i === ids.length - 1;
    let rail = last && !loop ? "" : `<span class="r-seg" aria-hidden="true">${CHEVRON}</span>`;
    for (const b of railAt.get(i) || []) {
      const top = b.prev === null ? "18%" : last ? `calc(50% + ${Math.round(b.frac * 50)}%)` : `calc(50% + ${Math.round(b.frac * 100)}%)`;
      rail += busMarker(b, color, fg, top, b.key === pk);
    }
    h += `<li class="v-tlstop${here.length ? " has-bus" : ""}${last && loop ? " is-loopend" : ""}">${rail}<button type="button" class="v-tlbtn" data-action="stop:open" data-id="${esc(sid)}" aria-label="${esc(label)}"><span class="v-grow"><span class="v-prim">${esc(name)}</span>${pill}</span><span class="v-tleta${cls}">${esc(tw ? tw.text : "")}${sub ? `<span class="v-tlwho">${esc(sub)}</span>` : ""}</span></button></li>`;
  });
  h += "</ol>";
  if (loop) h += `<p class="v-sec r-loop"><span aria-hidden="true">↻ </span>Loop: continues to ${esc(state.stops?.[ids[0]]?.name || ids[0])}</p>`;
  if (state.liveLoaded) h += `<p class="v-foot">${esc(stationFoot(kinds, stale ? staleNote(level, "Times and bus positions may be off.") : ""))}</p>`;
  return h + (first ? "" : svc) + "</div>";
}

/**
 * The route page's footer: what the times are, one sentence per mark shown (core/eta.js ETA_NOTES). Only live times:
 * "Times are live predictions. Bus positions are approximate."; with est. or Scheduled times: "Unmarked times are live
 * predictions. ..." + "est. = ..." / "Scheduled = ...". A stale feed's note replaces the first sentence.
 * @param {Set<string>} kinds the kinds shown: 'live' | 'est' | 'far' | 'sched'
 * @param {string} [staleText] staleNote(...) when the feed is late or failing
 * @returns {string}
 */
export function stationFoot(kinds, staleText = "") {
  const est = kinds.has("est"), sch = kinds.has("sched"), marked = est || sch || kinds.has("far");
  const first = staleText || (marked ? ETA_NOTES.live : "Times are live predictions. Bus positions are approximate.");
  return [first, est ? ETA_NOTES.est : "", sch ? ETA_NOTES.sched : ""].filter(Boolean).join(" ");
}

registerView("route", {
  title: (state) => state.routes?.[state.routeId]?.long || state.routes?.[state.routeId]?.short || "Route",
  parent: "routes",
  detent: "half",
  tab: "routes",
  meta: (state) => routeStatusText(state, state.routeId),
  replaceSelf: true,   // another line opened from this page (map line or bus tap) takes its place: Back goes to the menu below
  render: (state) => renderRoute(state),
});

// pick a bus in "Where the buses are" (again = back to the next bus at each stop)
registerAction("route:bus", (ds, ev, ctx) => {
  const s = ctx.store.get(), id = ds.id != null ? String(ds.id) : null;
  if (id) ctx.store.set({ busId: s.busId === id ? null : id });
});
registerAction("route:allbuses", (ds, ev, ctx) => ctx.store.set({ busId: null }));

// Schedule by hour: the day tab and Show all times / Hide times (store.freq, never saved; main.js clears it off the page)
registerAction("route:freqday", (ds, ev, ctx) => {
  const s = ctx.store.get(), f = s.freq && s.freq.rid === s.routeId ? s.freq : { rid: s.routeId, open: false };
  if (ds.id) ctx.store.set({ freq: { ...f, tab: String(ds.id) } });
});
registerAction("route:freqopen", (ds, ev, ctx) => {
  const s = ctx.store.get(), f = s.freq && s.freq.rid === s.routeId ? s.freq : { rid: s.routeId, open: false, tab: null };
  ctx.store.set({ freq: { ...f, open: !f.open } });
  // opened: bring the current hour (else the next bus) into view inside the sheet, moving it as little as possible
  if (!f.open) setTimeout(() => {
    const row = document.querySelector("#r-ftimes tr.is-now") || document.querySelector("#r-ftimes .is-next");
    try { if (row) row.scrollIntoView({ block: "nearest", inline: "nearest" }); } catch (e) { /* old browsers */ }
  }, 0);
});

registerAction("route:open", (ds, ev, ctx) => {
  const s = ctx.store.get();
  if (!s.routes?.[ds.id]) return;
  ctx.navigate("route", { routeId: ds.id });
  const pts = (s.shapes?.[ds.id] || []).flat();
  if (pts.length) try { ctx.map?.fitTo?.(pts, { maxZoom: 16 }); } catch (e) { /* map optional */ }
});
registerAction("route:all", (ds, ev, ctx) => ctx.navigate("routes"));
