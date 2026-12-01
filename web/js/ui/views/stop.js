/**
 * @module ui/views/stop
 * Stop detail: Favorite toggle, address line, "Routes at this stop" chips, live arrivals (route chip,
 * route name, Live dot, ETA numeral, "Now"), "Updated Ns ago", and Directions to/from here.
 * Routes and arrivals follow core/visibility.effectiveHidden, so they match what the user set
 * visible (Routes menu, applied custom route, or a journey); hidden ones are counted in a note.
 * Station times (owner 2026-11-20, core/eta.js; stopRows): the arrivals are live Passio times (never its filler), an
 * estimate for each bus of a visible route with no live time here ("~5 min", "est. · Bus 2"; past 10 min "3 stops away",
 * "Not live"), and for a visible route scheduled now that no bus gives a time here, the timetable's next time ("6:01 PM",
 * "Scheduled"). Only Scheduled times: a note says no bus confirms them (call 773.702.8181). A line under the list
 * explains each mark shown (ETA_NOTES).
 * One row per line (owner 2026-11-30: "Stations and clicking on them should show the next arrival time and which bus on
 * the line"): every visible line serving the stop that runs or is scheduled now always gets a row with its next time and
 * its bus ("Live · Bus 2", "est. · Bus 2", "Not live · Bus 2", one bus on the line: its fleet label); later buses fill
 * the list by time; a line that runs or is scheduled but has no time here says why ("Running, no time here yet",
 * "Scheduled now, no live location"), never a blank. A closed line is not listed (its chip above opens its hours).
 * When no bus reports at all, the silent-service message (scheduled routes, end times, 773.702.8181) stays in place
 * of rows without a time.
 */
import { registerView } from "../router.js";
import { registerAction } from "../actions.js";
import { esc } from "../../core/esc.js";
import { nowS, ago, clock } from "../../core/time.js";
import { staleLevel, liveUnknown, runningCount } from "../../core/arrivals.js";
import { effectiveHidden } from "../../core/visibility.js";
import { toggleFav } from "../../core/custom.js";
import { routeChip, arrivalRow, stationEta, stationWhen, emptyState, skeleton, OFFICIAL_PHONE } from "../components.js";
import { hav } from "../../core/geo.js";
import { stopWalkMin } from "./tripinfo.js";
import { silentService, scheduledRoutes, silentText } from "../../core/operating.js";
import { noBusHelpHTML } from "./alerts.js";
import { isStale, nameOf } from "./nearby-cards.js";
import { minsUntil } from "../../core/time.js";
import { pair, svg } from "../icons.js";
import { arrivalBusName } from "../../core/busnum.js";
import { stationTimes, stationList, scheduledAt, timeWords, ETA_NOTES, ETA_WORDS } from "../../core/eta.js";
import { isScheduledNow } from "../../core/schedule.js";

/** Why a line that runs or is scheduled now has no time at this stop (stop page rows; iOS the same words). */
export const STOP_NO_TIME = Object.freeze({ running: "Running, no time here yet", scheduled: "Scheduled now, no live location" });

/**
 * The stop page's rows (owner 2026-11-30; core/eta.js). Every visible line serving the stop gets its next time: its
 * first stationTimes row (a live Passio time, never filler; else the est. of a bus of the line, in minutes or the
 * stops-away words by the per-line rule), else, while the line is scheduled now, the timetable's next time there
 * (scheduledAt, kind 'sched'; none until data/timetable.js has loaded it). Later buses of a line (stationList: an
 * estimate without minutes only for a line with no sooner time) fill the list by time up to `max`; every line's first
 * row always stays. A line that runs or is scheduled now with no time here gets a row of kind 'none' with `status`
 * (STOP_NO_TIME), after the timed rows. A line neither running nor scheduled now is left out.
 * @param {object} state store state
 * @param {string} id stop id
 * @param {number} now unix seconds
 * @param {{ride?:Function, max?:number}} [o] ride: riding minutes between two stops (tests; default data/segments.json);
 *   max: rows at most (default MAX_ARRIVALS; never fewer than one per line)
 * @returns {Array<{rid:string, t:number|null, kind:'live'|'est'|'sched'|'none', bus?:string|null, vehicleId?:string|null, tripId?:string|null, away?:number, status?:string}>}
 */
export function stopRows(state, id, now, o = {}) {
  const hidden = effectiveHidden(state);
  const all = stationTimes(state, id, { hidden, now, ride: o.ride });
  const timed = [], none = [], max = Number(o.max) > 0 ? Number(o.max) : MAX_ARRIVALS;
  for (const rid of new Set((state.stopRoutes?.[id] || []).map(String))) {
    if (hidden.includes(rid)) continue;
    const row = all.find((r) => r.rid === rid);
    if (row) { timed.push(row); continue; }
    const on = isScheduledNow(state.service, rid, now) === true;
    const x = on ? scheduledAt(state, rid, id, now) : null;
    if (x) timed.push({ rid, t: x.t, kind: "sched", bus: null, vehicleId: null, tripId: null });
    else if (runningCount(state, rid) > 0) none.push({ rid, t: null, kind: "none", status: STOP_NO_TIME.running });
    else if (on) none.push({ rid, t: null, kind: "none", status: STOP_NO_TIME.scheduled });
  }
  const more = stationList(all, now).filter((r) => !timed.includes(r) && !hidden.includes(r.rid));   // later buses
  return timed.concat(more.slice(0, Math.max(0, max - timed.length - none.length))).sort((a, b) => a.t - b.t).concat(none);
}

/**
 * A line with no time at this stop: its badge, name and why (STOP_NO_TIME), as a row that opens the line. Trusted HTML.
 * @param {{rid:string, status:string}} a
 * @param {object} state
 * @returns {string}
 */
export function noTimeRow(a, state) {
  const long = state.routes?.[a.rid]?.long || nameOf(state, a.rid);
  return `<button type="button" class="row arr is-notime" data-action="route:open" data-id="${esc(a.rid)}" aria-label="${esc(`Route ${nameOf(state, a.rid)}, ${long}, ${a.status.toLowerCase()}`)}">`
    + `${routeChip(a.rid, state.routes)}<span class="grow"><span class="prim">${esc(long)}</span><span class="sec">${esc(a.status)}</span></span></button>`;
}

/** The next bus at a stop for the collapsed header: the first live or est. time in minutes (never a far est.; Scheduled rows are not in stationTimes). */
function headRow(state, now) {
  return stationTimes(state, state.stopId, { hidden: effectiveHidden(state), now }).find((r) => !(r.kind === "est" && timeWords(r, now)?.far)) || null;
}

/** Only Scheduled times at a stop: no bus confirms them (rider safety, the route page's noLiveNote). */
export const SCHED_ONLY_NOTE = `No bus is sending a live time here, so we can't confirm the scheduled times. Call ${OFFICIAL_PHONE} before you rely on them.`;

/** The collapsed sheet's one-line summary at a stop (owner 2026-10-12: a map tap keeps the sheet collapsed): its next bus. */
/**
 * The collapsed header's trailing slot at a stop (spec 10.6): the next arrival as a route badge and its ETA. Trusted HTML.
 * @param {object} state
 * @param {number} [now]
 * @returns {string}
 */
export function metaStopHTML(state, now = nowS()) {
  const id = state.stopId;
  if (!id || !state.staticLoaded || !state.liveLoaded) return "";
  const a = headRow(state, now);
  if (!a) return "";
  const stale = isStale(state, now), m = minsUntil(a.t, now), num = arrivalBusName(state, a), est = a.kind === "est";   // "Bus 2" (owner 2026-11-06)
  const when = est ? stationWhen(a, now).replace(/^arrives /, "") : m < 1 ? "now" : (stale ? "about " : "in ") + m + " minute" + (m === 1 ? "" : "s");
  const say = `Next bus: ${state.routes?.[a.rid]?.long || nameOf(state, a.rid)}, ${num ? num + ", " : ""}${when}`;
  const mark = est ? `<span class="hm-bus hm-est">${esc(ETA_WORDS.est)}</span>` : stale ? "" : '<span class="dot-live"></span>';   // an estimate never gets the live dot
  return `<span class="hm" role="text" aria-label="${esc(say)}"><span class="hm-row" aria-hidden="true">${routeChip(a.rid, state.routes, { small: true })}${num ? `<span class="hm-bus">${esc(num)}</span>` : ""}${stationEta(a, { stale, now })}${mark}</span></span>`;
}

export function metaStop(state, now = nowS()) {
  const id = state.stopId;
  if (!id || !state.staticLoaded || !state.liveLoaded) return "";
  const a = headRow(state, now);
  if (!a) return "";
  const m = minsUntil(a.t, now), num = arrivalBusName(state, a);
  const t = a.kind === "est" ? `${timeWords(a, now).text} ${ETA_WORDS.est}` : m < 1 ? "Now" : (isStale(state, now) ? "~" : "") + m + " min";
  return nameOf(state, a.rid) + (num ? ", " + num : "") + " · " + t;
}

/** Max rows on the stop screen (every line's next row always stays, even past it). */
export const MAX_ARRIVALS = 10;

/**
 * Freshness footer text.
 * @param {object} state
 * @param {number} now
 * @returns {string} plain text
 */
export function updatedText(state, now) {
  if (!state.lastOk) return state.failed ? "Can't reach the shuttle feed. Retrying." : "Waiting for live data";
  const level = staleLevel(state, now);
  if (level === "err") return "Last live update " + clock(state.lastOk) + ". Retrying.";
  return "Updated " + ago(state.lastOk, now);
}

const STAR = pair("star", 17);

/**
 * Favorite toggle button for a stop (state shown by icon fill AND label/aria-pressed).
 * @param {string} id stop id
 * @param {boolean} on
 * @returns {string}
 */
export function favButton(id, on) {
  const label = on ? "Remove from favorites" : "Add to favorites";
  // a Secondary button with the star (spec 10.11: the outlined pill is retired); "Favorited" with the filled yellow star
  return `<button type="button" class="v-btn v-btn--secondary mr-fav${on ? " is-on" : ""}" data-action="stop:fav" data-id="${esc(id)}" aria-pressed="${on}" aria-label="${label}">${STAR}<span class="mr-favtxt">${on ? "Favorited" : "Favorite"}</span></button>`;
}

/**
 * Render the stop view.
 * @param {object} state store state (stopId selects the stop)
 * @param {number} [now] unix seconds
 * @param {{ride?:Function}} [o] ride: riding minutes between two stops for the est. times (tests; default data/segments.json)
 * @returns {string}
 */
export function renderStop(state, now = nowS(), o = {}) {
  if (!state.staticLoaded) return skeleton(4);
  const id = state.stopId, st = state.stops?.[id];
  if (!st) return emptyState("Stop not found", "This stop is not in the current schedule.") + '<button type="button" class="v-btn v-btn--secondary v-btn--block" data-action="stop:home">Back to Current trip</button>';
  const hidden = effectiveHidden(state);
  const all = [...new Set(state.stopRoutes?.[id] || [])];
  const shown = all.filter((r) => !hidden.includes(r)), hid = all.filter((r) => hidden.includes(r));
  const addr = state.addresses?.[id]?.address;
  const fav = (state.favStops || []).includes(id);
  // place details for a station (spec 10.14): the address and the walk, the routes as badges, then Directions (Primary),
  // From here and Favorite (Secondary) in one row (stacked at accessibility sizes), then the arrivals in a card
  const walk = state.user && Number.isFinite(st.lat) ? `${Math.max(1, Math.round(stopWalkMin(hav(state.user, st))))} min walk` : "";
  const line = [addr || (walk ? "" : "Address not available"), walk].filter(Boolean).join(", ");
  let h = '<div class="v-stop">';
  h += `<div class="v-stophead mr-stophead"><p class="v-sec v-addr">${esc(line)}</p>`;
  h += `<p class="sr" id="mr-rts">Routes at this stop</p>`;
  h += shown.length
    ? `<span class="v-chips v-stopchips" role="list" aria-labelledby="mr-rts">${shown.map((r) => `<span role="listitem"><button type="button" class="v-chipbtn" data-action="route:open" data-id="${esc(r)}" aria-label="Route ${esc(state.routes?.[r]?.long || r)}">${routeChip(r, state.routes)}</button></span>`).join("")}</span>`
    : `<p class="v-sec">${all.length ? "None of your visible routes stop here." : "No routes listed for this stop."}</p>`;
  h += "</div>";
  h += `<div class="v-actions v-stopacts"><button type="button" class="v-btn v-btn--primary" data-action="dir:to-stop" data-id="${esc(id)}" aria-label="Directions to here">${svg("corner-up-right", 17)}Directions</button><button type="button" class="v-btn v-btn--secondary" data-action="dir:from-stop" data-id="${esc(id)}">From here</button>${favButton(id, fav)}</div>`;
  h += '<h3 class="v-h">Arrivals</h3>';
  if (!state.liveLoaded) h += skeleton(3);
  else {
    const arr = stopRows(state, id, now, o);
    const timed = arr.filter((a) => a.kind === "live" || a.kind === "est"), sch = arr.some((a) => a.kind === "sched");
    const running = (state.buses || []).length > 0;
    const card = () => '<div class="v-card v-arrivals">' + arr.map((a) => (a.kind === "none" ? noTimeRow(a, state) : arrivalRow(a, state, { now, action: "route:open" }))).join("") + "</div>";
    const marks = new Set(arr.map((a) => (a.kind === "est" && !timeWords(a, now)?.far ? "est" : a.kind)));
    const notes = [marks.has("est") ? ETA_NOTES.est : "", marks.has("sched") ? ETA_NOTES.sched : ""].filter(Boolean).join(" ");
    // rows when any line has a time, or a Scheduled time, or a bus runs; else (nothing reports) the messages below
    if (!liveUnknown(state, now) && (timed.length || sch || (arr.length && running))) {
      h += card();
      if (!timed.length && sch) h += `<p class="v-sec v-schednote">${esc(SCHED_ONLY_NOTE)}</p>`;
      if (notes) h += `<p class="v-foot v-etanote">${esc(notes)}</p>`;
      if (!timed.length && !running) h += noBusHelpHTML(state, now, { primary: false });
    } else {
      const silent = !running && silentService(state, now);   // empty feed, routes scheduled
      const here = silent ? scheduledRoutes(state, now, { among: shown }) : [];
      h += liveUnknown(state, now) ? emptyState("Live times unavailable", "Can't reach the shuttle feed, so we can't tell when the next bus comes.", { icon: "wifi-off" })   // feed outage != no service
        : here.length ? emptyState("No live times right now", silentText(state, here, now, OFFICIAL_PHONE), { icon: "antenna-off" })
        : emptyState("No upcoming arrivals", running ? "Nothing is predicted at this stop right now." : silent ? "No visible route at this stop is scheduled right now." : "No shuttles are running right now.", { icon: "bus-front" });
      if (liveUnknown(state, now) && arr.some((a) => a.kind !== "none")) h += card() + (sch && !timed.length ? `<p class="v-sec v-schednote">${esc(SCHED_ONLY_NOTE)}</p>` : "") + (notes ? `<p class="v-foot v-etanote">${esc(notes)}</p>` : "");   // feed down: the times it still has
      if (!running) h += noBusHelpHTML(state, now, { primary: false });   // "Directions to here" stays the one primary action
    }
  }
  if (hid.length) {
    const n = `+${hid.length} hidden route${hid.length > 1 ? "s" : ""} also stop${hid.length > 1 ? "" : "s"} here`;
    h += state.journey
      ? `<div class="v-note"><span class="v-grow v-sec">${n} (hidden during your trip).</span></div>`
      : `<div class="v-note"><span class="v-grow v-sec">${n}.</span><button type="button" class="v-btn v-btn--quiet" data-action="stop:unhide" data-id="${esc(id)}" aria-label="Show the hidden routes that stop here">Show</button></div>`;
  }
  const level = staleLevel(state, now);
  h += `<p class="v-foot${level === "err" ? " v-foot--warn" : ""}">${esc(updatedText(state, now))}</p>`;
  return h + "</div>";
}

/**
 * Open a stop: navigate and select it on the map. The map view stays put (only choosing a route moves it).
 * @param {string} id
 * @param {object} ctx
 */
export function openStop(id, ctx) {
  const st = ctx?.store?.get?.().stops?.[id];
  if (!st) return;
  ctx.navigate("stop", { stopId: id });
  try { ctx.map?.setSelectedStop?.({ id, lat: st.lat, lon: st.lon }); } catch (e) { /* map optional */ }
}

registerView("stop", {
  title: (state) => state.stops?.[state.stopId]?.name || "Stop",
  detent: "half",   // = keep the sheet as it is (ui/sheet.js): a map tap leaves it collapsed, the header names the stop
  meta: (state) => metaStop(state),
  metaHTML: (state) => metaStopHTML(state),
  render: (state) => renderStop(state),
  unmount: () => {},
});

registerAction("stop:open", (ds, ev, ctx) => openStop(ds.id, ctx));
registerAction("stop:home", (ds, ev, ctx) => ctx.navigate("nearby"));
registerAction("stop:fav", (ds, ev, ctx) => {
  const s = ctx.store.get();
  if (!s.stops?.[ds.id]) return;
  const patch = toggleFav(s, ds.id);
  ctx.store.set(patch);
  ctx.toast?.(patch.favStops.includes(ds.id) ? "Added to favorites in My Routes" : "Removed from favorites");
});
registerAction("stop:unhide", (ds, ev, ctx) => {
  const s = ctx.store.get(), serve = s.stopRoutes?.[ds.id] || [];
  ctx.store.set({ hiddenRoutes: (s.hiddenRoutes || []).filter((r) => !serve.includes(r)) });
});
