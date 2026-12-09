// Static GTFS-derived data (built daily by tools/build_gtfs.py into web/data/).
// Robust to partial failure: each file loads independently; a missing/bad file yields an
// empty slice instead of breaking the app, and staticLoaded is always set at the end.

/** Files loaded into the store: [storeKey, fileName, required]. */
export const STATIC_FILES = Object.freeze([
  ['routes', 'routes.json', true],
  ['stops', 'stops.json', true],
  ['shapes', 'shapes.json', true],
  ['routeStops', 'route_stops.json', true],
  ['addresses', 'stop_addresses.json', false],
  ['service', 'service.json', false],
  ['landmarks', 'landmarks.json', false],   // map labels (tools/build_landmarks.py): an array, see cleanLandmarks
  ['idle', 'idle.json', false],             // learned linger spots (RouteKnower E28; core/idle.js): see cleanIdle
  ['corridors', 'corridors.json', false],   // streets the buses really drive (RouteKnower E27c; core/offroute.js): see cleanCorridors
]);

/**
 * Loaded AFTER staticLoaded is set (never delays the first paint; ship checklist 3), each into its own store key:
 * [storeKey, fileName]. A missing or bad file leaves the slice null (the feature it serves is off).
 */
export const LATE_FILES = Object.freeze([
  ['serviceSeen', 'service_seen.json'],     // seen service windows (tools/build_service_seen.py; core/seen.js): see cleanSeen
]);

const isObj = (v) => v !== null && typeof v === 'object' && !Array.isArray(v);
const num = (v) => (typeof v === 'number' ? v : typeof v === 'string' && v.trim() !== '' ? Number(v) : NaN);

/**
 * Fetch and parse one JSON file. Retries once on network/HTTP errors (not on 404 for optional files).
 * @param {string} url
 * @param {typeof fetch} fetchFn
 * @param {boolean} retry
 * @returns {Promise<any>} parsed JSON; rejects on failure
 */
async function getFile(url, fetchFn, retry) {
  let lastErr;
  for (let i = 0; i < (retry ? 2 : 1); i++) {
    try {
      const r = await fetchFn(url, { cache: 'no-cache' });
      if (!r || !r.ok) {
        lastErr = new Error(url + ' HTTP ' + (r ? r.status : '?'));
        if (r && r.status === 404) break;
        continue;
      }
      return await r.json();
    } catch (e) { lastErr = e; }
  }
  throw lastErr || new Error(url + ' failed');
}

/**
 * Sanitize the raw parsed files into the store slices.
 * @param {string} key store key
 * @param {any} v parsed JSON
 * @returns {object} cleaned value (always an object)
 */
export function cleanSlice(key, v) {
  if (!isObj(v)) return {};
  const out = {};
  for (const [id, x] of Object.entries(v)) {
    if (key === 'stops') {
      if (!isObj(x)) continue;
      const lat = num(x.lat), lon = num(x.lon);
      if (!Number.isFinite(lat) || !Number.isFinite(lon)) continue;
      out[id] = { ...x, name: x.name != null ? String(x.name) : 'Stop ' + id, lat, lon };
    } else if (key === 'routes') {
      if (!isObj(x)) continue;
      const r = { ...x, short: String(x.short ?? ''), long: String(x.long ?? ''), color: x.color || '', text_color: x.text_color || '' };
      if (Array.isArray(x.alias_ids)) r.alias_ids = x.alias_ids.filter((a) => a != null && a !== '').map(String); else delete r.alias_ids;   // Passio's own ids (alerts)
      out[id] = r;
    } else if (key === 'shapes') {
      if (Array.isArray(x)) out[id] = x.filter((line) => Array.isArray(line) && line.length);
    } else if (key === 'routeStops') {
      if (Array.isArray(x)) out[id] = x.filter((s) => s != null).map(String);
    } else if (key === 'addresses') {
      if (isObj(x) && x.address) out[id] = x;
    } else if (key === 'service') {
      if (id === 'routes') out.routes = cleanServiceRoutes(x);
      else if (id === 'feed' || id === 'generated') out[id] = x;
      else if (id === 'posted' && isObj(x)) out.posted = { source: String(x.source ?? ''), checked: String(x.checked ?? '') };   // the University's page (core/schedule.js postedOf)
    } else if (key === 'idle') {
      if (id === 'linger') out.linger = cleanLinger(x);
      else if (id === 'valid_until' || id === 'from' || id === 'to') out[id] = String(x);
    } else if (key === 'corridors') {
      if (id === 'routes') out.routes = cleanCorridors(x);
      else if (id === 'valid_until' || id === 'from' || id === 'to') out[id] = String(x);
    } else out[id] = x;
  }
  return out;
}

/** 'HH:MM' (may be >= 24:00) -> minutes, or NaN. */
const hmMin = (s) => { const m = /^(\d{1,2}):(\d{2})$/.exec(String(s ?? '')); return m ? +m[1] * 60 + +m[2] : NaN; };
const p50 = (st) => (isObj(st) ? hmMin(st.p50) : NaN);
const spansKey = (l) => (isObj(l) && Array.isArray(l.spans) ? l.spans.filter((s) => Array.isArray(s) && s.length >= 2).map((s) => s[0] + '-' + s[1]).join(',') : null);

/**
 * The parts of service_seen.json the app uses (core/seen.js transitionAt), or null when nothing usable is left:
 * {valid_until, lines: {rid: [{dows, spans: 'HH:MM-HH:MM,...', starts: [median first stop of each bus slot seen on
 * START_MIN_DAYS days or more, minutes]}]}, transitions: [{from, to, dows (the from line's day type), leave, join
 * (median minutes), brk: 1 after a break}]}. Every explanation in the file stays in the file.
 * @param {any} v parsed service_seen.json
 * @param {number} [minDays] core/seen.js START_MIN_DAYS
 * @returns {object|null}
 */
export function cleanSeen(v, minDays = 3) {
  if (!isObj(v) || !isObj(v.lines)) return null;
  const lines = {}, types = {};
  for (const [rid, L] of Object.entries(v.lines)) {
    if (!isObj(L) || !Array.isArray(L.days)) continue;
    const list = [];
    for (const d of L.days) {
      if (!isObj(d) || !Array.isArray(d.dows)) continue;
      const spans = spansKey(d.listed);
      if (spans == null) continue;
      const dows = d.dows.filter((x) => typeof x === 'string');
      const starts = (Array.isArray(d.buses) ? d.buses : []).filter((b) => isObj(b) && num(b.days) >= minDays)
        .map((b) => p50(b.first_stop)).filter(Number.isFinite);
      list.push({ dows, spans, starts });
      types[rid + '|' + d.type] = dows;
    }
    if (list.length) lines[String(rid)] = list;
  }
  const transitions = [];
  for (const x of Array.isArray(v.transitions) ? v.transitions : []) {
    if (!isObj(x) || x.from == null || x.to == null) continue;
    const dows = types[x.from + '|' + x.day_type], leave = p50(x.leave), join = p50(x.join);
    if (!dows || !Number.isFinite(leave) || !Number.isFinite(join)) continue;
    transitions.push({ from: String(x.from), to: String(x.to), dows, leave, join, ...(x.kind === 'after_break' ? { brk: 1 } : {}) });
  }
  if (!Object.keys(lines).length) return null;
  return { valid_until: v.valid_until ? String(v.valid_until) : null, lines, transitions };
}

/**
 * Keep only well-formed linger entries of idle.json ({route, lat, lon, r?, after:'HH:MM', days:'weekday'|'sat'|'sun'|
 * 'daily', hours:['HH:MM-HH:MM,...'], spot?, seen?}); core/idle.js lingerAt uses them.
 * @param {any} v idle.linger
 * @returns {Array<object>}
 */
function cleanLinger(v) {
  if (!Array.isArray(v)) return [];
  const out = [];
  for (const e of v) {
    if (!isObj(e) || e.route == null || e.route === '') continue;
    const lat = num(e.lat), lon = num(e.lon), r = num(e.r);
    if (!Number.isFinite(lat) || !Number.isFinite(lon) || !/^\d{1,2}:\d{2}$/.test(String(e.after ?? ''))) continue;
    if (!['weekday', 'sat', 'sun', 'daily'].includes(e.days) || !Array.isArray(e.hours)) continue;
    const hours = e.hours.filter((h) => typeof h === 'string' && h);
    if (!hours.length) continue;
    out.push({ route: String(e.route), spot: String(e.spot ?? ''), lat, lon, r: Number.isFinite(r) && r > 0 ? r : 120,
      after: String(e.after), days: e.days, hours, seen: Number.isFinite(num(e.seen)) ? num(e.seen) : 0 });
  }
  return out;
}

/**
 * Keep only well-formed route entries of corridors.json ({rid: {shape: {n, m}, pts: [[lat, lon], ...]}}): a route with
 * a bad shape signature is dropped (it keeps the E27b rule), bad points are dropped; core/offroute.js corridorFor uses
 * them.
 * @param {any} v corridors.routes
 * @returns {object}
 */
function cleanCorridors(v) {
  const out = {};
  if (!isObj(v)) return out;
  for (const [rid, e] of Object.entries(v)) {
    if (!isObj(e) || !isObj(e.shape) || !Array.isArray(e.pts)) continue;
    const n = num(e.shape.n), m = num(e.shape.m);
    if (!(n > 0) || !(m > 0)) continue;
    const pts = [];
    for (const p of e.pts) {
      if (!Array.isArray(p)) continue;
      const lat = num(p[0]), lon = num(p[1]);
      if (Number.isFinite(lat) && Number.isFinite(lon)) pts.push([lat, lon]);
    }
    out[rid] = { shape: { n, m }, pts };
  }
  return out;
}

/**
 * Keep only well-formed route entries of service.json ({days:{mon..sun}, exceptions:[], at?}).
 * @param {any} v service.routes
 * @returns {object}
 */
function cleanServiceRoutes(v) {
  const out = {};
  if (!isObj(v)) return out;
  for (const [rid, r] of Object.entries(v)) {
    if (!isObj(r) || !isObj(r.days)) continue;
    const days = {};
    for (const k of ['mon', 'tue', 'wed', 'thu', 'fri', 'sat', 'sun']) days[k] = isObj(r.days[k]) ? r.days[k] : null;
    out[rid] = { days, exceptions: Array.isArray(r.exceptions) ? r.exceptions.filter(isObj) : [] };
    if (typeof r.at === 'string' && r.at) out[rid].at = r.at;   // reference stop of the days' dep lists (Schedule by hour)
    if (isObj(r.posted)) out[rid].posted = r.posted;            // the posted schedule (tools/posted_schedule.py; core/schedule.js postedOf checks it)
  }
  return out;
}

/**
 * landmarks.json ({l: [[label, lat, lon, tier, kind, osm, until?], ...], eggs?: [[index in l, nickname]], egg_zoom?}) as
 * [{name, lat, lon, tier, kind, osm, until, egg?, eggZ?}]; bad rows dropped; until (the zoom from which it hides) is null
 * when absent. egg = the owner's easter-egg nickname (easter-eggs.json), shown instead of name from zoom eggZ on.
 * @param {any} v parsed JSON
 * @returns {Array<{name:string, lat:number, lon:number, tier:number, kind:string, osm:string, until:number|null, egg?:string, eggZ?:number}>}
 */
export function cleanLandmarks(v) {
  const rows = isObj(v) && Array.isArray(v.l) ? v.l : [];
  const eggZ = isObj(v) ? num(v.egg_zoom) : NaN, eggs = new Map();
  if (Number.isFinite(eggZ) && Array.isArray(v.eggs)) {
    for (const e of v.eggs) if (Array.isArray(e) && Number.isInteger(e[0]) && typeof e[1] === 'string' && e[1].trim()) eggs.set(e[0], e[1].trim());
  }
  const out = [];
  rows.forEach((r, i) => {
    if (!Array.isArray(r) || !r[0]) return;
    const lat = num(r[1]), lon = num(r[2]), tier = num(r[3]);
    if (!Number.isFinite(lat) || !Number.isFinite(lon) || ![1, 2, 3].includes(tier)) return;
    const until = r[6] == null ? NaN : num(r[6]);
    const x = { name: String(r[0]), lat, lon, tier, kind: String(r[4] || ''), osm: String(r[5] || r[0]), until: Number.isFinite(until) ? until : null };
    if (eggs.has(i)) { x.egg = eggs.get(i); x.eggZ = eggZ; }   // by the row's index in the file, before bad rows drop
    out.push(x);
  });
  return out;
}

/**
 * Derive stopId -> [routeId] from routeId -> [stopId] (each route listed once per stop).
 * @param {{[rid:string]: string[]}} routeStops
 * @returns {{[stopId:string]: string[]}}
 */
export function deriveStopRoutes(routeStops) {
  const out = {};
  for (const [rid, ids] of Object.entries(routeStops || {})) {
    for (const id of new Set(ids || [])) (out[id] ||= []).push(rid);
  }
  return out;
}

/**
 * Load routes/stops/shapes/route_stops (+ optional stop_addresses, service) into the store, derive
 * stopRoutes, then set staticLoaded:true in one patch. Never rejects; failed files leave empty slices.
 * @param {{set(patch:object):void}} store
 * @param {{base?:string, fetch?:typeof fetch}} [opts] base URL of the data folder (default 'data/')
 * @returns {Promise<{failed:string[]}>} names of files that could not be loaded (required or optional)
 */
export async function loadStatic(store, opts = {}) {
  const base = opts.base ?? 'data/';
  const fetchFn = opts.fetch || ((...a) => globalThis.fetch(...a));
  const results = await Promise.allSettled(STATIC_FILES.map(([, f, req]) => getFile(base + f, fetchFn, req)));
  const patch = {}, failed = [];
  results.forEach((res, i) => {
    const [key, file, req] = STATIC_FILES[i];
    if (res.status === 'fulfilled' && isObj(res.value)) patch[key] = key === 'landmarks' ? cleanLandmarks(res.value) : cleanSlice(key, res.value);
    else {
      patch[key] = key === 'landmarks' ? [] : {};
      failed.push(file);
      if (req) console.warn('static data failed:', file, res.status === 'rejected' ? res.reason : 'not an object');
    }
  });
  patch.stopRoutes = deriveStopRoutes(patch.routeStops);
  patch.staticLoaded = true;
  store.set(patch);
  // the late files: after the first paint has its data (main.js does not wait for loadStatic; tests and replays do)
  const late = await Promise.allSettled(LATE_FILES.map(([, f]) => getFile(base + f, fetchFn, false)));
  const lp = {}, lateFailed = [];
  late.forEach((res, i) => {
    const [key, file] = LATE_FILES[i];
    lp[key] = res.status === 'fulfilled' ? cleanSeen(res.value) : null;
    if (!lp[key]) lateFailed.push(file);
  });
  if (lateFailed.length < LATE_FILES.length) store.set(lp);   // nothing loaded: no second notification
  return { failed, lateFailed };
}
