/**
 * @module core/tripprogress
 * Follow a started trip against live data (Current trip tab, Google-Maps-transit style). Pure logic,
 * no DOM. Input: store.journey of kind 'plan' with the compact `legs` summary written by
 * ui/views/journey.js planJourney:
 *   walk {type:'walk', min, toName}
 *   bus  {type:'bus', rid, board:{id,name}, alight:{id,name}, tripId, vehicleId?, boardT, alightT, source?, waitLive?}
 *
 * For every bus leg it finds the stops from the boarding stop to the alighting stop along
 * routeStops (loops wrap), plus up to TRIP.BEFORE stops before the boarding stop while the bus has not
 * reached it, the vehicle to follow and where it is:
 *  - vehicle: the leg's planned trip (tripId, matched in buses directly or via its trip update's
 *    vehicle); else, when the planned boarding time is past, a bus between the two stops (you are
 *    probably on it); else the next OPERATING bus of the route arriving at the boarding stop
 *    (core/arrivals arrivalsFor; store.buses only holds operating buses, core/operating.js); else the
 *    route bus fewest stops before it. If your location is still at the boarding stop after the
 *    followed bus left, it was missed and the next bus is followed instead (missed:true).
 *  - position: the vehicle's stop_id is the stop it is heading to (index i in leg.stops); it is
 *    between i-1 and i, `frac` 0..1 by distance; within TRIP.AT_STOP_M of stop i it is `at` stop i.
 *    i = -1: it is `behind` stops before the first listed stop; i = stops.length: past the last one.
 *  - ETAs: only from that vehicle's live stop_time_update (monotonic along the stops, so a loop that
 *    lists a stop twice is matched in order). No live time = null; planned board/alight times are
 *    returned separately and flagged (live:false), never presented as live.
 * Phases: 'walk-to-stop' | 'waiting' | 'on-bus' | 'arrived' (off the last bus, final walk). Without a
 * live vehicle the phase follows the plan's clock (byTime:true) and your location when known.
 */
import { arrivalsFor, staleLevel } from "./arrivals.js";
import { hav, WALK_M_PER_MIN, WALK_DETOUR } from "./geo.js";
import { routeOrder } from "./notify.js";
import { busKey, busNumber } from "./busnum.js";

/** Tunables (read-only). */
export const TRIP = Object.freeze({
  BEFORE: 3,         // stops listed before the boarding stop while the bus is still coming
  AT_STOP_M: 35,     // a bus this close to the stop it is heading to is at that stop
  AT_USER_M: 60,     // you are at the stop within this distance
  MISSED_M: 120,     // still this close to the boarding stop after the bus left -> missed it
  BUS_STALE_S: 60,   // a vehicle report older than this is labeled with its age
  GRACE_S: 60,       // a planned time counts as passed this long after it is due
  LATE_DONE_S: 900,  // planned trip gone this long after its planned arrival -> that ride is over
  STOP_S: 90,        // rough seconds per stop when the plan has no ride time (only to skip buses you cannot reach)
  MEMO_S: 10,        // tripNow reuses its last result for the same data this many seconds
});

const num = (x) => (typeof x === "number" && isFinite(x) ? x : null);
const okPt = (p) => !!p && isFinite(p.lat) && isFinite(p.lon);
const timeOf = (u) => { const t = Number((u && u.arrival && u.arrival.time) || (u && u.departure && u.departure.time) || 0); return t && isFinite(t) ? t : 0; };
const same = (a, b) => a != null && b != null && String(a) === String(b);
const walkMinM = (m) => (m * WALK_DETOUR) / WALK_M_PER_MIN;

/**
 * Trip update of a trip run by a vehicle. Passio gives SEVERAL vehicles the same trip_id (e.g. five DCC buses on
 * one trip id), each with its own predictions, so with a vehicle the entity with both ids wins; the trip id alone
 * only when it is unambiguous (or no vehicle is known) and names no OTHER vehicle (never one bus's position with
 * another bus's times; iOS Kit TripFollow, 2026-10-11); else the vehicle's own entity.
 */
function tripUpdate(trips, tripId, vehicleId) {
  const T = trips || [], vid = (t) => t && t.vehicle && t.vehicle.id;
  const byTrip = tripId == null ? [] : T.filter((t) => same(t && t.trip && t.trip.trip_id, tripId));
  return (vehicleId != null && byTrip.find((t) => same(vid(t), vehicleId)))
    || (byTrip[0] && (vehicleId == null || (byTrip.length === 1 && vid(byTrip[0]) == null)) && byTrip[0])
    || (vehicleId != null && T.find((t) => same(vid(t), vehicleId))) || null;
}

/**
 * Operating bus running a trip: the planned vehicle when known (a trip id can be shared by several buses),
 * else the bus on that trip id, else the vehicle named in that trip's update.
 */
function busForTrip(S, rid, tripId, vehicleId) {
  const buses = S.buses || [], onRoute = (v) => same(v && v.trip && v.trip.route_id, rid);
  if (vehicleId != null) return buses.find((v) => same(v && v.vehicle && v.vehicle.id, vehicleId) && onRoute(v)) || null;
  if (tripId == null) return null;
  const b = buses.find((v) => same(v && v.trip && v.trip.trip_id, tripId));
  if (b) return b;
  const tu = tripUpdate(S.trips, tripId, null);
  const vid = tu && tu.vehicle && tu.vehicle.id;
  return vid == null ? null : buses.find((v) => same(v && v.vehicle && v.vehicle.id, vid) && onRoute(v)) || null;
}

/** Route-order indexes from board to alight (forward, loops wrap; shortest), or null. */
function legWindow(list, boardId, alightId) {
  const { order, loop } = routeOrder(list);
  const n = order.length;
  let best = null;
  order.forEach((id, i) => {
    if (id !== boardId) return;
    for (let s = 1; s < (loop ? n : n - i); s++) {
      if (order[loop ? (i + s) % n : i + s] === alightId) { if (!best || s < best.len) best = { b: i, len: s }; break; }
    }
  });
  if (!best) return null;
  const path = [];
  for (let s = 0; s <= best.len; s++) path.push(loop ? (best.b + s) % n : best.b + s);
  const before = [], used = new Set(path);
  for (let k = path[0], c = 0; c < TRIP.BEFORE; c++) {
    k = loop ? (k - 1 + n) % n : k - 1;
    if (k < 0 || used.has(k)) break;
    used.add(k); before.unshift(k);
  }
  return { order, loop, n, path, before };
}

/**
 * Where a bus is relative to a window of route-order indexes. preferBehind: the bus is known to be
 * coming to the boarding stop, so on a loop a next stop after the boarding stop means the previous lap.
 * @returns {{idx:number, behind?:number, beyond?:number}|null} idx into w, -1 behind it, w.length past it
 */
function locate(W, w, nextId, preferBehind) {
  const p = w.findIndex((k) => W.order[k] === nextId);
  if (p >= 0 && !(preferBehind && W.loop && p > W.before.length)) return { idx: p };
  let toFirst = Infinity, fromLast = Infinity;
  W.order.forEach((id, k) => {
    if (id !== nextId) return;
    const b = W.loop ? (w[0] - k + W.n) % W.n : w[0] - k;
    const a = W.loop ? (k - w[w.length - 1] + W.n) % W.n : k - w[w.length - 1];
    if (b > 0) toFirst = Math.min(toFirst, b);
    if (a > 0) fromLast = Math.min(fromLast, a);
  });
  if (toFirst === Infinity && fromLast === Infinity) return null;
  if (toFirst < Infinity && (preferBehind || toFirst <= fromLast)) return { idx: -1, behind: toFirst };
  return { idx: w.length, beyond: fromLast };
}

/**
 * Vehicle record for a bus along the window w (null when it is not on this route). tuFor: the trip update
 * whose predictions to use (the trip you will ride; a vehicle can still be finishing an earlier trip),
 * default the vehicle's current trip. The position always comes from the vehicle's current trip.
 */
function vehicleAt(S, W, w, bus, how, now, preferBehind, tuFor) {
  const cur = tripUpdate(S.trips, bus.trip && bus.trip.trip_id, bus.vehicle && bus.vehicle.id), tu = tuFor || cur;
  let nextId = bus.stop_id != null ? String(bus.stop_id) : null;
  if (!nextId || !W.order.includes(nextId)) {
    const up = (((cur || tu) && (cur || tu).stop_time_update) || []).filter((u) => timeOf(u) > now - 30).sort((a, b) => timeOf(a) - timeOf(b))[0];
    nextId = up && up.stop_id != null ? String(up.stop_id) : null;
  }
  const loc = nextId ? locate(W, w, nextId, preferBehind) : null;
  if (!loc) return null;
  const stops = S.stops || {}, here = { lat: Number(bus.position && bus.position.latitude), lon: Number(bus.position && bus.position.longitude) };
  const k = loc.idx >= 0 && loc.idx < w.length ? w[loc.idx] : W.order.indexOf(nextId);
  const pk = W.loop ? (k - 1 + W.n) % W.n : k - 1, prevId = pk >= 0 ? W.order[pk] : null;
  let frac = 0.5, at = false;
  const ns = stops[nextId], ps = prevId != null ? stops[prevId] : null;
  if (okPt(here) && okPt(ns)) {
    const dn = hav(here, ns);
    at = dn <= TRIP.AT_STOP_M;
    if (okPt(ps)) { const dp = hav(ps, here); if (dp + dn > 0) frac = Math.min(0.9, Math.max(0.1, dp / (dp + dn))); }
  }
  const seen = Number(bus.timestamp) || 0;
  return {
    id: bus.vehicle && bus.vehicle.id != null ? String(bus.vehicle.id) : null,
    label: String((bus.vehicle && (bus.vehicle.label ?? bus.vehicle.id)) ?? ""),
    num: busNumber(S, bus.trip && bus.trip.route_id, busKey(bus)),   // "Bus 2" on its map badge (core/busnum.js; 0 = one bus on the line)
    tripId: bus.trip && bus.trip.trip_id != null ? String(bus.trip.trip_id) : null,
    how, idx: loc.idx, behind: loc.behind || 0, beyond: loc.beyond || 0, frac, at,
    pos: loc.idx < 0 ? -1 : loc.idx >= w.length ? w.length : at ? loc.idx : loc.idx - 1 + frac,
    nextId, nextName: (ns && ns.name) || nextId, prevId: prevId != null ? String(prevId) : null, prevName: (ps && ps.name) || prevId || null,
    lat: okPt(here) ? here.lat : null, lon: okPt(here) ? here.lon : null,
    seen, stale: !!seen && now - seen > TRIP.BUS_STALE_S, tu,
  };
}

/**
 * Every live stop time of the followed bus. Passio splits one bus's predictions over several trip updates: the trip it
 * is on (often only 1 to 4 stops left) and its next trip (2026-10-20: bus 4326 had 1 stop ahead on trip 501595 and 6 on
 * 501597), so a ride across the end of a trip (a loop's start) had no time for the stops after it. Merged: the given
 * update plus every update that names the same VEHICLE on this route (never another bus's times: several buses can
 * share one trip id), matched in time order by etasAlong. iOS: Kit TripFollow.vehicleTimes.
 */
function vehicleTimes(trips, tu, vid, rid) {
  if (vid == null) return tu;
  const own = (trips || []).filter((t) => t && t !== tu && t.vehicle && same(t.vehicle.id, vid)
    && !(t.trip && t.trip.route_id != null && !same(t.trip.route_id, rid)));
  if (!own.length) return tu;
  return { merged: true, stop_time_update: [...((tu && tu.stop_time_update) || []), ...own.flatMap((t) => t.stop_time_update || [])] };
}

/**
 * A bus's live times along stop ids in travel order: the largest set of its entries that keeps both the stops' order and
 * time order (a longest common subsequence of the ids and the entries sorted by time). So an entry out of travel order (a
 * trip's first stop the bus already left, a stop of its next lap: Passio lists both) never pushes the others out, as
 * taking the first match in turn did (2026-11-20: bus 4318's next-lap time at its very next stop dropped its six real
 * times). Among equally large sets the one with the least total `cost` wins (core/eta.js: how far each time is from the
 * timetable's ride), then the earliest entries (an early time errs on the safe side). Same rule as the iOS Kit
 * TripFollow.matchTimes.
 * @param {string[]} ids stop ids in travel order
 * @param {Array<{id:string, t:number}>} ups live entries (any order; sorted by time here)
 * @param {{from?:number, may?:(k:number, u:object)=>boolean, cost?:(k:number, u:object)=>number}} [opts]
 *   from: the first index of ids that can get a time; may: may entry u time ids[k] (default: any with the same id);
 *   cost: of entry u timing ids[k] (default 0)
 * @returns {Array<number|null>} a time per ids entry, null where none
 */
export function matchTimes(ids, ups, { from = 0, may, cost } = {}) {
  const n = ids.length, U = [...(ups || [])].sort((a, b) => a.t - b.t), m = U.length, out = ids.map(() => null), f = Math.max(0, from);
  if (!m || f >= n) return out;
  const fits = (k, q) => ids[k] === U[q].id && (typeof may !== "function" || may(k, U[q]));
  const price = (k, q) => { const c = typeof cost === "function" ? Number(cost(k, U[q])) : 0; return isFinite(c) && c > 0 ? c : 0; };
  // N[k*W+q], C[k*W+q]: most matches in ids[k..] and U[q..], and the least cost of such a set
  const W = m + 1, N = new Array((n + 1) * W).fill(0), C = new Array((n + 1) * W).fill(0);
  const better = (n1, c1, n2, c2) => n1 > n2 || (n1 === n2 && c1 < c2 - 1e-9);
  const take = (k, q) => [1 + N[(k + 1) * W + q + 1], price(k, q) + C[(k + 1) * W + q + 1]];
  for (let k = n - 1; k >= f; k--) for (let q = m - 1; q >= 0; q--) {
    const a = (k + 1) * W + q, b = k * W + q + 1;
    let bn = N[a], bc = C[a];
    if (better(N[b], C[b], bn, bc)) { bn = N[b]; bc = C[b]; }
    if (fits(k, q)) { const [tn, tc] = take(k, q); if (!better(bn, bc, tn, tc)) { bn = tn; bc = tc; } }
    N[k * W + q] = bn; C[k * W + q] = bc;
  }
  for (let k = f, q = 0; k < n && q < m && N[k * W + q] > 0;) {
    const here = k * W + q, a = (k + 1) * W + q;
    if (fits(k, q)) { const [tn, tc] = take(k, q); if (!better(N[here], C[here], tn, tc)) { out[k] = U[q].t; k++; q++; continue; } }
    if (!better(N[here], C[here], N[a], C[a])) k++;   // keep the earlier entry for a later stop
    else q++;
  }
  return out;
}

/** Live ETAs of a trip update along stop ids (matchTimes; Passio's filler entries are not times; null where none). */
function etasAlong(tu, ids, from, now) {
  const ups = ((tu && tu.stop_time_update) || []).filter((u) => u && !u.filler).map((u) => ({ id: String(u.stop_id), t: timeOf(u) }))
    .filter((u) => u.t && u.t > now - 30);
  return matchTimes(ids, ups, { from });
}

/** Distance (m) from the user to a stop, or null. */
function userTo(S, id) {
  const s = S.stops && S.stops[id];
  return okPt(S.user) && okPt(s) ? hav(S.user, s) : null;
}

/**
 * Evaluate one bus leg.
 * @param {object} l journey bus leg
 * @param {object} S state
 * @param {number} now
 * @param {{active:boolean, prevWalk:object|null, walkStart:number|null, readyT:number}} ctx
 */
function evalBus(l, S, now, ctx) {
  const rid = String(l.rid), bId = String(l.board && l.board.id), aId = String(l.alight && l.alight.id);
  const nameOf = (id) => (S.stops && S.stops[id] && S.stops[id].name) || (id === bId ? l.board.name : id === aId ? l.alight.name : null) || id;
  const W = legWindow(S.routeStops && S.routeStops[rid], bId, aId);
  const pB = num(l.boardT), pA = num(l.alightT), rideS = pB != null && pA != null && pA > pB ? pA - pB : null;
  const nearBoard = userTo(S, bId);
  const out = { type: "bus", rid, board: { id: bId, name: nameOf(bId) }, alight: { id: aId, name: nameOf(aId) }, planTripId: l.tripId != null ? String(l.tripId) : null,
    source: l.source || null, state: "upcoming", phase: "upcoming", vehicle: null, stops: [], boardIdx: 0, alightIdx: 1, stopsAway: null, stopsLeft: null,
    boardEta: null, boardLive: false, alightEta: null, alightLive: false, rideMin: rideS != null ? rideS / 60 : null, live: false, byTime: false, missed: false,
    canCatch: null, slackMin: null, walkMin: null, doneT: null };
  const ids = W ? [...W.before, ...W.path].map((k) => W.order[k]) : [bId, aId];
  let bpos = W ? W.before.length : 0, apos = ids.length - 1;
  const w = W ? [...W.before, ...W.path] : null;

  // vehicle choice
  let V = null;
  const place = (bus, how, behind, tu) => (W && bus && bus.position ? vehicleAt(S, W, w, bus, how, now, behind, tu) : null);
  const routeBuses = (S.buses || []).filter((b) => same(b && b.trip && b.trip.route_id, rid));
  // Still walking to the boarding stop: a "next" bus that passes it before you can get there is not your
  // bus (it would say "1 stop away" while you are 15 min out). reachT = when you get there (estimate).
  const walking = ctx.active && !!ctx.prevWalk && !(nearBoard != null && nearBoard <= TRIP.AT_USER_M)
    && !(nearBoard == null && ctx.walkStart != null && now >= ctx.walkStart + (Number(ctx.prevWalk.min) || 0) * 60);
  const reachT = !walking ? now : now + 60 * (nearBoard != null ? walkMinM(nearBoard)
    : ctx.walkStart != null ? Math.max(0, (ctx.walkStart - now) / 60 + (Number(ctx.prevWalk.min) || 0)) : Number(ctx.prevWalk.min) || 0);
  // seconds per stop, only to judge whether a bus WITHOUT a prediction gets there first (never displayed)
  const perStopS = rideS != null && W ? rideS / Math.max(1, W.path.length - 1) : TRIP.STOP_S;
  const approaching = (skip) => {
    const minT = ctx.active ? Math.max(now - 30, reachT - TRIP.GRACE_S) : ctx.readyT - 15;
    for (const a of arrivalsFor(S, bId, { routeId: rid, nowS: now })) {
      if (a.t < minT) continue;
      const b = busForTrip(S, rid, a.tripId, a.vehicleId);
      if (!b || (skip && same(b.vehicle && b.vehicle.id, skip))) continue;
      const v = place(b, "next", true, tripUpdate(S.trips, a.tripId, a.vehicleId));   // that arrival's trip (may be the vehicle's next one)
      if (v && v.idx <= bpos) return v;
    }
    let best = null;
    for (const b of routeBuses) {
      if (skip && same(b.vehicle && b.vehicle.id, skip)) continue;
      const v = place(b, "next", true);
      if (!v || v.idx > bpos) continue;
      const away = v.idx < 0 ? v.behind + bpos : bpos - v.idx;
      if (walking && now + away * perStopS < reachT - TRIP.GRACE_S) continue;   // gone before you get there
      if (!best || away < best.away) best = { v, away };
    }
    return best ? best.v : null;
  };
  const stillAtBoard = nearBoard != null && nearBoard <= TRIP.MISSED_M;
  const nearAlight = userTo(S, aId);
  const planned = busForTrip(S, rid, l.tripId, l.vehicleId);
  if (planned) {
    // The vehicle may still be finishing an EARLIER trip (your trip is its next one, found via the trip
    // update's vehicle): then it has not started your trip yet, so it is coming (never "past your stop"),
    // and the predictions are those of YOUR trip, not of the one it is on now.
    const onPlanned = same(planned.trip && planned.trip.trip_id, l.tripId);
    const tu = tripUpdate(S.trips, l.tripId, l.vehicleId != null ? l.vehicleId : onPlanned && planned.vehicle ? planned.vehicle.id : null);
    // coming to the boarding stop = your trip still predicts it there and you are not past the planned boarding
    const boardAhead = !!tu && (tu.stop_time_update || []).some((u) => String(u.stop_id) === bId && timeOf(u) > now - 30);
    const pastBoard = ctx.active && pB != null && now > pB + TRIP.GRACE_S && !stillAtBoard;
    // On another trip id it is still finishing an EARLIER trip only while yours is ahead of it (the feed lists your
    // trip with your stop to come, or the boarding time has not passed). Past the boarding time with your trip gone
    // from the feed, it changed trip ids with you aboard (loops roll the id at the start stop): never its previous
    // lap ("Bus 9 is 5 stops away"). Same rule as the iOS Kit TripFollow (2026-10-11).
    const tuPlanned = !!tu && same(tu.trip && tu.trip.trip_id, l.tripId);
    const coming = onPlanned ? boardAhead : (tuPlanned && boardAhead) || !pastBoard;
    V = place(planned, "trip", coming && (!onPlanned || !pastBoard), tu);
    if (V && !onPlanned && V.idx > bpos) V = null;   // line route: where it is on its earlier trip says nothing about yours
  }
  // the planned trip is gone: long past its planned arrival, or you are at the alighting stop -> leg done
  const lateDone = ctx.active && !stillAtBoard && ((nearAlight != null && nearAlight <= TRIP.AT_USER_M)
    || (pA != null && now > pA + TRIP.LATE_DONE_S && !(V && V.idx > bpos)));
  if (!V && !lateDone && ctx.active && pB != null && now > pB + TRIP.GRACE_S && !stillAtBoard) {
    let best = null;
    for (const b of routeBuses) {
      const v = place(b, "onboard", false);
      if (v && v.idx > bpos && v.idx <= apos && (!best || v.idx < best.idx)) best = v;
    }
    V = best;
  }
  if (!V && !lateDone) V = approaching(null);
  const sb = S.stops && S.stops[bId];
  if (V && ctx.active && V.idx > bpos && stillAtBoard && !(V.lat != null && okPt(sb) && hav(V, sb) < TRIP.MISSED_M + 130)) {
    out.missed = true;
    V = approaching(V.id);
  }

  // phase
  const atStop = () => {
    if (!ctx.prevWalk) return true;
    if (nearBoard != null) return nearBoard <= TRIP.AT_USER_M;
    return ctx.walkStart != null && now >= ctx.walkStart + (Number(ctx.prevWalk.min) || 0) * 60;
  };
  let onBus = false, done = false;
  if (lateDone && !(V && V.idx > bpos && V.idx <= apos)) { done = true; out.byTime = !V; V = null; }
  else if (V) {
    if (V.idx > apos) done = !out.missed;
    else if (V.idx > bpos) onBus = true;
  } else if (ctx.active && pB != null && !stillAtBoard) {
    out.byTime = true;
    if (now >= (pA != null ? pA : pB + 600) + TRIP.GRACE_S) done = true;
    else if (now >= pB + TRIP.GRACE_S) onBus = true;
  }
  if (!ctx.active) { out.state = "upcoming"; out.phase = "upcoming"; done = false; onBus = false; }
  else if (done) { out.state = "done"; out.phase = "done"; }
  else { out.state = "active"; out.phase = onBus ? "on-bus" : atStop() ? "waiting" : "walk-to-stop"; }

  // stops before the boarding stop only while a live bus is still coming to it on the active leg
  let list = ids, from = 0;
  if (W && (onBus || done || !ctx.active || !V) && bpos > 0) {
    list = ids.slice(bpos); from = bpos; apos -= bpos; bpos = 0;
    if (V) {
      if (V.idx < 0) V.behind += from; else if (V.idx < from) V.behind = from - V.idx;
      V.idx = V.idx < from ? -1 : V.idx - from;
      V.pos = V.idx < 0 ? -1 : V.pos - from;
    }
  }
  // live ETAs from the followed bus (all of its trip updates on this route, vehicleTimes). A bus `behind` stops before the
  // list (on a loop: its previous lap) is matched over those stops too, then they are dropped, so its times there are
  // never taken for the list's own stops (matchTimes alone took a loop's previous-lap times at B1..B3 for the leg's
  // B1..B3 while you wait at B0 for the bus to come round: no boarding time, and the previous lap's B3 time shown as a
  // live alighting time; Kit TripFollowTests.testBoardingAtTheLoopStart, ported 2026-11-30)
  const lead = [];
  if (W && V && V.idx < 0 && V.behind > 0 && from < w.length && W.n > 0) {
    const k0 = w[from];
    for (let j = V.behind; j >= 1; j--) {
      const k = W.loop ? (((k0 - j) % W.n) + W.n) % W.n : k0 - j;
      if (k >= 0 && k < W.n) lead.push(W.order[k]);
    }
  }
  const etas = V && V.tu ? etasAlong(vehicleTimes(S.trips, V.tu, V.id, rid), lead.concat(list), lead.length ? 0 : V.idx, now).slice(lead.length) : list.map(() => null);
  out.stops = list.map((id, k) => {
    let st = "upcoming";
    if (done) st = "passed";
    else if (V && V.idx >= list.length) st = "passed";
    else if (V && V.idx >= 0) st = k < V.idx ? "passed" : k === V.idx ? (V.at ? "current" : "next") : "upcoming";
    else if (!V && onBus && k <= bpos) st = "passed";
    return { id, name: nameOf(id), role: k === bpos ? "board" : k === apos ? "alight" : k < bpos ? "before" : "ride", state: st, eta: st === "passed" ? null : etas[k] };
  });
  out.boardIdx = bpos; out.alightIdx = apos;
  if (V) {
    const { tu, ...pub } = V;
    out.vehicle = pub;
    if (V.idx <= bpos) out.stopsAway = V.idx < 0 ? V.behind + bpos : bpos - V.idx;
    else if (V.idx <= apos) out.stopsLeft = V.at && V.idx === apos ? 0 : apos - V.idx + 1;
  }
  // board / alight times: live from the followed bus, else the plan (flagged)
  const be = out.stops[bpos] && out.stops[bpos].eta, ae = out.stops[apos] && out.stops[apos].eta;
  if (be) { out.boardEta = be; out.boardLive = true; }
  else if (!onBus && !done && !V && pB != null && pB > Math.max(now, ctx.active ? 0 : ctx.readyT) - TRIP.GRACE_S) out.boardEta = pB;
  else if (!onBus && !done && !ctx.active && !V) out.boardEta = Math.max(ctx.readyT, pB || 0);
  if (ae) { out.alightEta = ae; out.alightLive = true; }
  else if (out.boardEta != null && rideS != null) out.alightEta = out.boardEta + rideS;
  else if (pA != null && !done) out.alightEta = Math.max(pA, now);
  else if (done && pA != null) out.alightEta = Math.min(pA, now);
  out.live = !!V || out.boardLive || out.alightLive;
  if (done) out.doneT = out.alightEta != null ? Math.min(out.alightEta, now) : now;

  // walking to the stop: live walking time from your location, leave slack against the bus time
  if (out.phase === "walk-to-stop" && ctx.prevWalk) {
    out.walkMin = nearBoard != null ? walkMinM(nearBoard) : Number(ctx.prevWalk.min) || 0;
    if (out.boardEta != null) { out.slackMin = (out.boardEta - now) / 60 - out.walkMin; out.canCatch = out.slackMin >= 0; }
  }
  return out;
}

/**
 * Minutes to every stop of a bus leg (the Current trip timeline shows them right of each station name, owner
 * 2026-10-20). Passio's live time where it has one; else an ESTIMATE (est:true) from the times around the stop and the
 * scheduled ride time between stops, `ride(fromId, toId)` -> minutes or null (core/predict.js rideMinutes on
 * data/segments.json); without it the trip plan's average per stop. In order: a stop between two live times is scaled
 * between them; after the last live time it adds the ride from there; before the first, it counts back from it; with
 * no live time at all, from where the bus is now (also while it is still before the first listed stop: from its next
 * stop along the route, 2026-10-20, Central to Vue53 with no Passio predictions at all); with no live bus, from the
 * plan's boarding time. Never earlier than
 * now or than the stop before it. Passed stops: null.
 * @param {object} leg a bus leg of tripProgress (stops, boardIdx, alightIdx, vehicle, boardEta, boardLive, rideMin)
 * @param {number} now unix seconds
 * @param {(fromId:string, toId:string)=>number|null} [ride] scheduled riding minutes between two stops of the route
 * @returns {Array<{t:number, est:boolean, src:'live'|'schedule'|'plan'}|null>} one per leg.stops entry
 */
export function stopTimes(leg, now, ride) {
  const S = (leg && leg.stops) || [], out = S.map(() => null);
  if (!S.length) return out;
  const span = Math.max(1, (Number(leg.alightIdx) || 0) - (Number(leg.boardIdx) || 0));
  const perStop = Number(leg.rideMin) > 0 ? Number(leg.rideMin) / span : null;   // plan minutes per stop
  let src = "plan";
  // scheduled minutes between two stop ids `steps` stops apart, else the plan's minutes per stop
  const rideIds = (fromId, toId, steps) => {
    if (fromId == null || toId == null) return null;
    if (String(fromId) === String(toId)) return 0;
    const x = typeof ride === "function" ? ride(String(fromId), String(toId)) : null;
    const r = x == null || x === "" ? NaN : Number(x);   // null = no schedule data (Number(null) would be 0 min)
    if (isFinite(r) && r >= 0) { src = "schedule"; return r; }
    return perStop != null && steps > 0 ? perStop * steps : null;
  };
  // minutes along the listed stops, added segment by segment (a loop listed past the bus's own position is driven a
  // full lap: a direct "from -> to" ride would take the short way round)
  const C = [0], fromSched = [false];
  for (let q = 1; q < S.length; q++) {
    src = "plan";
    const r = C[q - 1] == null ? null : rideIds(S[q - 1].id, S[q].id, 1);
    C.push(r == null ? null : C[q - 1] + r);
    fromSched.push(src === "schedule");
  }
  const mins = (a, b) => {
    if (a > b || C[a] == null || C[b] == null) return null;
    for (let q = a + 1; q <= b; q++) if (fromSched[q]) src = "schedule";
    return C[b] - C[a];
  };
  const live = S.map((s) => (s.state !== "passed" && num(s.eta) ? s.eta : null));
  const v = leg.vehicle;
  const part = () => (num(v.frac) != null ? v.frac : 0.5);
  // minutes from where the bus is now to stop k (null when it is not placed before k)
  const fromBus = (k) => {
    if (!v || num(v.idx) == null) return null;
    if (v.idx >= 0 && v.idx <= k && v.idx < S.length) {
      const r = mins(v.idx, k);
      const lead = v.at ? 0 : v.idx > 0 ? mins(v.idx - 1, v.idx) : rideIds(v.prevId, S[0].id, 1);
      return r == null || (lead == null && r === 0) ? null : (lead != null ? lead * (1 - part()) : 0) + r;   // its next stop needs the ride to it
    }
    if (v.idx < 0 && v.nextId != null) {
      // still before the first listed stop (v.behind stops): from its next stop to the first one, then along the list
      const toFirst = rideIds(v.nextId, S[0].id, Number(v.behind) || 1), along = mins(0, k);
      const r = toFirst == null || along == null ? null : toFirst + along;
      const lead = v.at ? 0 : rideIds(v.prevId, v.nextId, 1);
      return r == null ? null : (lead != null ? lead * (1 - part()) : 0) + r;
    }
    return null;
  };
  let floor = now;
  for (let k = 0; k < S.length; k++) {
    if (S[k].state === "passed") continue;
    if (live[k] != null) { out[k] = { t: Math.max(live[k], now), est: false, src: "live" }; floor = Math.max(floor, live[k]); continue; }
    src = "plan";
    let j = -1, m = -1;
    for (let q = k - 1; q >= 0; q--) if (live[q] != null) { j = q; break; }
    for (let q = k + 1; q < S.length; q++) if (live[q] != null) { m = q; break; }
    let t = null;
    if (j >= 0) {
      const r = mins(j, k);
      if (r != null) {
        t = live[j] + r * 60;
        const rm = m >= 0 ? mins(j, m) : null;
        if (rm != null && rm > 0 && live[m] > live[j]) t = live[j] + (live[m] - live[j]) * (r / rm);
      }
    } else if (m >= 0) {
      const r = mins(k, m);
      if (r != null) t = live[m] - r * 60;
      // the bus is placed before this stop (2026-11-20: with Passio's filler skipped the first live time is often many
      // stops ahead, and counting back from it put the nearer stops at "now"): scaled between where the bus is now and
      // that live time by the scheduled ride
      const b = live[m] > now ? fromBus(k) : null, bm = b != null ? fromBus(m) : null;
      if (b != null && bm != null && bm > 0) t = now + (live[m] - now) * Math.min(1, b / bm);
    } else if (fromBus(k) != null) {
      t = now + fromBus(k) * 60;
    } else if (!v && num(leg.boardEta) != null && !leg.boardLive && k >= (Number(leg.boardIdx) || 0)) {
      const r = mins(Number(leg.boardIdx) || 0, k);
      if (r != null) t = leg.boardEta + r * 60;
    }
    if (t == null || !isFinite(t)) continue;
    t = Math.max(t, floor, now);
    floor = t;
    out[k] = { t, est: true, src };
  }
  return out;
}

/**
 * Progress of a started trip.
 * @param {{kind:'plan', label?:string, to?:string, t0?:number, legs?:Array<object>}|null} journey store.journey
 * @param {object} state store state (stops, routeStops, buses, trips, user, lastOk, failed, feedTs)
 * @param {number} nowS unix seconds
 * @returns {null|{to:string, label:string, phase:'walk-to-stop'|'waiting'|'on-bus'|'arrived', active:number,
 *   arriveT:number|null, arriveLive:boolean, live:boolean, stale:''|'late'|'old'|'err', legs:Array<object>}}
 *   legs[i] walk: {type:'walk', min, minNow, toName, final, state:'done'|'active'|'upcoming'}
 *   legs[i] bus: {type:'bus', rid, board, alight, state:'done'|'active'|'upcoming', phase:'walk-to-stop'|'waiting'|'on-bus'|'done'|'upcoming',
 *     stops:[{id, name, role:'before'|'board'|'ride'|'alight', state:'passed'|'current'|'next'|'upcoming', eta:unixS|null}],
 *     boardIdx, alightIdx, vehicle:{id, label, num, tripId, how:'trip'|'onboard'|'next', idx, behind, beyond, frac, at, pos, nextId, nextName, prevName, seen, stale}|null,
 *     stopsAway, stopsLeft, boardEta, boardLive, alightEta, alightLive, rideMin, live, byTime, missed, canCatch, slackMin, walkMin, planTripId, source}
 *   null when the journey is not a plan with at least one bus leg.
 */
export function tripProgress(journey, state, nowS) {
  const now = num(nowS) != null ? nowS : Date.now() / 1000;
  const J = journey;
  if (!J || J.kind !== "plan" || !Array.isArray(J.legs) || !J.legs.some((l) => l && l.type === "bus" && l.board && l.alight)) return null;
  const S = state || {};
  const src = J.legs.filter((l) => l && (l.type === "walk" || (l.type === "bus" && l.board && l.alight)));
  const legs = [];
  let allDone = true, readyT = now, walkStart = num(J.t0), active = -1;
  src.forEach((l, i) => {
    if (l.type === "walk") { legs.push({ type: "walk", min: Number(l.min) || 0, minNow: null, toName: l.toName || null, final: i === src.length - 1, state: "upcoming" }); return; }
    const prevWalk = src[i - 1] && src[i - 1].type === "walk" ? src[i - 1] : null;
    if (!allDone) readyT += (prevWalk ? Number(prevWalk.min) || 0 : 0) * 60;
    const r = evalBus(l, S, now, { active: allDone, prevWalk, walkStart, readyT });
    legs.push(r);
    if (r.state === "done") { walkStart = r.doneT; readyT = Math.max(now, r.doneT); return; }
    if (allDone) active = legs.length - 1;
    allDone = false;
    readyT = r.alightEta != null ? r.alightEta : r.boardEta != null ? r.boardEta + (r.rideMin || 0) * 60 : readyT;
  });
  // walk legs follow the bus legs around them
  legs.forEach((l, i) => {
    if (l.type !== "walk") return;
    const next = legs[i + 1];
    if (l.final) {
      if (!l.toName) l.toName = J.to || (J.label || "").replace(/^To /, "") || "destination";
      l.state = allDone ? "active" : "upcoming";
    } else if (next && next.type === "bus") {
      if (!l.toName) l.toName = next.board.name;
      l.state = next.phase === "walk-to-stop" ? "active" : next.state === "upcoming" ? "upcoming" : "done";
      if (next.phase === "walk-to-stop") l.minNow = next.walkMin;
    }
  });
  if (allDone) active = legs.length - 1;
  const cur = legs[active] || null;
  const phase = allDone ? "arrived" : cur.phase;
  const buses = legs.filter((l) => l.type === "bus"), lastBus = buses[buses.length - 1];
  const fin = legs[legs.length - 1] && legs[legs.length - 1].type === "walk" ? legs[legs.length - 1] : null;
  let arriveT = allDone ? (lastBus.doneT != null ? lastBus.doneT : now) : lastBus.alightEta;
  if (arriveT != null && fin) arriveT += fin.min * 60;
  if (arriveT != null && allDone) arriveT = Math.max(arriveT, now);
  return {
    to: J.to || (J.label || "").replace(/^To /, "") || (fin && fin.toName) || "destination",
    label: J.label || "", phase, active, arriveT, arriveLive: !allDone && !!lastBus.alightLive,
    live: !!(cur && cur.type === "bus" ? cur.live : lastBus.live), stale: staleLevel(S, now), legs,
  };
}

/**
 * Walking minutes left to a point: from your location when both are known (straight line x detour, like the planner),
 * else the plan's minutes.
 * @param {object} state store state (user)
 * @param {{lat:number, lon:number}|null|undefined} dest
 * @param {number} planMin the plan's walking minutes
 * @returns {number}
 */
export function walkLeft(state, dest, planMin) {
  const u = state && state.user;
  return okPt(u) && okPt(dest) ? walkMinM(hav(u, dest)) : Math.max(0, Number(planMin) || 0);
}

/**
 * A started trip with no bus (Directions' walk option, owner 2026-10-30): where to, walking minutes left and the
 * estimated arrival; null for any other journey. Pure.
 * @param {object|null} journey store.journey
 * @param {object} state store state (user)
 * @param {number} nowS unix seconds
 * @returns {{to:string, min:number, minNow:number, arriveT:number}|null}
 */
export function walkTrip(journey, state, nowS) {
  const J = journey, now = num(nowS) != null ? nowS : Date.now() / 1000;
  if (!J || J.kind !== "plan" || !Array.isArray(J.legs)) return null;
  const legs = J.legs.filter(Boolean);
  if (!legs.length || legs.some((l) => l.type === "bus") || !legs.some((l) => l.type === "walk")) return null;
  const min = legs.reduce((sum, l) => sum + (l.type === "walk" ? Number(l.min) || 0 : 0), 0);
  const minNow = walkLeft(state, J.dest, min);
  return { to: J.to || (J.label || "").replace(/^To /, "") || "destination", min, minNow, arriveT: now + minNow * 60 };
}

let memo = null;
/**
 * tripProgress(state.journey, state, now) evaluated ONCE per data change: the Current trip card and timeline,
 * the map's You marker (ui/tripmap.js) and the trip alerts (ui/notifier.js) all call this, so in the same tick
 * they read the same object and can never disagree on a stop count. Reused while the journey, buses, trips,
 * location, static data and feed fields are the same objects and `now` is within TRIP.MEMO_S of the last call.
 * @param {object} state store state
 * @param {number} [nowS] unix seconds
 * @returns {ReturnType<typeof tripProgress>}
 */
export function tripNow(state, nowS) {
  const now = num(nowS) != null ? nowS : Date.now() / 1000;
  const S = state || {};
  const k = [S.journey, S.buses, S.trips, S.user, S.stops, S.routeStops, S.lastOk, S.feedTs, S.failed];
  if (memo && Math.abs(now - memo.now) < TRIP.MEMO_S && memo.k.every((x, i) => x === k[i])) return memo.p;
  const p = tripProgress(S.journey, S, now);
  memo = { k, now, p };
  return p;
}
