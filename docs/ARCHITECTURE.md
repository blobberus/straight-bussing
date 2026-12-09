# Straight Bussing v2: architecture contract

v2 is the live web app on `main` (merged 2026-10-08; v1 is tag `v1-final`; `v2-rewrite` is kept level with `main`): small ES modules with clear seams, tested. The iPhone app is a native SwiftUI port in `ios/` (StraightBussingKit mirrors `core/*`; `ios/README.md` has the web parity matrix) and follows the web wording; `conversion to appstore.md` is the plan. **Every agent codes against this file. If you must change a signature, change it here in the same edit and say so in your report.**

## Hard constraints
- Static site, **no build step, no Node**. Native ES modules (`<script type="module">`), relative imports with `.js` extension. Leaflet 1.9.4 (`L`) and maplibre-gl 4.7.1 + `@maplibre/maplibre-gl-leaflet` 0.1.4 are CDN **globals** loaded by classic `<script>` tags before `js/main.js`.
- Plain modern JS (ES2022), no TypeScript, no frameworks. Each file < 400 lines. JSDoc on every export. No `eval`, no inline event handlers, no `innerHTML` with unescaped dynamic text (use `esc()`).
- All times are **unix seconds (number)** unless the name ends `Ms`. Minutes are floats until display. Coordinates `{lat, lon}`; polylines `[[lat, lon], ...]`.
- Privacy: no accounts/tracking. Location stays on device. Only (a) typed place text (or its spelling fix) -> photon.komoot.io, when the on-device place index has < 5 matches or the user taps "Search for ... instead", (b) walking-leg endpoints rounded to 4 dp -> routing.openstreetmap.de (fallback valhalla1.openstreetmap.de) leave the device (iOS: Apple MapKit; plus its daily schedule check on blobberus.github.io, public files only). Plain requests for public data: the Passio feeds, OpenFreeMap tiles for the area on screen, unpkg.com, GitHub Pages. `About` (ui/views/about.js) and `privacy.html` must say so, in the same words as the iOS About.
- Safety: stale/failed data always visible; every derived time labeled estimate + source; app never claims to be official; show official phone 773.702.8181 and https://safety-security.uchicago.edu/Transportation in About and in the empty/error states. Avoid UChicago names/logos/"UGo" in branding.
- localStorage always in try/catch via `core/storage.js`.
- Accessibility: 44 px targets, labels, focus-visible, reduced motion, light/dark, high-contrast, state never by color alone.
- Design: follow `docs/DESIGN.md` (Apple Maps / Citymapper feel). `.claude/skills/taste-skill/SKILL.md` is third-party reference only.

## Directory layout and OWNERSHIP (never edit files you do not own; ask via your final report)
```
web/index.html            [D1]
web/sw.js manifest.webmanifest icons/    [B]
web/css/tokens.css base.css sheet.css components.css   [D1]
web/css/map.css           [C]   map overlays only
web/css/views.css         [D2]
web/js/main.js            [D1]  wiring + boot
web/js/state.js           [B]   the app store (shape below)
web/js/core/*.js          [A]   pure logic, no DOM: geo.js time.js esc.js storage.js events.js store.js arrivals.js planner.js walk.js predict.js
web/js/data/static.js live.js geocode.js   [B]
web/js/map/map.js style.js layers.js geometry.js   [C]
web/js/ui/sheet.js router.js actions.js components.js theme.js   [D1]
web/js/ui/views/nearby.js stop.js routes.js route.js alerts.js about.js pick.js directions.js   [D2]
web/tests/*.html + tests/lib.js   [A: core/data tests] [C: map tests] [D1/D2: ui tests] [lead: e2e.*]  (each owns own file names)
tools/run_browser_tests.py   [A]
tools/* (python), data/, .github/workflows/collect.yml, docs/DATA.md   [E1]
tools/model_*.py backtest.py estimate_speed.py refresh_model.py docs/ALGORITHMS.md docs/BACKTEST.md   [E2]
docs/ARCHITECTURE.md      [lead only]
```
The v1 files (`web/app.js style.css planner.js predict.js walk.js theme.js mapstyle.js`) were deleted at integration; read them at tag `v1-final` if you need the original logic.

## Shared primitives (A owns, everyone imports)
```js
// core/esc.js
export function esc(s): string                 // HTML-escape any value
export function safeColor(c): '#RRGGBB'        // validates, default '#555555'
export function textOn(hex): '#111114'|'#ffffff'   // by luminance
export function lum(hex): number
// core/time.js
export const nowS = () => Date.now()/1000
export function clock(unixS): string           // '4:12 PM' in America/Chicago (device locale's 12/24 h)
export function shortDate(unixS, withYear=false): string   // 'Oct 12' / 'Oct 12, 2026', Chicago calendar
export function sameDay(a, b): boolean         // same Chicago calendar day
export function minsUntil(unixS, from=nowS()): number   // floor, can be <=0
export function ago(unixS): string             // '8s ago'
// core/geo.js
export function hav(a,b): meters               // {lat,lon} each
export function walkMin(meters): number        // meters/80
export function nearestStops(stops, point, {max, maxM, routeStops?}): [{id,name,lat,lon,d}]
export function bearing(a,b): degrees
// core/storage.js
export function load(key, fallback), save(key, value)   // JSON, try/catch, prefix 'sb:'
export function useMemoryOverlay(on), memoryOverlay()   // demo mode (?demo=1): reads see saved prefs, writes/removes stay in memory for the page (nothing stored)
// core/events.js
export const bus = { on(name, fn)->off, emit(name, payload) }   // events: 'sheet:inset' {px, detent}, 'toast' {text}
// core/store.js
export function createStore(initial): { get(), set(patch), subscribe(fn)->off }   // shallow merge; subscribers called once per microtask with (state, changedKeys:Set)
```

## App state (state.js, B owns; `export const store`)
```js
{
  // static (data/static.js fills once)
  routes: {rid:{short,long,color,text_color}}, stops:{id:{name,lat,lon}}, shapes:{rid:[polyline,...]},
  routeStops:{rid:[stopId,...]}  /* first==last means loop */, stopRoutes:{stopId:[rid]}, addresses:{stopId:{address}},
  idle:{linger, valid_until} /* idle.json, core/idle.js */, corridors:{routes:{rid:{shape:{n,m}, pts:[[lat,lon]]}}, valid_until} /* corridors.json, core/offroute.js (E27c) */,
  staticLoaded:false,
  // live (data/live.js fills every 10 s)
  buses:[{vehicle:{id,label}, position:{latitude,longitude,bearing,speed}, trip:{trip_id,route_id}, timestamp, stop_id, current_stop_sequence}],   // OPERATING vehicles only (core/operating.js), minus buses off their route (core/offroute.js: drawn line or learned corridor) and buses idle and not in service (core/idle.js); all applied in data/live.js
  trips:[{trip:{trip_id,route_id}, vehicle:{id,label}, stop_time_update:[{stop_id, arrival:{time}, departure:{time}}]}],   // minus the trip updates of the buses core/offroute.js and core/idle.js hide
  away:[bus],   // the buses core/offroute.js hides (off their route): still tracked, never counted as running; the route page counts them, the map removes their markers at once
  alerts:[{header_text, description_text, active_period, informed_entity}],
  feedTs:0, lastOk:0, failed:false, liveLoaded:false,
  // user/prefs (persisted via storage.js where noted)
  user:null /* {lat,lon} */, locState:'unknown' /* unknown|asking|granted|denied|off */, locErr:null /* {code: 1 denied | 2 unavailable | 3 timeout, at: ms} of the last failed try; Settings > Location and Current trip show it (core/lochelp.js has the per-device steps) */,
  hiddenRoutes:[] /* persisted */, theme:'auto' /* persisted: auto|light|dark */,
  // nav (ui/router.js writes)
  view:'nearby', prevView:null, stopId:null, routeId:null,
  routeFilter:null /* {ids:[rid], label:'Station name'} | null */,
  freq:null /* route page Schedule by hour: {rid, open, tab}; never saved, main.js clears it off the page (2026-11-09) */,
}
```
View-local state (picker query, directions fields) lives in that view module, not the store.

## Data layer (B)
```js
// data/static.js
export async function loadStatic(store, {base?, fetch?}?): Promise<{failed:string[]}>   // never rejects   // fetch data/routes.json stops.json shapes.json route_stops.json (+ optional stop_addresses.json, service.json, landmarks.json, idle.json, corridors.json); derive stopRoutes; set staticLoaded
// data/timetable.js (2026-11-09): loadTimetable({base?, fetch?}): Promise<object|null> (lazy: only when a trip start time is chosen; one request in flight; null on failure, retried next call), cleanTimetable(v), timetableNow(), _setTimetable(v) for tests
// data/live.js
export function startLive(store, {intervalMs=10000, fetch?, keepAlive?, ...}): {stop(), pollNow(), failures(), delay()}   // polls the 3 Passio JSON feeds (BASE https://passio3.com/chicago/passioTransit/gtfs/realtime/<name>.json?_=ts, cache:'no-store'), sets live fields; failure keeps last data and sets failed:true; pause when document.hidden (unless keepAlive() is true: bus alerts with notifications allowed), poll on visible; fetch = the demo feed in demo mode
// data/demo.js (demo mode only, 2026-10-10; port of the iOS Kit DemoFeed.swift)
export function demoRoutes(state, nowS): {rids, scheduled}   // routes scheduled now (service.json); none scheduled -> every route (scheduled:false)
export function demoFeeds(state, nowS, {epoch, segments?, cache?}): {vehiclePositions, tripUpdates, serviceAlerts}   // Passio-shaped GTFS-rt JSON: per route its scheduled peak (busCount, 1..3) evenly spaced, moving along the road shape (map/geometry.js alongShape) on segments.json times (else 18 km/h), trip updates for the next 14 stops, no service alerts; deterministic in (nowS - epoch)
export function demoFetch(store, {now?, epoch?, segments?}): fetchLike   // answers the 3 feed URLs from demoFeeds after static data loads; never touches the network (no mixing with live data); other URLs 404
// data/geocode.js
export function searchPlaces(q, {signal}): Promise<{items:[{label, sub, lat, lon}], error?:string}>   // never throws (error: 'aborted'|'timeout'|'network'|'http <status>'|'bad response'); <3 chars -> {items:[]} with no request; in-memory cache; 400 ms debounce helper debounce(fn, ms) exported too (.cancel(), .flush())
// Photon gets only the typed text + fixed constants (never the user's location): bias lat 41.7886 lon -87.5987 (UChicago), zoom=10, location_bias_scale=0.2, Illinois bbox -91.52,36.97,-87.49,42.51, limit=15, lang=en.
// Client side: keep Illinois only (state Illinois/IL; no state -> point inside the bbox; non-US dropped), re-rank by distance tier from campus (<=3 km, <=20 km, <=80 km, rest of IL) blended with Photon rank, name match and place type; exact city/town name first; merge duplicates; max 5.
// sub = 'street, city, IL' (Chicago townships shown as Chicago). Also exported: inIllinois, rankPlaces, photonUrl, featureToPlace, HOME, IL_BBOX, PHOTON, clearPlaceCache.
// 2026-10-08: searchPlaces asks the LOCAL index first (data/places.js over web/data/places.json: named places within a 30-minute walk of the
// 82 campus stops, from OpenStreetMap via tools/build_places.py, ODbL): punctuation/space-insensitive ("chickfila"), prefixes, 1 typo,
// categories (coffee, grocery, apartments), whole-word name matches first, then nearest stop. Items carry {local:true, walk, stop, score}
// and sub "Kind, address · N min walk to <stop>" (one middle dot per line, docs/DESIGN.md "Copy"). Photon is called only when the local index has < 5 matches; mergePlaces() puts local
// first and drops Photon duplicates (within 150 m, one name contains the other); Photon results > 3 km away end with "N km from campus".
// data/places.js: norm(s) (re-exported from core/text.js since 2026-11-04, with near1: one text rule for place, station and route search), scorePlace, searchLocal(q,{limit}), loadPlaces(fetch?) (never throws), setPlaces(data|null) for tests.
```
`sw.js`: network-first for same-origin GET with `cache:'no-cache'`, cache only `r.ok && r.status===200`, never cache cross-origin, never `?demo` requests; precache the whole shell: index.html, privacy.html, support.html, manifest, every file under js/ css/ icons/ data/ (`tools/test_precache.py` walks the import graph from index.html, including the dynamic view imports, and fails on a missing entry; `pages.yml` runs it before deploying); cache name constant `sb-v2-<n>` (bump it whenever a shell file changes); serve offline fallback. Also keep the daily GTFS refresh workflow `pages.yml` working (it copies `web/`).

## Core logic (A)
```js
// core/operating.js (2026-10-08): owner rule "a bus that is not operating is not displayed" (map, route station list, counts, alerts, planner)
export const STALE_S = 300
export function isOperating(bus, {routes, service, trips, feedTs, nowS, staticLoaded}): boolean   // fresh (<= 5 min older than the FEED), known route, and route scheduled now OR trip has a live prediction >= now-60
export function operatingBuses(buses, ctx): bus[]   // data/live.js filters store.buses with it (opts.now injectable for tests)
// 2026-10-10 silent service (rider safety): a fresh feed with no vehicle while routes are scheduled is NOT "no shuttles running"
export function scheduledRoutes(state, nowS, {hidden?, among?}?): rid[]   // scheduled now (service.json; no data = not counted), data order
export function silentService(state, nowS): boolean   // liveLoaded, no operating bus, not liveUnknown, >= 1 route (visible or not) scheduled now
export function scheduledNoLive(state, rid, nowS): boolean   // scheduled now, no operating bus on it (callers check liveUnknown first)
export function noLiveStatus(state, rid, nowS): string|null  // 'Scheduled until 4:29 AM, no live location'
export function silentText(state, rids, nowS, phone?): string   // plain text (escape it): names <= 3 routes + scheduled end, else counts; [] = hidden only
// core/offroute.js (2026-11-07 E27c, 2026-11-06 E27b, first version 2026-11-04, owner): buses off their route are hidden, still tracked (section "Buses that do not follow their route")
export const BLOCK_M = 250, CONFIRM_S = 45, FAST_M = 500, NEAR_M = 120, NEAR_S = 120, HOURS_PAD_S = 1800, GAP_S = 600, DETOUR_MAX_M = 3000, SHAPE_TOL = 0.01, DETOUR_RE
export function offRouteStep(tracks, buses, {shapes, corridors, service, alerts, routes, nowS, feedTs}): {tracks, hidden: vehicleId[]}   // pure; tracks = {} at start ({rid, since, last, n, fs, fn, ff} per bus), kept by the caller between polls (data/live.js), never modified
export function dropHidden(buses, trips, hidden): {buses, trips}   // trip updates matched by vehicle id only (shared trip ids)
export function awayBuses(buses, hidden): bus[]; awayCount(away, rid): number; awayText(n): string   // store.away; "1 bus is away from the route and hidden from the map."
export function closestOnLine(lines, lat, lon): {d, lat, lon}|null; inListedHours(service, rid, t, padS?): boolean|null; detourAlert(alerts, routes, rid, t): boolean
export function shapeSig(lines): {n, m}; corridorFor(corridors, shapes, rid, t): [lat, lon][]|null; nearestPoint(pts, lat, lon): number; offDistance(lines, pts, lat, lon): number|null   // store.corridors = web/data/corridors.json (data/static.js cleanCorridors)
// core/idle.js (2026-11-06, owner): buses idle and not in service are hidden (section "Idle buses that are not in service")
export const STILL_M = 80, IDLE_S = 1800, PARKED_S = 5400, LINGER_S = 180, PAST_PAD_S = 3600, FUTURE_S = 120, GAP_S = 600, SPOT_R = 120
export function idleStep(tracks, buses, {trips, service, idle, nowS, feedTs}): {tracks, hidden: vehicleId[], why: {id: 'parked'|'idle'|'past'|'linger'}}   // pure; tracks kept by data/live.js
export function lingerAt(idle, service, rid, lat, lon, t): entry|null; predictsAhead(trips, id, t): boolean; serviceClock(t): {min, iso, day, group}; hoursKey(service, rid, iso, day): string|null
// core/transition.js (2026-11-06, owner): the trip updates of buses that left their route while Passio still predicts them are dropped (section "Buses that left their route")
export const GONE_S = 900, FRESH_S = 300, SPARSE_S = 120, KEEP_S = 21600
export function goneStep(seen, vehicles, trips, {feedTs, nowS}): {seen: {id: {t, dt, p?}}, gone: vehicleId[]}   // pure; vehicles = the feed as parsed (ghosts count); seen kept by data/live.js
```
```js
// core/arrivals.js  (pure, takes state slices)
export function arrivalsFor({trips}, stopId, {routeId, hidden=[], nowS}): [{rid, t, bus, tripId}]   // sorted, t > now-30
export function staleLevel({lastOk, failed, feedTs}, nowS): ''|'late'|'old'|'err'      // err: never ok / >60 s since lastOk / failed; old: feed>300 s; late: >120 s
export function runningCount({buses}, rid): number
export function activeAlerts({alerts}, nowS): alert[]
// core/predict.js
export const predict: { ready: Promise<void>, rideMinutes(rid, fromStopId, toStopId, whenTs?) -> {min:number|null, source:'schedule'|'learned', conf:0..1, p10?, p90?} }   // loads data/segments.json (+ data/learned.json if present, 404 ok); never throws
// core/walk.js
export async function walkRoute(from, to): Promise<{m, min, coords:[[lat,lon]], source:'router'|'estimate'}>   // FOSSGIS OSRM foot primary, Valhalla fallback, 3 s timeout each, straight*1.2 estimate fallback, cache by 4dp, <=6 concurrent
// core/planner.js
export function plan({from, to, now, data:{stops,routes,routeStops,trips,buses}, predict?, walkMins?, timetable?}): {options:[Option], walkOnly:{m,min}, timetable?:true}   // pass predict explicitly (no implicit fallback); timetable = plan at `now` from data/timetable.json ("Trip start time" below)
export async function refineWalking(option, {walkRoute, now, data, from, to, predict?, timetable?}): Promise<Option|null>   // replaces walk-leg coords/min with router results, recomputes totals/arrive/walkMin/walkM; a router walk is never shorter than the straight line; if the bus would be missed it re-plans (same route, replanned:true) or resolves null (drop it)
// Option = {key, total:minFloat, totalMin:int, arrive:unixS, t0:unixS, walkMin:minFloat, walkM:int, meets:string[], legs:[WalkLeg|BusLeg]}   // total/arrive include every walk (to the boarding stop, transfers, to the destination); walkMin/walkM = sums over the walk legs
// WalkLeg = {type:'walk', from:{lat,lon,name}, to:{lat,lon,name}, m, min, coords?:[[lat,lon]], source?:'router'|'estimate'}
// BusLeg  = {type:'bus', rid, board:{id,name,lat,lon}, alight:{id,name,lat,lon}, path:[{lat,lon}], stopsPassed, wait, waitLive, waitSched?, ride, source:'live'|'learned'|'schedule'|'estimate'|'timetable', conf, boardT, alightT, tripId}   // tripId: live trip update's trip_id, null for a headway guess; waitSched + 'timetable': a scheduled departure (trip start time)
// core/timetable.js (2026-11-09, "Trip start time"): LIVE_SOON_MIN 10, LAYOVER_MAX_S 1800, AHEAD_S 4 h; startMode(at, now): 'now'|'live'|'timetable'; servicesOn(tt, iso); serviceUnix(iso, sec); outsideTimetable(tt, at); instancesBetween(tt, from, to, rids?); departureIndex(instances); instAt / nextInstance / reachAt; leaveLabel / leaveDays / leaveValues / leaveUnix / leaveDefault; copy LEAVE_NOW, TT_TITLE, TT_DISCLAIMER, TT_SOON, TT_START_LATER, TT_NONE_TITLE, TT_OUTSIDE, TT_LOADING, TT_FAILED
```
Planner rules (port from v1, keep behaviors): walk 80 m/min x1.2 detour estimate (WALK_M_PER_MIN, WALK_DETOUR in core/geo.js), max walk 800 m each end, widened to 1600 m (MAX_WALK_FAR) when no option exists within 800 m; every walk costs m/80 min however short (only walks under 1 m get no step); wait counts from when you reach the stop (t0 + walk), and for the second bus from after the transfer walk; direct + one transfer (transfer walk <= 150 m), loop routes wrap, ride time prefers same-trip live prediction (tripUpdates at alight stop minus at board stop), then `predict.rideMinutes`, then distance/18 km/h; wait = live next arrival at board stop after you arrive, else headway estimate; discard options absurdly longer than walking (max(2 x walking, walking + 15 min)) except the least-walking long way around ("The long way around" below); direct trips contribute, per route, the best (board, alight) pair for EACH criterion below; ranked by `core/rank.js`; max 4 options (`PLANNER.MAX_OPTS`); every number is an estimate.

Ranking (`core/rank.js`, owner rule 2026-10-08): criteria in priority order **1. least walking** (sum of walk-leg minutes), **2. earliest arrival**, **3. shortest wait** (sum of bus-leg waits). An option *meets* a criterion when within a tolerance of the best (walk 0.5 min, arrival 1 min, wait 1 min). Sort: highest-priority criterion met (none = last), then more criteria met, then walk, arrive, wait. Options carry `meets:[ids]`; Directions re-ranks after `refineWalking` and shows `criteriaText(meets)` as a small line on each card ("Least walking, earliest arrival") when there are 2+ options.
```js
// core/rank.js
export const CRITERIA   // [{id:'walk'|'arrive'|'wait', label, tol}]
export function walkTotals(legs): {walkMin, walkM}
export function optionStats(option): {walk:min, arrive:unixS, wait:min}
export function rankOptions(options): Option[]   // copies with meets, best first
export function criteriaText(meets): string
export function pickOptions(cands, {t0, walkOnlyMin, max=4, xferGainMin=2}): Option[]   // filter + dedupe + rank + cap (used by plan); keeps the least-walking long way around
export const LONG_WAY   // {SAVE_MIN:5, SAVE_FRAC:0.5, MAX_MIN:60} (2026-11-06)
export function savesWalking(walkMin, walkOnlyMin): boolean   // at least 5 min less AND at most half
export function walkPlace(busOptions, walk, t0): {at:0|1, why:'close'|'faster'}|null   // where walking the whole way is listed
export function walkFirst(busOptions, walk, {from, to, t0, max}): Option[]   // inserts the walk option at walkPlace; besideWalk on every bus option
export const WALK_CAPTION   // {close:"Close enough to walk", faster:"Faster to walk"}
export function criteriaLine(option, walkArrive?): string   // criteriaText + " · walking is faster" on the least walking slower than walking
```

## Map layer (C)
```js
// map/map.js
export function createMap(elId): MapApi
// MapApi (all methods idempotent, cheap to call every poll):
setTheme(isDark)                 // swaps OpenFreeMap style via map/style.js (positron/dark patched for legible street names + house numbers; OSM raster fallback if maplibre missing)
setBottomInset(px)               // visible-map padding from the sheet; fits/flies respect it
drawNetwork({routes, shapes, routeStops, stopRoutes, stops, hidden:[], focus:[]|null, dark})  // colored route lines, no outline, LINE_WIDTHS (z13 2 .. z18 6 px, focused + FOCUS_EXTRA 2; 2026-11-04 / glass), network 0.9, focused 1, others .2; stops at zoom>=14 (stopStyle) with 44px tap halo
drawBuses(buses, {routes, shapes, hidden, focus, nowS, selected, away})   // away = vehicle ids core/offroute.js hides: their markers go at once (no MISSING_S hold); rounded rectangle in route color (26 tall, short name never truncated, bus number inside after a divider), heading notch (notchRadius), no pulse (glass), stale (>60 s) dimmed, faded with its faded route (busFaded, 2026-11-04); on its route line and moved along it (map/track.js, below); recreate marker only if route changes
setSelectedStop(stop|null)       // {id,lat,lon}
setUser(pos|null)                // blue dot
setHeading(deg|null, spread?)    // heading cone on the dot (2026-10-14): accent wedge, deg clockwise from north, spread = width (default 60, 20..160);
                                 // fed by ui/compass.js straight from main.js (never the store), DOM written only on a change; null hides it
highlightStops(items|null, {onPick})   // items [{id,lat,lon}] ring highlights; null clears
drawFavorites(stops|null)        // [{id,name?,lat,lon}] yellow star badges (map/favorites.js; owner 2026-11-05: --fav-mark #FFCC00 / #FFD60A, dark --fav-ink star, --fav-edge on light), pane z422 (above stops, below highlights/selection/buses), all zooms (smaller <z14), taps -> onStopTap; selected favorite gets a wider unfilled ring; faded while a plan is drawn
drawPlan(option|null, {routes, shapes, routeStops})  // bus legs follow road shapes (geometry.alongShape); walk legs dashed along leg.coords else straight; start/end pins; no outlines; the buses of routes it does not ride fade
fitTo(points|bounds, {maxZoom})  flyTo({lat,lon}, zoom)
onStopTap(fn) onBusTap(fn) onUserMove(fn)
// map/geometry.js (pure, unit-tested)
export function alongShape(shapeLines, routeStopsList, board, alight, fallbackLatLngs): latlngs
// 2026-10-10: a slice > 2.5 x the stop path + 500 m takes the shortest plausible pass pair, else is KEPT (North drives 5 km
// between stops 600 m apart); the straight fallback is only for stops > 200 m off the shape or a backwards ride on a
// non-loop. iOS: Kit Geometry.swift is a faithful port (golden test against this file's output).
```
Layer groups must never be rebuilt when nothing changed (diff by a cheap signature) so polling doesn't flicker.
During a zoom (a flight, a zoom animation, a pinch) a network redraw is held and drawn once at zoomend, and a fit / fly asked for during a zoom animation starts at its end; a flight cut by a drag still ends with zoomend + moveend (map.js `syncView`, "Lines stay on the roads through zooms").

## UI shell (D1) and views (D2)
```js
// ui/router.js
export function registerView(id, def)   // def = { title(state)->string, parent?:viewId, detent?:'peek'|'half'|'full', tab?:'nearby'|'routes'|'myroutes', render(state)->htmlString, mount?(rootEl, ctx), unmount?(), refresh?(), meta?(state)->text, onStopTap?(id, ctx)->bool, replaceSelf?:bool }
export function navigate(view, params={})   // sets store.view/prevView/stopId/routeId, adjusts detent; a sub view pushes the current location (a view already on the stack pops back to it); a replaceSelf view (the route page) opened from itself replaces the current entry instead (line replaces line, owner 2026-11-02)
export function back()
// ui/actions.js
export function registerAction(name, fn)    // fn(dataset, event, ctx); markup uses data-action="name" data-id="..." (event delegation on the sheet content)
// ctx passed to render/mount/actions: { store, map /*MapApi*/, navigate, back, setDetent(d), toast(text), now: nowS, locate(): Promise<boolean> /* asks geolocation, sets store.user/locState/locErr, never throws */, stopLocation() /* Settings > Stop sharing */ }
// Views import core/* and data/geocode.js directly (planner, walk, predict, arrivals, geocode). Each view file calls registerView(...) and registerAction(...) at import time; main.js imports every view file.
// Held tap (2026-10-10): runAction / navigate on a name or view not registered yet (slow network: the search bar, gear and tabs work before the view modules load) return false and hold that tap (one slot, actions.js holdTap; router.js imports it, never the reverse); registerAction / registerView runs it once, next tick, if under PENDING_MS (20 s) old. Any newer action, navigate or back that runs drops it; a newer held tap replaces it.
// ui/components.js (pure HTML-string builders, all escape inputs)
export const routeChip(rid, routes), etaBlock(unixS, {stale}), arrivalRow(a, state), stopRow(...), emptyState(title, body), skeleton(n), pill(kind, text), segmented(items), estTag(source)
// ui/sheet.js: createSheet({sheetEl, contentEl, headEl}) -> {setDetent(d), getDetent(), onChange(fn)}  TWO resting states (owner 2026-10-12, 'copy Google Maps', no midway stop): peek (grab + title line, --v-peek 76px) and full; while held the sheet follows the finger anywhere, on release the finger's last motion decides (up = full, down = peek; a stopped finger uses its last 2 px move; no move = tap: grab toggles, a collapsed header expands); 'half' requests keep the current state; the whole header strip drags: touch events with a non-passive touchmove (iOS cannot turn it into a page pan), mouse / pen pointer events on the window (no pointer capture, no text selection); grabbing a settling sheet stops it under the finger; settle starts at the finger's speed (settleMs); content inset follows data-rest after the settle; keyboard (arrows/Home/End/Enter), >=768 px = left panel; emits bus 'sheet:inset' {px} on every settle
//   grabber (#grab, a div): role="slider" "Resize panel", aria-valuenow 0..2 + aria-valuetext DETENT_TEXT (Collapsed / Half / Expanded); arrows / Page Up / Page Down step, Home = Collapsed, End = Expanded, Enter / Space cycle (2026-10-10, iOS adjustable action)
// ui/theme.js: initTheme(store) -> applies data-theme, matchMedia, mount(el) segmented Auto/Light/Dark, onChange(fn(isDark))
```
Rendering loop (D1 `main.js`): on store change -> current view `render(state)` -> set `content.innerHTML` only if string differs from last (preserve scrollTop; never rebuild while a text input inside content has focus). Views with `mount` render once on entry and then **own their DOM**: they subscribe to the store and patch regions in place; main.js never rebuilds them (that would replace a button between pointerdown and click) and calls `refresh()` every 15 s so countdowns tick.

Views (D2) and required behavior (all ported from v1, improved):
- **Layout (v2.4, Google-Maps-style)**: a floating search bar at the top (`#topbar` > `#searchBar`, action `dir:open` with `data-focus="to"`; hidden in Directions via `#app[data-view="directions"]`) with the Settings gear (`#settingsBtn`) at its right end; under it the map credit, status pill, context chip (`#ctxbar`) and locate button (`--chip-top`); a bottom navigation bar `#tabs.bottomnav` (Current trip / Routes / My Routes, `--nav-h`) with the sheet resting on it (`.sheet { bottom: var(--nav-h) }`). The full detent stops below the search bar and any visible chips (`--v-full` overridden on `#app` with `:has()`); sheet height probes live in `#app` so those overrides apply. The map's bottom inset = visible sheet + navigation height.
- **nearby** (tab label and title **Current trip**; ids stay `nearby`): order and regions per "2026-10-11 (owner decisions)" below (one-line alert row, trip in progress, the next bus, "Use my location", station search + "Type an address or place" / "Routes to station…", the rest, quiet no-trip hint); destination search is the top search bar, not in the sheet; with a real location each arrival row adds "Leave now / Leave in N min, est." and marks buses you cannot walk to in time (`pt-miss`, text + strike, never color alone); with location -> 3 nearest stops (up to 3 arrivals at the nearest, 1 at the others); without -> "Use my location" + "Arriving soon"; never dead-ends; location denied is a first-class state.
- **stop**: arrivals list (route chip, route name, Live dot, ETA numeral, "Now"), route chips serving it, address line from `addresses`, "Updated Ns ago", Directions-from-here / to-here buttons.
- **routes**: first control "Edit map order" (`routes:order-edit`); then custom-route / journey bar, filter chip, Show all / Show running / Hide all (Show running, owner 2026-10-17: only the routes operating now stay visible, a live bus or scheduled now with no live location, `core/custom.js showRunning`; none operating = nothing changes and the in-page toast "No lines are operating at this time.", or "No lines are reporting a live location right now." when routes are scheduled without a live location, or "Live data is unavailable, so running lines can't be shown." with the feed unknown; aria-disabled when only running routes show); Running / Not running / Hidden groups; per-route eye toggle (persisted `hiddenRoutes`) honored on map, arrivals, Nearby; filter chip "Routes to <station> x".
- **pick** (Routes to station…, parent/tab `nearby`): dialog asks **Use current location / Select a station / Type an address or place**; NOTHING is highlighted until the user chooses; then nearest stops (<=1.5 km) are highlighted on the map and listed; tapping a station sets `routeFilter` and shows only routes that serve it on list+map; works with no location permission via the other two options.
- **route**: stop timeline with next ETA per stop, buses running, map focus on that route.
- **alerts** (sub view of Current trip, no tab since v2.1): active alerts, opened from the Current trip banner or the My Routes row; phone numbers in alert text are call links. When no bus reports (feed down, silent feed, nothing running) Current trip, stop, Routes, route detail and Directions also show the operator's alerts in full (`operatorAlertsHTML`, "From the shuttle operator") next to the official links; **about**: unofficial notice, official phone/link, privacy statements (Photon, walking router hosts, network requests), links to privacy.html and support.html, theme control, data credits/attribution, version.
- **directions**: Start/Destination fields (station autocomplete + Photon places, "My location" default if granted), swap, up to 3 option cards (total min, arrive clock, summary chips), tap card -> `map.drawPlan`, step list with `Bus arrives at <stop> <clock>`, wait, ride, source tags, walking legs on sidewalks (via `refineWalking`, async, shows "sidewalk route"/"estimate"), note "Bus times are estimates from schedules and live predictions. They will get more accurate as we collect more ride data.", walk-only fallback, no-service empty state. Start (2026-10-12, owner; iOS parity) sets the journey and navigates to `nearby` (Current trip) at the half detent, where the trip in progress leads; focus moves to its `.tp-title`, the plan stays drawn, and Directions shows the trip bar when you come back. Like Google Maps (owner 2026-10-12): the search bar itself turns into the Start / Destination card at the top (`#dirbar` in `#topbar`, FLIP from the bar's rect read by `barRects` before the switch); the sheet holds suggestions and options (the Directions view renders the fields in the sheet only in the landscape panel, `useBar()`); `--dirbar-h` (measured) moves `--chip-top` / `--v-max` / `--v-full` below the card in Directions; focusing a field expands the sheet; collapsing it blurs the field (main.js `sheet.onChange`, every view); leaving Directions shrinks the card back into the bar in the same place. Map taps (stop, bus) keep the sheet as it is: collapsed, the header names the stop with its next bus (stop view `meta`).

## Tests
No Node: browser test pages run in headless Edge. `web/tests/e2e.test.html` loads the real `index.html` in an iframe with `e2e-stubs.js` (geolocation, live feed, service worker, history) and `e2e-expose.js` (store, place search, walk router) injected, and drives the main flows. `web/tests/lib.js` exports `test(name, fn)`, `eq`, `ok`, `near`, and writes a JSON summary to `<pre id="result">` and `document.title = "TESTS pass=N fail=M"`. `tools/run_browser_tests.py [page...]` serves `web/` on a free port, runs `msedge --headless=new --use-angle=swiftshader --enable-unsafe-swiftshader --virtual-time-budget=30000 --dump-dom`, parses the title, exits non-zero on failure. Edge path: `C:\Program Files (x86)\Microsoft\Edge\Application\msedge.exe`. Screenshots: add `--hide-scrollbars --window-size=393,852 --virtual-time-budget=12000 --screenshot=<abs path OUTSIDE repo>`; pick the theme with `localStorage['sb:theme'] = '"dark"'` (or Auto + the OS setting) rather than `--blink-settings` (headless does not paint vector map tiles; UI and overlays do paint). Python checks: `tools/test_precache.py` (offline shell) and the data / collector tests `tools/test_*.py`, each `python tools/test_x.py`.

## Acceptance checklist (lead verifies at integration)
Boot with no console errors; nearby list populated from live data; stale pill logic; sheet drag/detents; theme Auto/Light/Dark switch updates map style + markers; Routes to station flow (all 3 modes, no location needed); route toggles; directions with sidewalk walking and road-following bus legs and clock times; offline shell; all unit tests green; Lighthouse-style a11y spot checks; no file > 400 lines; no leftover v1 globals.

## v2.1 features (My Routes, custom routes, journeys, route hours) — contract
Lead already landed: new state fields (state.js), `core/visibility.js`, `core/custom.js`, the
`myroutes` tab id (router TABS = nearby, routes, myroutes; index.html tab button), main.js map sync via
`mapVisibility`, empty per-feature CSS files, stubs (`ui/views/myroutes.js`, `core/schedule.js`,
`data/service.json`) and their sw.js PRECACHE entries (cache `sb-v2-3`). Code against what is below.

### New state (state.js)
```js
service: {}                 // data/service.json, {} when missing (static)
timetable: null             // data/timetable.json (cleaned), loaded lazily when a route or stop page first opens (data/timetable.js watchTimetable; Scheduled station times, 2026-11-20)
landmarks: []               // data/landmarks.json map labels [{name, lat, lon, tier, kind, osm}], [] when missing (static, 2026-10-13)
routeOrder: [rid]           // persisted. Map draw priority, first = drawn on top. May be partial/empty.
customRoutes: [{id, name, rids:[rid], highlight:[rid]}]   // persisted. My Routes sets.
activeCustom: id|null       // persisted. Applied custom route (its complement is in hiddenRoutes).
prevHidden: [rid]           // persisted. hiddenRoutes before the custom route was applied.
favStops: [stopId]          // persisted. Favorite stations.
journey: null|{rids:[rid], label:string, kind:'plan'|'station'}   // NOT persisted. "Only show relevant routes".
```

### core/visibility.js (lead; everyone uses it, never re-derive visibility by hand)
```js
effectiveHidden(state): rid[]      // journey ? every route not in journey.rids : hiddenRoutes
isVisible(state, rid): boolean
activeCustomRoute(state): custom|null
mapFocus(state): rid[]|null        // route view [routeId] > (journey or a trip: null) > routeFilter.ids > active custom highlight > null
drawOrder(state, focus?): rid[]    // focus first, then routeOrder, then data order; top-most first
tripRoutes(state): rid[]|null      // the trip in progress (journey kind 'plan'): its bus legs' routes, [] for a walk
mapHidden(state): rid[]            // on a trip: every route but the trip's (a walk: all); else effectiveHidden (2026-11-04)
busFaded(rid, focus, plan?): bool  // other routes in focus, or a drawn plan that does not ride it (2026-11-04)
mapVisibility(state): {hidden, focus, order}   // hidden = mapHidden; main.js passes these to drawNetwork / drawBuses
```
Lists (Nearby, stop, arrivals, route list) MUST pass `effectiveHidden(state)` wherever they used `state.hiddenRoutes`.

### core/custom.js (lead) — every function returns a store PATCH
`createCustom(state,{name,rids})->{patch,id}`, `saveVisibleAsCustom(state,name)->{patch,id}` (applied),
`updateCustom(state,id,{name?,rids?,highlight?})`, `toggleHighlight(state,id,rid)`, `deleteCustom(state,id)`,
`applyCustom(state,id)` (hiddenRoutes := complement, remembers prevHidden, clears routeFilter),
`clearCustom(state)` (restores prevHidden), `matchesCurrent(state,c)`, `visibleRids(state)`, `hiddenFor(state,rids)`,
`moveInOrder(state,rid,-1|1)` (routeOrder), `toggleFav(state,stopId)`, `cleanName(s)`.

### Map (C) additions
`drawNetwork({..., order})`: lines are stacked by `order` (index 0 on top); focused routes always above
unfocused. Include `order` in `networkSig`. When focus has 1-3 routes, draw small direction-of-travel
chevrons along each focused route (GTFS shape point order = travel direction), spaced in screen px,
recomputed on zoom, honoring reduced motion (static), never intercepting taps.

### data/service.json (built by tools/build_gtfs.py) and core/schedule.js
```js
{ generated:'ISO', feed:{start:'YYYY-MM-DD', end:'YYYY-MM-DD'},
  routes: { rid: {
    days: { mon|tue|wed|thu|fri|sat|sun: null | { first:'HH:MM', last:'HH:MM' /* may be >= 24:00 */, trips:int,
            buses:[24 ints] /* scheduled vehicles in service per local hour = max concurrent trips */,
            spans:[['HH:MM','HH:MM']], dep?:[first, gap, ...] /* 2026-11-09: departures at `at`, delta-coded service-day minutes */ } },
    exceptions: [{ date:'YYYY-MM-DD', type:'removed'|'added', days?:dayKey, hours: null | day entry (with buses + dep since 2026-11-09) }],   // calendar_dates in feed window
    at?: stop_id,   // 2026-11-09: the reference stop of the dep lists (the stop most trips leave from)
    posted?: { days:[dayKey], hours:[['HH:MM','HH:MM']], windows:[{from, to, every:int|[min,max], set?:true}], last?:'HH:MM',
               from?:stop_id, text, breaks?:'academic' },   // 2026-12-08: the University's posted schedule (build_gtfs --posted)
  } },
  posted?: { source:'https://safety-security.uchicago.edu/...', checked:'YYYY-MM-DD' } }
// with --posted (the deployed site), a posted route's days carry the posted hours as first / last / spans and bus counts
// only inside them; its trips (dep, timetable.json) follow the posted days, set times and final departure
```
```js
// core/schedule.js (pure; Chicago local time; never throws; null/[] when no data)
routeService(service, rid): object|null
dayKey(unixS): 'mon'..'sun'                         // America/Chicago
hoursOn(service, rid, unixS): {first, last, label:'7:00 AM to 11:30 PM', exception?:'removed'|'added'}|null   // that date, exceptions applied
weekSummary(service, rid): [{days:'Mon-Fri', label:'7:00 AM to 11:30 PM'}|{days:'Sat', label:'No service'}]   // no dash characters in visible text   // groups equal days
busesByHour(service, rid, dayKey): [{hour, buses}]  // only hours with service
upcomingChanges(service, rid, unixS, horizonDays=30): [{date, label:'Thu, Nov 26', text:'No service'|'Extra service'}]
serviceHoursAt(service, rid, unixS): {hours, dayKey, yesterday}|null   // the service day's hours (after midnight: yesterday's while in its tail; 2026-10-11)
isScheduledNow(service, rid, unixS): boolean|null
scheduledUntil(service, rid, unixS): 'HH:MM'|null   // end of the window running now (may be >= 24:00; clock12 formats it)
// 2026-11-09, Schedule by hour (section "Schedule by hour on the route page" below)
scheduleDay(service, rid, unixS): {day, key, today, yesterday, exception?}|null   // the bars' and the list's day
hourBuses(day): [{hour, buses}]                     // busesByHour of one day entry
departures(day): number[]                           // dep decoded: sorted service-day minutes ([] when missing / junk)
hourlyHeadways(deps): [{kind:'every'|'about'|'trips'|'none', from, to, min?, n?}]
headwayLine(seg, fmt = clockMin): {text:'Every 30 min', when:'7:00 to 10:00 AM', say:'Every 30 minutes, 7:00 to 10:00 AM'}
// core/time.js clockOfDay(min): the device's 12 / 24 hour clock for a timetable minute (no zone shift)
// 2026-11-09 follow-up, the times table: scheduleTabs(service, rid, unixS): {tabs:[{id, label, keys, day, today, yesterday,
//   note, next}], selected, key}|null; hourRows(deps): [{h, times}]; nowMinute(deps, localMin, yesterday, allDay?);
//   nextDeparture(deps, now): minute|null; allDay(day); core/time.js clock24()
```

### Ownership for v2.1 (in addition to the table above; never edit files you do not own)
| Agent | Owns |
|---|---|
| SHELL | index.html, main.js, ui/router.js, ui/components.js, ui/sheet.js, ui/actions.js, css/tokens.css base.css sheet.css components.css, ui/views/alerts.js, ui/views/about.js, tests/ui-shell-*, tests/e2e* |
| MAP | map/*.js (incl. map/favorites.js), css/map.css, tests/map-* |
| ROUTE | tools/build_gtfs.py, web/data/service.json, data/static.js, core/schedule.js, ui/views/route.js, css/route.css, tests/data-static.js, tests/route-* + route.test.html |
| ROUTES | ui/views/routes.js, css/routes.css, tests/routes-* + routes.test.html |
| MYROUTES | ui/views/myroutes.js, ui/views/myroutes-swipe.js (swipe-left action tray: Details / Edit / Delete; a full swipe never runs an action), ui/views/stop.js, css/myroutes.css, tests/myroutes-* + myroutes.test.html |
| JOURNEY | ui/views/directions.js, ui/views/pick.js, ui/views/nearby.js, ui/views/tripinfo.js (trip-timing helpers, not a view), css/journey.css, tests/journey-* + journey.test.html |
| MONITOR | monitoring.md, tools/monitor.py |
| lead | state.js, core/visibility.js, core/custom.js, sw.js, docs/ARCHITECTURE.md, css/views.css (frozen: override in your own css file) |
New view files must be added to main.js VIEW_IDS and sw.js PRECACHE: ask the lead in your report.

### Settings + bus-near notifications (v2.1b)
State (state.js, persisted): `notify: {stopId|null, rids:[] /* empty = any visible route */, twoStops, oneStop, minutes /* 0 = off, else alert at <= N min */, liveActivity /* iPhone app only */, inApp}`; `cleanNotify`, `NOTIFY_DEFAULTS`.
```js
// core/notify.js (SETTINGS; pure, shared later by the iPhone app's native layer)
stopsAway(state, stopId, rid?): [{rid, tripId, vehicleId, stopsAway:int, etaS:unixS|null, nextStopId, nextStopName}]  // from buses + trips + routeStops; loops wrap
dueAlerts(state, prevFired:Set<string>, nowS): {alerts:[{key, kind:'twoStops'|'oneStop'|'minutes', title, body}], fired:Set}   // dedup per trip+kind
liveStatus(state, nowS): {title, minutes, nextStop, stopsAway}|null   // what a lock-screen Live Activity would show
dueAlerts(state, fired, nowS, {tripOn, polling})   // 2026-10-13: nothing while tripOn; data down -> ONE {kind:'delayed'} per outage
tripAlerts(p, state, fired, nowS, {polling}): {alerts:[{key, kind:'board2'|'board1'|'boardMin'|'off2'|'off1'|'delayed', title, body}], fired}
tripAlertsOn(p, state): boolean   // a started trip (not arrived) with notify.trip on
```

### Map labels: building and place names (2026-10-13, owner: "the buildings on the maps should also have their names like Google maps. Not every building, but highly trafficked ones and prominent off campus locations relevant to the bus coverage", "UChicago dorm buildings")
Curated in `tools/landmarks.json` (label, tier, kind, optional `until`; order = priority): the buildings the stops are named after, every UChicago dorm, libraries, dining commons, the medical campus, the busiest academic buildings, and the off-campus places the shuttles serve (Harper Court, Hyde Park Shopping Center, the groceries, the Metra and Green Line stations, the Museum of Science and Industry, the Obama Center, Gleacher Center ...). `tools/build_landmarks.py` resolves each to its OpenStreetMap feature (never a typed-in coordinate: the exact OSM name in places.json, or an explicit OSM object) and checks it (within 800 m of a stop, no dashes, no duplicates; `tools/test_landmarks.py`) into `web/data/landmarks.json` (`l = [label, lat, lon, tier, kind, osm, until?]`, ~7 KB, precached). `data/static.js cleanLandmarks` loads it (optional) as `store.landmarks`; `MapApi.setLandmarks` hands it to `map/landmarks.js`.
`map/landmarks.js` draws them in the Leaflet pane `sbLabels` (z 410: above the route lines 390-402, below stops 420, buses and the trip markers; basemap text would sit under every Leaflet overlay, so the colored lines cut through its letters). After each move / zoom and each time the basemap has placed its own names (`basemap.onIdle`), labels are placed greedily in priority order (`placeLabels`, pure): centered on the building, else one of 8 sides at 4 px, else at 14 px (never farther: a name stays by its building); a spot must fit the view and cover no placed label and no stop circle, and preferably no basemap street or place name (`basemap.textAt`, MapLibre queryRenderedFeatures; only tier 1 may settle on basemap text); no spot = left out until you zoom in. Tier 1 from map zoom 14.5 (the app opens at 15), 2 from 16, 3 from 17 (2026-10-14, owner: the detailed names a little closer in); `until` hides a group name ("Max Palevsky Commons") once its buildings' names show. Text only, bold, light #2c4a66 / dark #bcd0e2 with a halo and a faint plate, `aria-hidden`, `pointer-events: none` (taps reach stops), hidden while a zoom animates. The basemap's own campus names (`sb_poi_campus`) now start at map zoom 18 and skip any name a landmark shows. The raster fallback has OSM's own names. iOS: the same file and placement rules in MapScreen (ios/README.md "Map labels").
2026-10-14 (owner): Burton-Judson Courts, International House and Vue53 (kind `housing`, off-campus apartments) are tier 1; Burton-Judson now comes before Granville-Grossman Commons, whose label 100 m away took its spot at zoom 14.5 to 15.5 (it showed in 30 of 55 test views, now 39; Granville-Grossman's name now starts at 15.75 there instead of 15).
Easter eggs (2026-10-14, owner: custom names "that pop up on the map if zoomed in very close"): `easter-eggs.json` at the repo root, `"address": "nickname"` (or `"Place name, address"` when places share one) plus `zoom` (17.5). The build (`tools/build_landmarks.py`, also run by every Pages deploy, keeping the committed file on failure) resolves each address in places.json, gives every label of that place (its OSM name: Max Palevsky's group name and its Central building) the nickname, and adds a tier 3 label for a place that had none (Chipotle on 53rd); output `eggs = [[index in l, nickname]]`, `egg_zoom`. A bad egg is skipped with a warning, never the labels. `cleanLandmarks` attaches `egg` / `eggZ`; `labelText(x, zoom)` draws the nickname from that zoom on, the name below it. Nothing goes into place search (places.json is untouched), so search speed cannot change; the swap is one comparison per label per refresh.
2026-10-15 (owner edits the file on github.com): a bare address shared by several places means the one already labeled (`find_place(..., labeled)`: 1330 E 53rd St = Vue53, not its garage; 1116 E 59th St = Harper Library, not Harper Cafe); with two labeled, the build still asks for "Place name, address". The **Map names** workflow (`.github/workflows/landmarks.yml`, on a push that changes easter-eggs.json, tools/landmarks.json or the build) rebuilds web/data/landmarks.json, commits it to main when a name changed (`build_landmarks.py --differs` ignores the build time; GITHUB_TOKEN, so no other workflow starts) and lists every nickname used and skipped in its summary: the iPhone app bundles the committed copy. Tests no longer fix the count of tier 3 names or nicknames.
Hidden stops (2026-10-15, owner: Aba at 302 N Green St in Fulton Market, the stop "inaccessible and invisible and not searchable in the system"): tools/landmarks.json `hidden_stops` count only for the build's 800 m checks; nothing of them is written (not in stops.json, route_stops.json, places.json or landmarks.json, tested), so the map, search, planner, `core/coverage.js` (Directions still refuses Fulton Market as a destination), iOS and the collector never see them. Aba itself is a curated tier 3 `ref` label (node/6256520187) with an `address`, which `ref_places` adds to the easter-egg places. The build's console output no longer crashes on an emoji nickname on Windows.
Easter-egg places may sit on basemap text (2026-10-15, owner: the Fulton Market nickname "disappears after appearing for a second"): labels are placed on `moveend`, then again when the vector basemap goes `idle` with its street and place names (`textAt`); a tier 2 or 3 name with no spot clear of them was dropped, and in Fulton Market there is none. `placeLabels` now lets a candidate with `textOk` (any label with an `egg`, its own name and its nickname) take the best spot clear of labels and stops, like tier 1; it still prefers a clear one. iOS has no street-name check (MapKit does not say where it draws them), so it never had this.
A nickname for a place inside a labeled building (within 15 m of its label, e.g. a cafe whose address is the building's) goes on that label instead of being skipped (2026-10-15: 5500 S University Avenue, Fairgrounds Coffee's address, nicknames Campus North).

### Settings > Credits (2026-10-16, owner: "At the very bottom of the settings menu, create a button that will expand a list of Credits")
The last item of Settings: a `Credits` row (`.st-credbtn`, `aria-expanded` / `aria-controls`, 44 px, chevron turns
down) expands `#st-credits` in place (`data-st="credits"` in settings.js onClick, focus stays, nothing stored:
collapsed on every open). Content = `CREDITS` in `ui/views/settings.js`, groups App / Maps / Search / Bus data, each
line `[text]` or `[text, url]` parts (text through `esc()`, links `target="_blank" rel="noopener"`, https):
App made by blobberus; OpenFreeMap tiles and style (OpenMapTiles schema); OpenStreetMap contributors (ODbL) for map
data, buildings and place names; the OpenStreetMap tile servers as the backup map; Leaflet (BSD-2-Clause), MapLibre
GL JS (BSD-3-Clause), MapLibre GL Leaflet (ISC); OSRM and Valhalla on FOSSGIS servers for walks; the on-device place
list from OpenStreetMap through the Overpass API (tools/build_places.py); Photon by komoot; Passio's public
GTFS-Realtime feeds and GTFS schedule; the collection (the same feeds every 10 s; "Data research is currently in
progress": no link to the data repo for now, owner 2026-10-16). Never a UChicago, University, UGo or administration name (owner; tested).
Same facts as About's shorter credits. iOS: SettingsView `creditsSection` (a DisclosureGroup in the last section,
its own list: Apple Maps for the map and walks instead of the web map stack).

### Lines by Time (2026-10-18, owner: "Add a clock symbol next to the settings button ... Select a time to check when certain lines will be active")
- Entry: `#timeBtn` (clock, 44 px, `data-action="time:open"`, `aria-expanded` follows the menu) left of the gear in the
  search bar. The menu is the Settings card (`ui/settings-overlay.js`, now with opts `title`, `kind` (data-kind on the
  root), `start` (a head button, here Cancel) and `end` (label + action, here Set time; default Done = close)),
  `overlayKind()` says which menu is open; the gear and the clock swap one for the other. Back / Escape / scrim close it.
- Content `ui/views/timepick.js` (loaded through main.js VIEW_IDS, optional; registers `time:open` only): Date (month +
  day wheels, no year; the day wheel follows the month, February 29 days) above Time (hour, minute, AM / PM), wheels from
  `ui/wheel.js` (spinbuttons: arrows, Page Up / Down, Home / End, a tap on a row, swipe with scroll snap; a column's own
  animation never changes its value). Under the clock the owner's sentence (`TIME_DESC`), then a live result (count +
  chips, `aria-live`), a note when a trip is in progress (Set time ends the journey so the lines can show), the
  disclaimer (`TIME_DISCLAIMER`: timetable estimate, holidays / breaks / events / detours / weather / service changes,
  scheduled night lines that send no bus, unofficial) and last `OFFICIAL_HTML` (phone + official transportation page).
  Defaults: the time already applied, else now (Chicago).
- Logic `core/timeactive.js` (pure): `pickedUnix` (the year = the next time that month / day comes, today included;
  Feb 29 in other years = Feb 28; `chicagoUnix` handles DST), `linesActiveAt(service, routes, at)` =
  `core/schedule.js isScheduledNow` per route (spans, the previous day's after-midnight tail, calendar exceptions), plus
  `outsideFeed` + a note when the date is outside `service.feed` (weekly pattern, no holidays). Kit: `TimeActive`.
- Applying (`core/custom.js applyTimeView`): `store.timeView = {at, name: "Lines active at Sat Oct 24, 9:30 PM", rids,
  before: {hiddenRoutes, activeCustom, prevHidden}}` (never persisted, not in My Routes; state.js saves `before` while it
  is on), `hiddenRoutes` = everything else, `activeCustom` null, journey and station filter ended. The context bar shows
  "Lines active at <time>" + Clear (`time:clear` = `clearTimeView`, which restores `before`, an applied custom route
  included); the Routes list's bar says "Showing <name>" + Clear. Deselecting (or adding) a line: main.js runs
  `settleTimeView` on every hiddenRoutes change, which drops the name and keeps the lines (then "Make this a custom
  route" is offered, as for any hand-made selection). Show all / Hide all / Show running / applying or saving a custom
  route end it. No line scheduled: `TIME_NONE` in the menu and as a toast, nothing changes.
- Tests: `tests/core-timeactive.js` (core.test.html), `tests/timepick.test.html`, e2e "lines by time".

### Beta feedback (2026-10-13, owner)
Web since 2026-11-05 (glass transfer): the map feedback button is a 44 tinted glass circle 8 under the Settings circle
(`#feedbackBtn` inside `#topbar`; solid tint while a chip shows, hidden at the full detent, focus goes to Settings when
it disappears) and its panel is the Settings sheet's shell; behavior, words, memory and ping rules are unchanged (see
"Glass redesign: shell contracts" and docs/redesign/NOTES-glass-web.md). The look described below (under the locate
button) is the iPhone app's and the pre-glass web's.
`ui/feedback.js`: `FEEDBACK_URL` (the only place the Google Form address appears), `feedbackLinkHTML()` (a real `<a target="_blank" rel="noopener">`, never window.open after an await), the words the feedback prompts share, and the given-feedback memory (below). Settings starts with "Beta feedback" (`views/settings.js feedbackHTML`). The map's feedback button (below) is the only prompt; nothing in ui/feedback.js runs at boot.
- Welcome popup: REMOVED 2026-11-04 (owner: "Stop the give feedback sign on every login to pop up. Keep the feedback
  button on the map screen."). It was a native `<dialog>` ("Welcome to the beta version of Straight Bussing!", Cancel /
  Go to Feedback) that main.js opened after the first render: once per browser session from 2026-10-13, at most once a
  week from 2026-11-02, never after feedback. Gone with it: `showWelcome`, `maybeShowWelcome`, `welcomeAfterPaint`,
  `welcomeDue`, `sessionStorage` `sb-welcome-seen` (it was also the tests' seam), the `.v-welcome*` CSS, and every write
  to `localStorage` `sb-welcome-log` (`{shown, feedback}`). That log is now only read: a form opened before 2026-11-02
  (its `feedback` date) still counts as feedback given. privacy.html (effective November 4, 2026) says an old browser may
  still hold those two dates; About no longer mentions a popup. Tests: tests/feedback-app.js (the real app: a first visit
  in live and demo mode, the desktop phone frame, a reload, a visit a week after the old popup last appeared, feedback
  given before 2026-11-02: no popup, and the button appears or stays gone as it should), feedback-shared.js (nothing of
  the popup left in any precached file). sw sb-v2-84.
- 2026-11-02 (owner: "Make the feedback request notification a little more noticable (using different colors etc).
  Emphasize how it would be very helpful. Would it be possible to make this request only occur every once in a while
  and not every time the user reloads the site?" and "In the settings menu, the beta feedback should also be more
  prominent"): one look for the Settings card and the map button's panel (and, until 2026-11-04, the popup): the accent
  tint `--accent-bg` (tokens.css: light #d9e7f8, dark #223042; never the green live color), `FEEDBACK_ICON` (speech
  bubble, white on an `--accent-fill` disc, aria-hidden), the bold ask `FEEDBACK_LEAD` "Your feedback would be very
  helpful.". Settings: "Beta feedback" stays first; a tinted card with the icon + ask, `FEEDBACK_LINE`, Give feedback as
  the card's primary button, the privacy note. Tests: tests/feedback-shared.js (wording, the memory, contrast in light
  and dark, Settings card, privacy wording). sw sb-v2-81.
- The map's feedback button (2026-11-02, owner: "Add a small notification button (still noticable) under the
  navigation arrow button under the right side of the search bar. This notification should ping every once in a
  while. Pressing it should reveal a menu that looks similar to the settings overlay menu which explicity requests the
  user for feedback. Put a notification under it that if the user gives feedback, the notification button will
  disappear. The app should remember if a particular user has already given feedback (or pressed the link).
  Alternatively, underneath the send feedbakc button, there should be a smaller less noticable button which can say: I
  already gave feedback. Which will silence the notification entirely. A silenced notification will entirely remove
  the button from the navigation screen."). `ui/feedback-button.js`, `#feedbackBtn` in index.html (`hidden` until the
  module, imported by main.js after the first render, shows it):
  - Look (css/base.css `.fbfab`): the locate button's 44 px size and `--r-control` shape, 8 px under it, hidden with it
    at the full detent; the accent tint `--accent-bg` (the feedback card's color, never green) with the speech bubble
    in `--accent` (4.3:1 light, 4.7:1 dark, a graphic needs 3:1) and a 10 px `--accent` badge dot ringed in the tint.
    Accessible name "Give feedback", `aria-haspopup="dialog"`, `aria-expanded` follows the panel.
  - Ping: two soft ring pulses on the badge (`PING_MS` 2.6 s, transform + opacity), the first `PING_FIRST_MS` (20 s)
    after start, then every `PING_EVERY_MS` (3 min), at most `PING_MAX` (4) per page load. A due ping waits
    (`PING_RETRY_MS` 15 s) while a trip is in progress, the sheet is at the full detent, the overlay or any dialog is
    open, a text field has focus, the page is hidden or the Add to Home Screen card is open (since 2026-11-09)
    (`pingBlocker`, pure; `nextPingIn`, pure). Reduced motion: no
    class is added (and base.css stops the animation): only the static badge.
  - Panel: the Settings overlay shell (`openSettingsOverlay` kind `feedback`, title "Beta feedback", Done; Back,
    Escape, Done or a scrim tap close it (the scrim also covers the button, so tapping it again closes the panel;
    `open()` toggles for keyboard and script callers); focus returns to the button): the tinted card
    with `FEEDBACK_ICON`, `FEEDBACK_LEAD`, `FEEDBACK_BODY`, the primary "Send feedback" (`feedbackLinkHTML`, the form in
    a new tab), under it `FB_GONE` "Once you give feedback, the feedback button on the map disappears.", then outside
    the card the quiet text button "I already gave feedback", then `FEEDBACK_NOTE` + `FEEDBACK_IN_SETTINGS` in fine
    print (2026-11-04: `WELCOME_BODY` / `WELCOME_NOTE` renamed with the popup gone, same words).
  - Memory (`ui/feedback.js`): `localStorage` `sb-feedback-done` = `{how: "gave" | "silenced", at}`. Opening the form
    anywhere (Send feedback, Settings > Give feedback: `noteFeedbackOpened`) records "gave", "I already gave feedback"
    records "silenced" (`markFeedbackDone`; "gave" always wins); a form opened before 2026-11-02 (the old popup log's
    feedback date, read only) counts as "gave". `feedbackDone()` set = the button is removed at once (bus
    `feedback:done`), in other open tabs too (`storage` event) and on every later visit; Settings > Give feedback always
    stays. Storage blocked: remembered for the rest of the page load. A toast confirms ("Thank you for helping. Give
    feedback stays in Settings." / "Feedback button removed. Give feedback stays in Settings."); focus moves to the
    locate button.
  - Shown in live and demo mode. Test seam: `sessionStorage` `sb-feedback-btn-off` = "1" (e2e.js, e2e-demo.js);
    tests/feedback-button.js (rules, schedule, reduced motion, panel, both choices, reloads, other tabs, blocked storage,
    CSS in light / dark, the real app) and feedback-app.js clear it. iOS: the same button (RootView `FeedbackButton`,
    `FeedbackSheet`, UserDefaults `sb.feedbackDone`), ios/README.md. sw sb-v2-82.

### You on the trip map + trip alerts (2026-10-13, owner: "the Current Trip map should show the user's location in the current trip's location (especially for bus routes). Make this sync to the notification center's get off in X stops")
ONE evaluation of the followed trip per data change, `core/tripprogress.js tripNow(state, nowS)` (memo: same journey,
buses, trips, user, stops, routeStops, feed fields and `now` within `TRIP.MEMO_S` 10 s), feeds the Current trip card
and timeline (ui/views/tripprogress.js), the map (ui/tripmap.js) and the alerts (ui/notifier.js): they can never show
different stop counts. One wording, `core/tripyou.js`: `offText(stopsLeft, alight)` "Get off here: X" / "Get off at the
next stop: X" / "Get off in N stops: X" (card, alert title, Settings line), `offShort` for the map label, `legStatus(leg)`
(before boarding "Bus 101 is 2 stops away" / "is approaching X" / "is at X"; on board offText).
```js
// core/tripyou.js (pure; iOS Kit TripYou.swift ports it 1:1)
YOU = {FAR_M:300, GPS_ACC_M:100, NEAR_BUS_STOPS:3}
tripYou(p, state): null | {phase, active, lat, lon /* null = unknown, no marker */, source:'bus'|'gps'|'stop'|null, onBus, far,
  vehicleId, label, busLat, busLon, stopsAway, stopsLeft, board, alight, target:{id, name, lat, lon, role:'board'|'alight'|'dest'}|null,
  frame:[[lat, lon]...], text}
// on the bus: the bus position (onBus), unless your accurate GPS is > FAR_M (+ accuracy) from it: your GPS, far:true
// ("Your location is not near Bus 101. Stop counts follow the bus." on the card); walking: your GPS; waiting: GPS, else
// the boarding stop (source 'stop', drawn dashed "You (est.)"); arrived: GPS; target = boarding / alighting stop /
// journey.dest (planJourney writes it)
```
Map (`MapApi.setTrip(you)`, `MapApi.inView(points)` -> true/false, null when the sheet covers the map): on the bus an
accent ring + "You" pill on the bus marker itself (it glides with the bus) and the GPS dot steps back (`.sb-you-onbus`);
a marker of its own when the bus is not drawn or for the boarding-stop guess; labels "Board here" and the get-off
count `offShort`, under their stops (the destination pin and the You pill sit above their points). `ui/tripmap.js startTripMap(store, map)`: follow camera
on at Start and via the locate button during a trip (`recenter`), off when the rider drags or zooms; frames
`you.frame` on a phase / leg change or when a framed point leaves the view (not within 2 s of the last fit), waits
while the sheet covers the map and frames on the next `sheet:inset`.
Alerts: `notify.trip` (default true, Settings > Bus alerts "Trip alerts"); the 2 stops / 1 stop / minutes / in-app choices
time station and trip alerts alike and show without a station. Keys: board kinds per (trip, leg, followed vehicle),
off kinds per (trip, leg) (a trip id roll never repeats them). Station alerts pause while `tripAlertsOn` (Settings
status "Paused during your trip: alerts follow your trip's bus."). Live data down by the feed's own evidence (a failed
poll, or a fresh poll of a feed older than 5 min; never data that only aged while polling paused): one "Live data delayed" alert per outage (requirement conversion to appstore.md section 7).
System notifications end with " Unofficial."; Start asks for notification permission once (`Notification.permission`
'default', from the tap). Polling stays on in a background tab when a station or a trip with trip alerts is armed and
notifications are allowed (`startNotifier().background()`).
Web: `ui/notifier.js` (SETTINGS) watches the store while the page is open and delivers ONE alert per trip + kind (2026-10-10, `deliveryFor({front, perm, inApp})`): the in-app banner (bus 'toast') while the page is visible and focused, a silent browser Notification (service-worker `showNotification` fallback) while it is in the background and the user allowed them; a notification that cannot show falls back to the banner; the "In-app alerts while open" switch turns the banner off. `startNotifier(...).background()` (station set + permission granted) makes main.js keep polling in a background tab (`startLive` keepAlive). Settings wording follows iOS (permission lines "Alerts show as a banner while you use the app, and as a notification while it is open in the background." / "Notifications are off" + why; footer "Alerts work only while Straight Bussing is open; ..."); it never claims to work once the page is closed. Settings is a modal overlay (`ui/settings-overlay.js`, SETTINGS) opened and toggled by the top-right gear (action `settings:open`): it lifts the sheet to "full" and covers the WHOLE sheet (grab, title, tabs: owner wants nothing of Plan Trip to look like part of Settings), a scrim (`.sto-scrim`) dims what is still visible behind it and closes Settings on tap, the sheet header and content are inert; "Done" top right; also covers the bottom navigation (`#tabs` inert, `navBottom` in `overlayBox`); closes on Escape / navigation / the sheet leaving full, traps focus and restores the previous detent. View id `settings` is a compatibility shim only.
| SETTINGS | ui/views/settings.js, ui/settings-overlay.js, ui/notifier.js, core/notify.js, css/settings.css, tests/settings-* + settings.test.html |
| IPHONE | `conversion to appstore.md`, docs/IOS.md, docs/APPSTORE.md |

### Heading cone on the location dot (2026-10-14, owner: "the tracking dot should have a direction based on the user's heading")
`ui/compass.js createCompass({onHeading})` (main.js owns it; tests `tests/map-compass.js` in map.test.html). Sources, best
first: the compass (iOS Safari `deviceorientation` + `webkitCompassHeading`, Chrome / Android `deviceorientationabsolute`
= 360 - alpha; a relative alpha is ignored), + the screen angle in landscape; else the GPS course (`coords.heading`) while
moving >= 1 m/s; else no cone (the plain dot). iOS 13+ shows the compass only after `DeviceOrientationEvent.requestPermission()`
inside a tap (Safari's "Motion & Orientation Access" prompt). One tap shows at most ONE system prompt (2026-11-02, owner:
"There are two requests for locations when the user decides to press share location/use my location ... If this is not
absolutely needed and can be completed with one notification to the user, do so"): main.js `askCompass()` calls
`compass.request()` synchronously from `locate()` (every tap that asks for the location) and the locate button only
when `mayAskCompass(store.locState)` (location already `granted`, so no location prompt can show in the same tap);
never at launch (`locate({auto: true})`), at most one request in flight, never again once readings come. So the first
share / locate tap shows the location prompt alone; a blocked or switched-off location (Settings > Stop sharing) never
reaches it. Since 2026-11-04 (owner: "The build no longer shows the user heading. Allow the app to display user
heading."; riders rarely tapped the locate button a second time, so the cone never appeared) the FIRST TAP ANYWHERE
once location works asks too: main.js `askCompassOnTap`, a capture-phase document click listener, once per page load
(`compass.request()` resolves granted / denied / error / skipped; an error, i.e. not counted as a tap, lets the next
tap try again). That tap's only system prompt is the motion one; iOS keeps the answer for the session. Without the compass the cone still follows the GPS
course while moving. Android / Chrome need no prompt for the sensors. Test: `tests/e2e-locprompt.js` (e2e.test.html). On while location sharing is on
(`start` after a fix, `stop` in `stopLocation`), listener off while the page is hidden. Readings never enter the store:
coalesced to one per animation frame, passed on only on a turn >= 2 deg or a width change, straight to
`MapApi.setHeading(deg, spread)`. Width = 2 x the compass's stated error, 40..120 deg (60 when the source gives no
accuracy; a negative accuracy means no heading, as in CoreLocation, whose values iOS Safari passes on). The map turns the cone the short way round (`geometry.unwrapDeg`,
0.15 s, none with reduced motion); the cone hides with the dot (on the bus, no location). Nothing is stored or sent
(privacy.html "The way you face"). iOS: ios/README.md "Heading cone".

### Alerts that name a route by Passio's own id (2026-10-16, DC-009, rider safety)
Passio's service alerts can name a route by its internal id, which is the GTFS `shape_id` of that route's trips (the
North alert of 2026-10-14 named 38734; North is route 1075). `tools/build_gtfs.py` `route_aliases` adds each route's
shape ids to `routes.json` as `alias_ids` (left out: a shape two routes share, or one equal to a route id), and
`data/static.js` keeps them as a clean string list. `core/arrivals.js` `alertRouteIds(alert, routes)` is the one mapping
from an alert to routes: an informed route id that is a route, else the one route listing it as an alias (two: neither),
unknown ids dropped. Users: `views/route.js` renderService (Schedule changes), `views/alerts.js` operatorAlerts with a
route (only alerts tied to no known route, so an unmatched one is never lost on route pages) and the Alerts list chips.
iOS: Kit `Route.aliasIds` (StaticLoader decodes `alias_ids` leniently: a bad list never costs the route),
`Arrivals.alertRouteIds`; App RouteDetailView.routeAlerts, AlertsView chips, OperatorAlerts / NoBusHelp `untiedOnly`.

### Destinations farther than 800 m from a stop: a note, then the trips (2026-10-15, owner)
First "If a search query for destination doesn't have a proper stop or address within range, say: Sorry, ...", then
the same day "Change the 800m+ distance restriction to telling the user about the constraint, but still giving a method
to reach the location. Under the notification, state: Straight Bussing recommends changing to another mode of
transportation after arriving at the closest destination. Then proceed to give the trip methods underneath like before."
`core/coverage.js` `covered(state, point)`: a stop, or within `COVER_M` = 800 m (straight line) of a stop some route
serves (`routeStops`); always true before the schedule loads or for a point without coordinates. Directions: search
and planning are as before (every place is suggested; the planner's 1600 m end walk, else walk the whole way). When the
destination (set any way: search, Swap, My location) is not covered, the results start with a `role="status"` note
(`coverNoteHTML`, `.v-note.v-cover`): `COVER_TEXT` ("Sorry, Straight Bussing only covers locations within 800 m of the
campus shuttle routes.", the owner's sentence without "UGo", his choice) and under it `COVER_ADVICE`, then the trip
options (after the trip bar and the stale warning). The start never gets the note. Current trip's and Routes to
station's place searches are unchanged. About a third of places.json (638 of 1,921) is outside. iOS: Kit
`Coverage.swift` (`text`, `advice`), DirectionsView `coverNote`.

### Custom routes interaction (2026-10-08)
Tap a custom route row = show it on the map / stop showing (`mr:toggle`, no navigation). Swipe left (or the row's "More" button,
`mr:swipe`) = action tray Details (`mr:details`, no apply) / Edit / Delete. Every delete goes through `ui/confirm.js`
`confirmDialog({title, body, confirmLabel, danger})` -> Promise<boolean> (native `<dialog role="alertdialog">`, Cancel focused,
Escape / backdrop cancel; settles from the button itself, not the async close event).

Saved routes always listed (2026-10-17, owner: "Hidden routes in the my routes folder should still display if they are
not running"): a custom route's detail lists every saved route (the list never filtered by running or visibility;
checked in the real app with demo buses and a 15-route set, 2 hidden). Each row now says why there is no bus:
`savedRouteStatus` = live buses / Scheduled, no live location / `restingText` ("Not running now · Scheduled from
4:00 PM today" from `core/schedule.js` `nextStartToday`, "No more service today", "Not running today"), plus
"Hidden on map" (or "Not on this trip" in a journey) when hidden; a hidden route shows no arrival time. Never a live
time without a bus. core/visibility.js still keeps hidden routes off the map and the arrivals. Also fixed: "2 buss
running". iOS: Kit `Schedule.nextStartToday` / `Schedule.restingText`, `CustomRouteLine`.

### 2026-10-09: stutter fixes, map credit, self-update
- Sheet geometry: the sheet element is always `--v-max` tall (offset and content padding use `--v-max`); `--v-full` depends only on
  the status pill (`--pill-h`, measured by a ResizeObserver in main.js). The context chip never changes the detent; it fades out at
  the full detent. Selecting / clearing a custom route moves nothing (0 layout shift at half and full).
- Map credit (`js/map/credits.js`, replaces Leaflet's attribution control): "OpenFreeMap · OpenMapTiles · OpenStreetMap" as links,
  no copyright sign; plain small text (no bubble, no (i) button: owner request 2026-10-09) at the bottom-left above the sheet
  (positioned by `setBottomInset`), shown at load and faded out for good after 5 s (held while hovered / focused), hidden at the full
  detent. Settings > About keeps the full credits (OpenStreetMap ODbL, OpenMapTiles, OpenFreeMap) so they stay findable, which the
  OSMF Attribution Guidelines ask for once the on-map credit disappears. `fitTo` uses `flyToBounds`.
- My Routes: rows are a fixed 64 px with a fixed-size check circle (`aria-pressed`); `ui/views/myroutes-patch.js` morphs only what
  changed (keyed rows, keeps drag styles, waits while a pointer is down or a tray animates); tap threshold 10 px in the row's own CSS
  px; only the tray's Details button opens 'customroute' (saving a new route returns to the list).
- `ui/update.js`: registers sw.js, checks for a new version when the app returns to the foreground, reloads in the background when a
  new worker takes control (an installed app could otherwise run old code for days).
- `tools/run_browser_tests.py` retries a page once, alone, when headless Edge's virtual-time mode stalls it (runner timeout with no
  results); the output says "(retried once after a runner timeout)". Pages with failing tests are never retried.

### 2026-10-09 (later): search speed + spelling, trip progress, tap outside
- Place search: `searchPlaces(q, {signal, exact, fetch, placesFetch})` -> `{items, error?, assumed?: {from, to, big}}`; Photon gets
  `assumed.to`; `exact` = as typed, Photon always (3+ letters), up to 8 results; cache keyed by query + exact. `localPlaces(q, {exact})`
  (sync, null until loaded). data/places.js: `findLocal(q, {limit, exact})` -> `{items, assumed?}`, `placesReady()`, `preloadPlaces()`;
  data/spell.js (weighted Damerau-Levenshtein corrections); ui/views/placesearch.js: `createPlaceSearch(onChange, {ms=250})` with
  on-device results on every keystroke and only Photon debounced; note "Showing results for X" + "Search for … instead" when the
  correction is big (actions dir:exact / nearby:exact / pick:exact). places.json v2 (p[8] other names); tools/place_aliases.json (72
  campus nicknames keyed by OSM id).
- Trip progress: `planJourney(o, toLabel)` -> `{rids, label, kind:'plan', to, t0, legs}`; core/tripprogress.js `tripProgress(journey,
  state, nowS)` (phases walk-to-stop / waiting / on-bus / arrived, followed vehicle, per-stop state + live ETA, missed-bus detection);
  ui/views/tripprogress.js `tripProgressHTML(state, now, {actionsHTML})`, rendered by nearby.js entryHTML when a trip is active.
- Map: `onMapTap(fn)` fires for taps on empty map (not layers, credits or controls; never after a drag); main.js lowers the sheet to peek.

### 2026-10-09 (evening): map view stays put, scrolling context bar
- Camera rule: only choosing a route moves the map (Routes list / route chips `route` + `route:open` -> `fitTo` its shape; a custom
  route; a trip plan; Routes to station; the locate button; a chosen place). Opening a stop (map tap, list row, `stop:open`) selects
  it without flying; a bus tap opens its route WITHOUT fitting (main.js `openRoute(rid, false)`). iOS `AppModel.push(.stop)` likewise.
- Context bar (`ui/contextbar.js`): text that does not fit scrolls Apple Music style (`startMarquee(el, {reduced})`, Web Animations
  on `.ctx-run`): rests `MARQUEE.restMs` (3.5 s) at the start, glides at `MARQUEE.pxPerS` (32) until an aria-hidden copy sits where
  the text began, loops; re-measured on draw and resize (ResizeObserver); mouse hover pauses; still (ellipsis) with reduced motion.

### 2026-10-10: empty live feed during scheduled service (rider safety)
Collected data showed the Passio feed fresh but empty from about midnight to 4:30 AM while service.json has the night routes
(North / South / East) in service until ~4:29 AM: the buses run without GPS, or service ends early; we cannot tell which. Wording
(web `core/operating.js` + iOS Kit `Operating`, same text):
- **Scheduled, silent** (`silentService`): pill (warn) "No shuttles are reporting live locations"; Current trip / Directions empty state
  "No live locations right now" + `silentText` ("The schedule shows the North and East routes in service until 4:29 AM and the South
  route until 4:25 AM, but no bus is sending its location, so we can't confirm they're running. Call 773.702.8181 before you rely on
  them.") + official link; stop cards "No live times right now"; stop view names only that stop's visible scheduled routes; Routes
  group "Scheduled, no live location" with rows "Scheduled until 4:29 AM, no live location" (also per route while other buses run);
  route detail status the same + one explaining line; My Routes rows and editor group likewise.
- **Nothing scheduled now** (fresh feed, no bus): "No shuttles running right now" (the honest case, unchanged).
- **Feed outage** (`liveUnknown`): unchanged ("Live times unavailable", "Live status unknown"); it wins over the rules above.
Hidden routes still prevent the "no shuttles" claim but are not named ("Some hidden routes are scheduled now, ..."). `renderRoutes`,
`listHTML`, `groupRoutes` (now `{running, scheduled, idle, hidden}`) and `renderEditor` take an optional `now` (tests).

### 2026-10-10: web parity with the iPhone app (ios/README.md "iOS has, web missing")
- **Routes list**: a "Not running" row adds today's scheduled hours (`routes.js idleText`: "Not running · Today 7:00 AM to
  11:30 PM", `hoursOn` label, nothing added on a no-service day), like iOS RouteRow.
- **Retry is the pill's first control** (owner 2026-11-03): `#pillRetry` sits at the pill's LEFT end with a fixed width. During a trip
  the context chip under the pill ends the trip with its right-hand "Show all"; when Retry succeeds the pill hides and the chip
  moves up into its place, so a Retry at the right end put "Show all" under the finger for a second tap. Now a tap at Retry's old
  spot lands on the chip's label, and main.js also ignores context-chip taps for `RETRY_GUARD_MS` (1 s) after a Retry tap
  (capture-phase guard). iOS: the same (`StatusPill` Retry leading, `AppModel.contextBarGuarded`). Test: e2e.js "Retry sits on
  the left". **Web since 2026-11-05 (glass transfer):** the compact banner keeps Retry in a fixed 84 x 44 slot at its leading
  edge and holds still for `RETRY_HOLD_MS` (2.5 s) after the last tap ("Live data is back." with Retry absorbing taps), so
  the trip chip never slides under the finger; that replaces the 1 s context-bar guard on the web ("Glass redesign: shell
  contracts", e2e "Retry tapped again and again during a trip").
- **Status pill** (`ui/pill.js`, out of main.js): `pillState(s, now, {bootS, graceS})` -> `{kind, icon, msg, retry, alert}` with icon
  `feed` (error) / `delay` (late, old) / `silent` (scheduled, no live locations) / `idle` (no shuttles); `createPill(els)`
  renders it into `#pill` (`#pillIcon` slot, aria-hidden) and keeps `--pill-h`. Words unchanged.
- **Bus alerts**: one delivery per alert (Settings section above).
- **Directions**: live updates re-plan through `core/throttle.js` `createThrottle(run, {everyMs, gate, now, later})` at most every
  `DIR_REFRESH_S` (8 s, iOS dirRefreshS) with one trailing run (the newest data is never dropped); skipped while the feed fails,
  deferred while a new-endpoint plan still refines; the picked card is kept by key and the map never moves. `directions.js`
  exports `liveReplan` and `deps.wallMs` / `deps.later` (test clock).
- **Demo mode** (`core/demo.js` DEMO = `?demo=1` exactly; nothing else turns it on, nothing is stored): main.js starts
  `ui/demo.js startDemo(store, startLive)` = `startLive(store, {intervalMs: 5000, fetch: demoFetch(store)})`; no banner since
  2026-10-11 (the status pill says "Simulated buses", see below); no notifier, no service worker registration; sw.js never caches
  `?demo` requests; storage writes stay in memory; Settings says "Bus alerts are off in demo mode: the buses are simulated."
  Tests: `tests/demo.test.html` (real app at index.html?demo=1, no stubs), `tests/data-demo.js`.
- **Accessibility**: the grabber is a slider (ui/sheet.js above); route detail stop buttons carry one label "Name, next bus in
  N min" / ", no prediction" (+ ", a bus is heading here, seen N min ago"), everything else in the row is aria-hidden.
- **Map**: `css/map.css` `--sb-accent` = `var(--accent-fill)` (light) / `var(--accent)` (dark), no separate map blue.

### 2026-10-11: web bug sweep (rider safety, offline shell, flaky tests)
- **No bus reports** (feed down, silent feed, nothing running): Current trip, stop, Routes, route detail (alerts not tied
  to a route) and Directions add `ui/views/alerts.js operatorAlertsHTML(state, now, {rid?, max=2})` ("From the shuttle
  operator", the alert in full, then "All N service alerts") before the official links. The live feed's standing alert
  gives a number to call when buses do not show. `alertBodyHTML(text)`: escaped text with phone numbers as `tel:` links
  (Alerts view too). The status pill offers **See alert** (`#pillAlert`, action `alerts:open`; `pillState().alert`) on
  the silent / no-shuttles pills when an alert is active, like iOS; never on a feed error (Retry).
- **Service day after midnight**: `core/schedule.js serviceHoursAt(service, rid, unixS)` -> `{hours, dayKey, yesterday}`
  (iOS Kit Schedule.serviceHoursAt). Route detail reads "Friday service 6:30 AM to 12:25 AM · Scheduled now" in a
  route's after-midnight tail (never "Today No service · Scheduled now"); the buses-by-hour chart follows that day.
- **Trip following** (`core/tripprogress.js`, ported back from the iOS sweep): the trip id alone never lends another
  vehicle's predictions to the planned vehicle; a planned vehicle on a new trip id past the boarding time (loops roll
  the id) is the bus you ride; the missed-bus note never promises a next bus that is not there and also shows on the
  walk to the stop. A stop's "Directions to here" / "From here" end a started trip (they used to re-target it).
- Routes to station rows: `pick.js walkShort(d)` "2 min walk (119 m) · North, East" (one middle dot).
- Demo mode: Settings shows no "Allow notifications" (alerts are off). A map that cannot load logs `console.warn`.
- Map: `patchStyle` drops the dark style's `fill-pattern: wood-pattern` (missing from the OpenFreeMap sprite; console
  warning, no woods) so the palette's wood color paints.
- Offline shell: PRECACHE gains privacy.html and support.html; `tools/test_precache.py` (also in `pages.yml`) keeps the
  list complete. Verified: with the server down, a profile that ran the app once serves /, privacy.html and
  support.html from the cache and boots the app.
- Tests: `ui/contextbar.js mountContextBar(el, store, {reduced?, frame?, cancelFrame?})` (frame scheduler seam; the
  marquee test measures on a timer because headless Edge can withhold animation frames for seconds); the e2e camera
  check ends earlier glides instead of waiting for them; `tools/run_browser_tests.py` fails tiles.openfreemap.org
  requests at once (PAC proxy; virtual time stands still while a fetch is pending, and slow tiles stalled e2e pages
  until the runner timeout). `map.test.html` keeps the network for its live style check.
- **Chicago time on every device**: `core/time.js clock()` formats in America/Chicago (the locale's 12 / 24 hour
  choice stays), `shortDate` / `sameDay` give the Chicago date and "today" for alert windows (Alerts, Settings) and
  About, so a phone elsewhere never shows "Arrive 4:37 AM" next to "6 AM to 11 PM" (`tests/zone.test.html` runs as a
  Los Angeles device via `zone-sim.js`; iOS Kit `TimeFmt.clock` / `LiveText.alertWindow` same). `map/geometry.js
  alongShape` drops repeated shape points first: a zero-length or one-point shape line never wins the line pick and
  sends a ride to the straight fallback (Kit Geometry.swift same). sw `sb-v2-34`.

### 2026-10-11 (owner decisions): demo pill, the next bus at the half detent, operator phone
Same spec for the iPhone app (another agent ports it to `ios/`). sw `sb-v2-36`.
- **Demo mode without a banner**: `#demobar`, `html.is-demo`, `--demo-h` and `--z-demo` are gone. The status pill is the one
  quiet, honest indicator: `ui/pill.js pillState(s, now, {bootS, graceS, demo})` -> `{..., demo:true, kind:'info', icon:'demo'
  (flask), msg: core/demo.js DEMO_PILL "Simulated buses"}` on every screen (a feed error or delay still wins); `createPill(els,
  {demo})` adds `.pilltap` (`data-action="demo:info"`, info mark; its `::after` makes the whole 44 px pill the target).
  `ui/demo.js` registers `demo:info`: `confirmDialog({title: "Simulated buses", body: DEMO_BODY + " Nothing you change in the
  demo is saved.", confirmLabel: "Show live buses", cancelLabel: "Keep demo"})` (ui/confirm.js gained `cancelLabel`, default
  "Cancel"); yes -> `demoDeps.go(exitDemoHref(location))` (reload without `?demo=1`). The simulated feed has no service
  alerts (owner, 2026-10-11: the pill is the one demo indicator; iOS DemoFeed matches). Demo state is still never stored.
- **Current trip order** (`ui/views/nearby.js`, regions `nearby-alert|trip|next|loc|alt|results`, patched from one table):
  1. the alert row, ONE line (`alerts.js alertBanner`: icon, "Service alert: <first title>" cut with an ellipsis, chevron; the
  full title is in its label); 2. the trip in progress (`entryHTML`: timeline + Trip steps + "Routes to station…", as before),
  '' with no trip; 3. **the next bus** (`nextHTML`): with location or a typed place, the nearest stop (`.pt-next` card: the
  name, never cut, with "N min walk" on its right, then up to 3 arrivals in 52 px rows with the live / schedule labels and
  "Leave in N min, est." as before), followed by why + who to call when no bus reports; without either, the Favorites card;
  4. "Use my location" (the one primary action) only without location; 5. "Search stations" + `altHTML` ("Type an address
  or place" and, with no trip, "Routes to station…", link-style secondary actions); 6. the rest (`bodyHTML`: favorites when
  a nearest stop leads, "Also nearby", the walking-estimate note, or "Arriving soon") and `NO_TRIP_HINT` as a quiet last
  line ("No trip in progress" is no longer a card). Checked in a 393 x 852 phone (`tests/e2e-current.js`): alert row + stop +
  3 arrivals end above the bottom navigation at the half detent; at 320 px the walk drops under the name. The row builders
  moved to `ui/views/nearby-cards.js` (guidedRow, pickArrivals, favoritesHTML, soonest; nearby.js re-exports them).
- **No-bus calls** (`alerts.js`): `operatorPhone(state, now, {rid})` -> `{text, tel}|null`, the first phone number in the
  active alerts (title, then description), exactly as written, never 773.702.8181, never hardcoded. `callsHTML(state, now,
  {rid, primary})`: with a number, "Call bus route help: <number>" (primary style unless the screen already has its one
  primary action: Current trip's "Use my location", a stop's "Directions to here"), then "Safety or urgent: 773.702.8181"
  (secondary) and "Official transportation page"; without one, the usual official line (773.702.8181 stays the call).
  `noBusHelpHTML` = `operatorAlertsHTML` + `callsHTML` replaces `operatorAlertsHTML + OFFICIAL_HTML` on Current trip, stop,
  route detail and Directions; Routes puts the calls with the alert and then drops its bottom official line (since 2026-10-17, owner: Routes keeps
  the alert at the top and moves the calls and the official page to the bottom, under every route, as its one bottom block). The operator's
  text stays verbatim (including "UGo"). `core/operating.js silentText` still names 773.702.8181 (shared with iOS; unchanged).
- Unchanged by decision: walking times carry no "est." label.

## Buses ride their route line (2026-10-18, owner: "the bus location should update smoothly without exiting the borders of the roads and the station lines they follow")
- `map/track.js` (pure, tests `web/tests/map-track.js`): a fix within `ON_M` (40 m) of its route's shape (`store.shapes[rid]`, the
  drawn line) is drawn on the line; `follow(prep, from, at, pt, {bearing, dt})` returns the new place and the way there through
  the line's own points (`walk`). The pass that continues from where the badge is wins (out-and-back streets and loops pass one
  point twice), within `SPEED_MPS` (22 m/s) x the time since the last report + `SLACK_M` (400 m); a step back up to `BACK_M`
  (30 m) is jitter and stays on the line; a new badge takes the closest pass, the one heading the feed's way when two tie (+25 m
  for a pass running the other way). Off the line (a detour, the garage) the fix is drawn as is. On 2026-10-14's polls 87% of
  fixes were within 40 m of their line (median 3.8 m); most of the rest are over 100 m off (buses away from their route).
- `map/layers.js createBusLayer`: no CSS glide on the badge any more; a requestAnimationFrame loop moves it along the path:
  a normal poll at constant speed over `GLIDE_MS` (9 s), a catch-up (over 350 m along the line, or after more than 30 s without a
  report: a reload, a feed gap) eased in 0.9 to 2.6 s (`moveTiming`); off the line a straight glide up to 150 m, longer = a jump.
  The heading triangle turns with the street (`headingAt`, short way round); a new badge with no feed bearing takes the line's
  direction. Frames pause while Leaflet animates a zoom (`zoomstart` / `zoomend`); prefers-reduced-motion moves at once.
  `createBusLayer(map, cb, {clock, frame, reduce})` takes a manual clock and frame queue in tests; `shown(id)` = the drawn spot.
- When bus data drops out: `data/live.js` keeps the last bus list for ONE poll that answers with no bus at all while buses
  reported in the last `EMPTY_HOLD_S` (30 s) (Passio sends odd empty lists, DC-015); the next empty answer is believed, so
  "No shuttles are reporting live locations" is at most one poll late. On the map a bus missing from a poll while others still
  report keeps its badge for `MISSING_S` (45 s) and then continues along its line; a poll with no bus at all clears the map at
  once (the map never shows buses while the pill says none report); a route the rider hides goes at once.
- iOS: Kit `BusTrack.swift` (the same rules and numbers, `BusTrackTests` incl. a golden file the web JS computed on real reports) and App `Model/BusMotion.swift` (steps the badge along the path; `missingS` = MISSING_S); Kit `LiveState.emptyHoldS` = EMPTY_HOLD_S (`LiveHoldTests`); ios/README.md parity matrix.

> **Flagged lines (2026-11-11):** before changing the off-route, idle, gone or bus-number rules (this section, "Idle buses that are not in service", "Buses that left their route", "Numbered buses"), read the line's flags in `data/labeled/flags/` (summary `docs/FLAGGED-LINES.md`; the README says what an app agent must do): replay the flagged episodes, say what changes for riders, and never hide a bus or a time on a flag alone without the owner's decision.

## Buses that do not follow their route (2026-11-06, owner: "If a bus is off it's route for more than a block, make the bus disappear from the map (so it does not confuse viewers of the route) as it is most likely not running anymore--still continue to track the bus." Replaced the 2026-11-04 rule: "If buses are not following their routes for a long period of time (measure this by the bus operation data and their listed hours), remove them from the map.") E27c 2026-11-07, owner: "the buses that are not driving on their designated routes are still showing sometimes (for example, the downtown connector still shows even if its not on its route)": measured against the streets the buses really drive, see the E27c bullets.
- Measured first (RouteKnower.md E27b, `experiments/routeknower/E27-scripts/block_rule.py` on the per-report table of
  `offroute.py --cache`): 27 days of archived raw polls (Oct 10 to Nov 5, 1.70 M fresh reports, 4,809 bus-hours), each
  day's route lines and listed hours, the logged arrivals, Passio's predictions and the operator alerts. Inside the listed
  hours buses are within 40 m of their own line 90.1% of the time, 100 m 93.1%, 200 m 95.1%, 300 m 96.1%; bus reports
  come every 5 to 15 s. A Chicago block is 1/8 mile (201 m); the drawn lines sit up to about 55 m from the stops and the
  lane, parked GPS jitter is up to about 16 m. The Downtown Campus Connector's downtown loop runs 125 to 300 m off its
  drawn line every lap (near Union Station): at 200 m it would blink off and on 321 to 508 times in 27 days, at 250 m 66.
- `core/offroute.js` (pure; tests `web/tests/core-offroute.js`): MORE THAN A BLOCK OFF = farther than `BLOCK_M` (250 m:
  one block plus the line's offset and GPS error) from its OWN route's line (store.shapes; a bus one street over stays
  shown). The clock starts at the first such report (the bus's own report time, never the phone's) and restarts within
  250 m of its line, on a route change, or after `GAP_S` (10 min) without a report. HIDDEN once the clock reaches
  `CONFIRM_S` (45 s) on at least two distinct reports (usually four or five: one bad GPS fix, or the same report repeated
  by later polls, never hides a bus; 230 single reports past 250 m in 27 days, none hidden). Exemption kept for rider
  safety: inside the listed hours padded 30 min, an active operator alert that names its route (any text, alias ids too)
  or names no route and matches `DETOUR_RE` (an official detour means the bus is serving riders; the standing "UGo Bus
  Route Assistance" alert does not match). The old "following its route on another street", "heading back to its line",
  "near another route's line" and 15 / 5 min clocks are gone. Back within 250 m = shown on that report.
- Still tracked (`data/live.js`): `offRouteStep` runs once per vehicle poll on the operating buses; its clocks stay in the
  poll loop (`offTracks`) and the hidden buses go to `store.away` (`awayBuses`; the same array is kept while none are
  away). `dropHidden` takes them out of store.buses AND their trip updates out of store.trips (by vehicle id), so the
  map, "Where the buses are", arrivals, counts (runningCount, the status pill, silent service), bus alerts, the planner and
  the trip view agree; a stale-feed warning is untouched (it reads lastOk / failed / feedTs, never the buses). The map gets
  the away ids (`drawBuses({away})`) and removes those markers at once instead of the 45 s drop-out hold; back within a
  block, a new marker starts on its line where the bus is (map/track.js), then glides as usual.
- Arrival times while hidden: dropped with the bus (as before), except under the detour alert exemption (then the bus is
  not hidden at all). Passio keeps predicting buses that are not coming: in 85% of the minutes a hidden bus had a Passio
  prediction, it logged no arrival on its route in the next 10 min (garage runs, DC-022); a bus on a short reroute comes
  back within a block in minutes and its times come back with it.
- Route page (`ui/views/route.js`, iOS RouteDetailView): one quiet line under the status, "1 bus is away from the route and
  hidden from the map." (`awayText`, Kit `RouteText.awayText`); a scheduled route with only away buses keeps "Scheduled
  until ..., no live location" and its note says "No bus is on this route right now, so we can't confirm it's running.
  Call 773.702.8181 before you rely on it." (`noLiveNote`, Kit `RouteText.noLiveNote`), never "no bus is sending its
  location". A feed outage shows the outage wording and no away line. sw `sb-v2-137`.
- Numbers (27 days, replayed report by report): 11,394 bus-min hidden (422 a day; the 2026-11-04 rule hid 959 on the same
  days). By what the bus did around it (logged arrivals): going to the garage after service 5,707, never serving 1,643,
  leaving the garage 914, breaks 543, in service on both sides 2,588 (an arrival in the 15 min before and the 20 min
  after: detours, off-line layovers, Metra runs). Hidden within 2 min of a logged arrival on its route 107 bus-min; in the
  10 min before its next arrival 1,517; short hides (back within 5 min) 535 (median 19.5 a day). What the old exemptions
  kept visible that the new rule hides (10,436 bus-min): near another route's line 5,298 (the layovers at Reynolds Club
  beside Regenstein, garage roads; 1,929 of them in service on both sides, mostly the Apostolic 8 AM run to the 57th Street
  Metra station every weekday, about 30 min, and Apostolic/Drexel trips near that station and Lake Park Avenue), under
  the old 15 / 5 min clock 4,201, 250 to 300 m off 593, following its route on another street 243 (all Downtown Campus
  Connector: the Lake Shore Drive detours of Oct 14, 15 and 22), heading back 101. The detour alert exemption kept 226 bus-min shown (the Oct 28 Goldblatt reroute, the
  Oct 14 North alert). DC-022 (Nov 1 to 2): Central hidden from 00:01 (old 00:11), North 00:02 (old 00:23), East 00:09
  (old 00:27).
- iOS: Kit `OffRoute.swift` (same rules and numbers, `awayBuses`, `awayCount`), applied in `LiveState.applying`
  (`offTracks`, `offHidden`, `awayBuses`); App `AppModel.away`, `BusMotion.update(away:)` (markers go at once),
  RouteDetailView (Kit `RouteText.awayText` / `noLiveNote`); `OffRouteTests` incl. the web's answers on real polls
  (`Fixtures/offroute_golden.json` = `web/tests/fixtures/offroute_golden.json`, every poll, 7 cases with their alerts, made
  by `experiments/routeknower/E27-scripts/make_golden.py`, answers from `web/tests/offroute-golden.html` in headless Edge).
- Experimental build: port `web/js/core/offroute.js` as is, the `data/live.js` lines (store.away), state.js `away`, main.js
  `away` ids, the layers.js removal line, the route page line, `web/tests/core-offroute.js` + the fixture; sw cache bump.
- **E27c (2026-11-07, owner: "the buses that are not driving on their designated routes are still showing sometimes (for
  example, the downtown connector still shows even if its not on its route)")**. Why they showed (RouteKnower E27c, 28 days
  Oct 10 to Nov 6, replayed report by report with `experiments/routeknower/E27-scripts/corridor.py --eval`): under E27b
  the Downtown Campus Connector was shown visibly off its drawn line (more than 40 m: the map draws a bus at its own fix
  beyond map/track.js ON_M) 10,750 of its 86,582 shown bus-minutes, 3,244 of them more than 100 m off while not in service
  (no arrival on its route 15 min before and 20 min after). Where: (a) Union Station, every lap: the drawn line turns
  along Van Buren, the buses take Adams and Clinton (from the "S (Upper) Wacker Dr & W Adams St" stop) 125 to 350 m off, so
  E27b blinked there; (b) the Gleacher Center layover; (c) Hyde Park, not serving: a break spot at Cottage Grove and 60th
  Street (about 160 m off, 700 bus-min; the Nov 6 12:11 to 12:39 break of bus 12642, Passio predicting it the whole
  time), 60th Street, buses parked inside the campus (Woodlawn, University and Ellis near 58th, about 200 m), garage
  roads. All routes: 6,169 bus-min shown more than 100 m off and not serving. The experimental site still ran the
  2026-11-04 rule (15 min clock, other-line and following exemptions); the iPhone app had E27b. The Oct 28 Goldblatt
  reroute alert (no route named, "construction") kept 145 bus-min of garage runs of five routes shown, 115 of them more
  than 2 km off. The standing "UGo Bus Route Assistance" alert does not match DETOUR_RE (checked in code and on all 26
  logged alerts).
- The rule now: WHERE THE ROUTE IS = its drawn line plus `web/data/corridors.json` (corridor.py --write): centers of 25 m
  cells its buses drove in service (an arrival on the route at most 20 min before and after, consecutive reports joined)
  on at least two thirds of the route's days by at least 5% of its laps, 80 to 400 m from the drawn line, learned only on
  days with the route's current line. 311 points for the DCC (Union Station loop, Wacker, a Dearborn variant, the
  Gleacher layover, Columbus Drive), 31 Apostolic, 24 South Loop Shuttle, 9 Friend Center/Metra, 6 Midway Metra, 2 South,
  none for the rest (listed with an empty list: learned, the line is right). Farther than 400 m is another path (the
  Apostolic 8 AM Metra run, 920 m): left out, so those runs stay hidden as in E27b (owner question below). Each route
  stores its line's signature (points, meters); `corridorFor` drops a route whose line differs (Passio redraws a line,
  Pages deploys the new one) and the whole file after `valid_until` (45 days after the last learned day): that route
  falls back to E27b (no NEAR tier). The distance of a report = to the line or a corridor point, whichever is nearer.
  HIDDEN when FAR > 250 m for 45 s on >= 2 distinct reports (E27b), FAST > 500 m on 2 distinct reports in a row (a bus at
  the garage after an app start goes in 10 to 15 s; one far fix never hides a bus: in 28 days one jump of 4 reports came
  straight back), or NEAR (routes with a usable corridor) > 120 m for 120 s on >= 2 reports (a street over for 2
  minutes; a bus cutting through a block stays). The detour alert exemption now holds only within 3 km of the route
  (the DCC's Lake Shore Drive detours ran up to 2.5 km off). store.away, the route page line, the dropped trip updates and
  the map's at-once removal are unchanged. Refresh: rerun offroute.py --cache + corridor.py --write on the archived days
  (RouteKnower E27c "Refresh"); the file must be rebuilt before valid_until or after Passio redraws a line.
- Numbers (28 days in sample / Nov 1 to 6 with a corridor learned on Oct 10 to 31 out of sample), E27b -> E27c, bus-min:
  hidden 12,005 -> 14,549 / 2,598 -> 2,988; hidden while in service 1,651 -> 1,783 / 285 -> 272 (the new ones mostly
  buses moving 120 to 250 m off for over 2 min: detours without an alert, Apostolic/Drexel near 63rd and Kenwood);
  hidden within 2 min of a logged arrival 116 -> 223 / 20 -> 36 (mostly buses returning to start service, hidden until
  within 120 m of their route); hidden in the 10 min before the bus's next arrival 1,641 -> 1,987 / 291 -> 343; blinks
  (hidden, back within 5 min) 438 -> 484 / 93 -> 93, while in service 237 -> 200 / 42 -> 22 (Union Station no longer
  blinks); shown more than 100 m off its line and not serving 6,169 -> 3,756 / 1,185 -> 782 (DCC 3,244 -> 1,962 /
  681 -> 389); shown more than 100 m off on another route's line (a bus filed under the wrong route) 5,265 -> 3,159;
  shown farther than 250 m while the clock runs 1,336 -> 1,053.
- Still visible by design: a bus within 120 m of its route or its corridor (a stop-side layover, one lane over), a bus
  less than 2 min a street over, the DCC at Union Station and the Gleacher layover (in its corridor, but drawn off the
  line until the line is fixed: proposal below), routes whose corridor is invalid (E27b only).
- Proposal (owner decision, not done): redraw the DCC line downtown from the buses' track (west on Adams from Wacker, south
  on Clinton) so its buses at Union Station sit on the line; the corridor keeps them shown either way. Our shapes come
  from Passio's GTFS (tools/build_gtfs.py), so a fix is a patch on top of Passio's line or a report to Passio.
- Owner questions still open, and how E27c touches them: (a) the bus the rider is on during a trip is not exempt (a
  trip on a detour without an alert can lose its bus from the map after 2 min a street over, as after 45 s more than a
  block off before); (b) known off-line service runs (Apostolic 8 AM to the 57th St Metra) stay hidden: the corridor is
  capped at 400 m so it never learns them; a run that stays within 400 m of its line on most days (none found besides the
  ones above) would become part of the corridor.
- iOS: Kit `OffRoute.swift` = core/offroute.js (CorridorData parsed like cleanCorridors and loaded with the schedule
  files, so the daily Pages download carries it), `LiveState.applying` passes `StaticData.corridors`; `OffRouteTests`
  ports the web tests and replays `Fixtures/offroute_golden.json` (11 real cases with the real corridors). Experimental
  build: one commit porting core/offroute.js + corridors.json + its static.js / live.js lines (see its notes).
- Real episodes (RouteKnower E32, `web/tests/data-display.js`): guards `offroute_garage`, `offroute_then_silent`
  (since 2026-11-11 its times stay off); known gaps `offroute_loop`, `offroute_fcm` (hidden on an off-line loop while it
  comes to serve; its badge comes back marked early); see "Display rules on real episodes".
- 2026-11-11 (owner): a bus heading back to its line inside a transition window of it (web/data/service_seen.json, within
  1 km) is not hidden but marked "Transitioning to new line", badge only; see "Owner decisions on E32".

## Idle buses that are not in service (2026-11-06, owner: buses parked "in front of Regenstein library" at 11:50 still showed "as traveling buses"; "avoid showing buses that are not active yet are idle", and "the app doesn't suggest these trips")
- Measured first (RouteKnower.md E28, `experiments/routeknower/E28-scripts/`, labeled data `data/labeled/end_of_service/`):
  27 days of archived raw polls (Oct 10 to Nov 5, 7,982 dwell episodes: a bus within 80 m of where it stopped for 3 min
  or more), each labeled from what the bus did next (layover 6,756, break 504, end_of_shift 448, garage_return 94,
  parked_never_served 180). The owner's 11:50 PM buses were the NightRide buses at the Reynolds Club stop on 57th Street
  beside Regenstein (North 4328, East 4325, Central 4313), South at Burton-Judson and two Apostolic/Drexel buses at
  Goldblatt: every night their last layover before midnight looks exactly like the ones every 30 min before it (same
  spot, same Passio predictions for the next trip), then they drive to the garage and the feed drops them at about
  12:05 AM (DC-023 item 5). Passio keeps predicting parked buses (113 of 116 Downtown Campus Connector shift ends), so
  predictions alone cannot tell; normal layovers last up to about 25 min (p99), some without any prediction.
- `core/idle.js` (pure; tests `web/tests/core-idle.js`, real polls `web/tests/fixtures/idle_golden.json` from
  `experiments/routeknower/E28-scripts/make_golden.py`): STILL = the bus's reports stay within `STILL_M` (80 m) of its
  first report there (parked GPS jitter is up to about 16 m); the clock restarts farther away, on a route change, or after
  `GAP_S` (10 min) without a report. A still bus is HIDDEN when: PARKED still `PARKED_S` (90 min) whatever Passio
  predicts; IDLE still `IDLE_S` (30 min) with no Passio prediction `FUTURE_S` (2 min) or more after its report; PAST still
  `LINGER_S` (3 min) and more than `PAST_PAD_S` (60 min) outside its route's listed hours (core/offroute.js
  inListedHours); LINGER still `LINGER_S` at a learned linger spot of its route after that spot's time
  (`web/data/idle.json`, 11 route + spot cutoffs: the latest time a still bus of that route there ever served again, +
  2 min, kept only with at least 3 later shift ends; e.g. North at Reynolds Club from 23:33 on weekdays, Apostolic/
  Drexel at Goldblatt from 23:53), used only while today's listed hours of the route equal the ones it was learned
  under (`hours`) and before `valid_until` (45 days after the last learned day), so a new timetable switches it off.
  Clocks and the time of day run on the buses' own report times. A hidden bus shows again at once when it moves more
  than 80 m (or, for IDLE, gets a time ahead). Nothing in the UI claims a shift ended: the bus is just not shown.
- Applied in `data/live.js` next to core/offroute.js (`idleStep` once per vehicle poll on the operating buses, clocks in
  `idleTracks`), and `dropHidden` takes the hidden buses and their trip updates out of the store, so the map, route
  pages, arrivals, counts, bus alerts, Directions, Nearby and the trip view agree. `data/static.js` loads idle.json
  (optional, cleaned; a missing file only switches LINGER off). Planner (`core/planner.js`, recommendations): the
  headway estimate (cycle / buses / 2, shown "est.") is used only while the route is inside its listed hours when the
  rider reaches the stop (`data.service`); past them a route is offered only for its own live times.
- Numbers (27 days, replayed poll by poll, `idle_rules.py`): 1,799 bus-min hidden (67 a day): breaks 748, end_of_shift
  532, parked_never_served 485, layovers 25 (the still clock spanning two short waits), moving 10. Near-misses: 146.8
  bus-min hidden in the 10 min before the bus served again, all from IDLE (the last minutes of breaks of 30+ min with
  no Passio time); 4.9 bus-min within 2 min of an arrival away from where the bus stood. By part: LINGER 465 bus-min, 0
  near-misses (cutoffs learned on Oct 10 to 28 and tested on Oct 29 to Nov 5: 134 bus-min, 0 near-misses); PAST 83, 0;
  PARKED 553, 6.7; IDLE 698, 140. Nov 5 (real polls through the JavaScript): South 4538 hidden from 23:49:46, North 4328
  from 23:50:16, Apostolic/Drexel 4318 23:53:10, Central 4313 23:53:56, Apostolic/Drexel 12645 23:58:06; their 23:15 to
  23:30 layovers never; East 4325 never: the last East bus leaves Reynolds Club along its route and logs the first
  campus stops of the midnight trip (Max Palevsky, Ratner) before it turns off, and on 2 of 27 nights it went on past
  campus, so a rider could board it and no East weekday cutoff was learned. Shown again from 23:57 as they drove off (moving), until the feed
  dropped them at 12:05 AM.
- iOS: Kit `Idle.swift` (same rules and numbers, `IdleData`), `StaticLoader` loads idle.json (`StaticData.idle`, also
  refreshed by the daily schedule check), `LiveState.applying` (`idleTracks`, `idleHidden`), `PlannerData.service`;
  `IdleTests` incl. the web's answers on the real polls (`Fixtures/idle_golden.json` = `web/tests/fixtures/idle_golden.json`).
- Refresh the learned cutoffs (monthly, or after a timetable change): `fetch.py` then `endofservice.py --cache` then
  `idle_rules.py --write-idle web/data/idle.json` (RouteKnower.md E28 has the commands); sw cache bump.
- Real episodes (RouteKnower E32, `web/tests/data-display.js`): guard `idle_parked`; known gaps `idle_linger_comeback`,
  `parked_rolling` (a time that slides with the clock keeps IDLE off), `parked_now` (a time under 2 min that slides with the
  clock keeps IDLE off); see "Display rules on real episodes".
- 2026-11-11 (owner: "use a wider standing still radius"): 150 m downtown (north of 41.85), 80 m elsewhere (`stillRadius`);
  see "Owner decisions on E32".

## Buses that left their route: no times, no recommendations (2026-11-06, owner: "add to the current display behavior of buses to avoid recommending routes on buses that are about to leave their routes")
- Measured first (RouteKnower.md E29, `experiments/routeknower/E29-scripts/`, labeled data `data/labeled/transitions/`):
  every bus count transition of Oct 10 to Nov 5 (1,926: 955 buses leaving a line, 971 joining), each labeled from what
  the bus did next (break 231, shift_end 205, route_switch 160, feed_drop 178, layover 181; joins from the garage 289,
  from a break 226, from another line 141). Passio kept showing times for 611 of the 774 buses that left for good, for a
  median 20 min after a break and 14 min after a shift end: 4,164 stops promised by a bus that had already gone.
- **Which bus is ABOUT to leave cannot be told reliably** from what a phone sees: per visit to a stop (82,569 visits,
  0.6% of them a bus's last stop before leaving), the line's learned leave spot and time, the trip, Passio showing
  nothing beyond the stop, time on the line, the number of buses, and a small network on all of them reach at best about
  30% precision on held-out days (Oct 29 to Nov 5); the same bus at the same stop and time on earlier days reaches 91%
  but on 11 visits in 8 days (not enough evidence; revisit with more weeks). So the app does not guess, flag or rank
  buses as "leaving"; the map is unchanged.
- **What ships: GONE buses.** `core/transition.js` (pure; tests `web/tests/core-transition.js`, real polls
  `web/tests/fixtures/transition_golden.json` from `experiments/routeknower/E29-scripts/make_golden.py`): a bus is gone
  when its latest report (any route; a ghost in the feed counts with its own report time) is at least `GONE_S` (15 min)
  older than the feed, while the feed is alive (some vehicle reported within `FRESH_S`, 300 s) and the bus was reporting
  normally before it fell silent (its last two reports at most `SPARSE_S`, 120 s, apart: a bus that reports only every
  5 to 20 min, like 12647 on Oct 12, keeps driving unseen and the arrival log misses its stops). `data/live.js` runs
  `goneStep` once per vehicle poll on the feed's list as parsed (before core/operating.js), keeps `goneSeen`, and
  `dropHidden` takes the gone buses' trip updates out of the store with the off-route and idle ones. So arrivals,
  Directions and trip options (the planner falls back to the next live bus or its headway estimate, shown "est."), the
  Nearby next bus, bus alerts and the trip view never offer a time from a bus that left; a bus is back the moment it
  reports again. A vehicle the app has not seen since it started gets its clock at the first poll that lists its
  prediction (a late drop after a reload, never an early one); no fresh vehicle at all (outage, the empty overnight feed)
  drops nothing; trip updates without a vehicle id are kept.
- Numbers (26 days replayed per minute, `transition_rules.py`; a dropped prediction "never came true" when the bus did
  not reach that stop by 15 min after the predicted time): 17,772 prediction-minutes dropped, 98.8% never came true
  (650 phantom prediction-minutes removed a day, 7.8 that did come true lost a day); threshold chosen on Oct 10 to 28
  (98.75% at 15 min; 12 min 96.0%, 10 min 91.0%), held-out Oct 29 to Nov 5: 99.2% (3.0 lost a day). By line: Downtown
  Campus Connector 99.6%, East 99.4%, Central 95%, Apostolic 95%, Apostolic/Drexel 86% (long layovers out of the feed
  that then served), South Loop Shuttle 8 of 23, the others 100%. Real polls through the JavaScript: Central 4317 (left at 22:21 on Oct 15, Passio
  predicted it 47 min) dropped from 22:37; Downtown Campus Connector 12643 (left 18:01 on Nov 5) from 18:16; North
  4322's 10 min layover out of the feed and 4314's 15 min one never; 12647 (reports every 5 to 20 min) never.
- iOS: Kit `Transition.swift` (same rule and numbers), `LiveState.applying` (`goneSeen`, `goneIds`, before `Operating`);
  `TransitionTests` incl. the web's answers on the real polls (`Fixtures/transition_golden.json` =
  `web/tests/fixtures/transition_golden.json`).
- For algorithm tests: the forecast table has the transition columns (`transition_min`, `transition_kind`,
  `bus_leaves_min`, `bus_leaves_within`, `added_recently`, `break_window`, `leave_spot_dist_m`, `absent_s`,
  `gone_rule`; docs/DATA.md), and the data repo's `algorithm-test/transitions.py` scores every model in transition
  periods, normal periods and on the rows of a bus about to leave.
- Real episodes (RouteKnower E32, `web/tests/data-display.js`): guard `gone_shift_end`; known gaps `gone_comeback`
  (Apostolic 4322 back within 15 min), `planner_leaving` (Directions boards a bus that leaves the line first; accepted by
  the owner 2026-11-11); see "Display rules on real episodes".
- 2026-11-11 (owner: "Keep hidden bus times off until it reports again"): HELD, `heldStep`: a bus a rule hid keeps its
  times off after it goes silent until it reports again unhidden; see "Owner decisions on E32".

## Display rules on real episodes (RouteKnower E32, 2026-11-11)
- `web/tests/data-display.js` (in data.test.html) runs 13 real transition episodes of Nov 6 and Nov 9
  (`web/tests/fixtures/display_episodes.json`: the archived raw polls, prediction updates and alerts on the app's 10 s poll
  grid, with that day's static slices) through `data/live.js` startLive (core/operating.js, transition.js, offroute.js,
  idle.js, busnum.js) and the planner, via `web/tests/display-run.js` runCase, and compares poll by poll what a rider saw:
  the buses shown on the line, whose times are kept, who is away, the bus numbers, the next bus at one stop, the top
  Directions options. `guard` cases are right for riders; `gap` cases are wrong for them and assert the CURRENT
  behavior with the fix E32 recommends (an owner decision), so a fix shows up as a failing test.
- Contract: whoever changes one of those rules or data/live.js reruns
  `python experiments/routeknower/E32-scripts/make_fixtures.py --expect web/tests/fixtures/display_episodes.json`
  (headless Edge on `web/tests/display-golden.html`, not a test page), checks every story, updates the facts in its
  "stories in words" test and writes in RouteKnower.md E32 what changed for riders. New episodes: add to `CASES` in
  make_fixtures.py and data-display.js, run it with `--work` on inputs.py's replay of that day, then `--expect`; all cases share one static
  set (one timetable version). The line flags from the same replay: `data/labeled/flags/display_flags.csv`.
- iOS has no port of this test yet (it would replay the fixture through `LiveState.applying`); the Kit golden tests
  (offroute, idle, transition) cover the rules one at a time.
- 2026-11-11 (owner decisions, next section): offroute_then_silent and number_flap are guards now; the fixture carries
  `seen` (the app's part of service_seen.json) and each poll the marked ids (story `marked`); scoring a rule change before
  it ships: `replay.py --web <copy of web>` + `measure.py` + `compare.py` (RouteKnower E32c).

## Owner decisions on E32 (2026-11-11): held times, transitioning buses, steady numbers, a wider still radius downtown
Owner, 2026-11-11, answering RouteKnower E32: "Keep hidden bus times off until it reports again."; "Still show these buses
if they are in a transition time to their new route (indicate this on their bus icon (if the bus is clicked, have it
display: Transitioning to new line)."; "use a wider standing still radius."; "keep numbers steady but indicate that this bus
count reported by PassioGo is unreliable."; "Accept." (planner_leaving). Each was replayed on Oct 10 to Nov 10 before it
shipped (RouteKnower E32c; experiments/routeknower/E32-display-replay-tables.md section 9).
- HELD times (core/transition.js `heldStep`, data/live.js after the rules): a bus core/offroute.js or core/idle.js hides
  that then stops reporting leaves core/operating.js's list after 5 min; its trip updates now stay dropped until it is
  operating again (a fresh report) and no rule hides it (before, Passio's times came back until GONE at 15 min, never for
  a sparse reporter). A held bus still predicted is never forgotten, else after KEEP_S. Replay: times back on screen after
  a hide 1,729 -> 123 bus-min in 32 days. Kit `Transition.held`, `LiveState.heldOff` / `heldIds`.
- TRANSITIONING (core/seen.js `transitionAt`, core/offroute.js): before it hides a bus off its route, offRouteStep asks
  whether the bus's report time is in a transition window of its line from `web/data/service_seen.json` (seen service
  windows, tools/build_service_seen.py, RouteKnower E33; loaded by data/static.js as a LATE file after staticLoaded, so the
  first paint never waits for it: `LATE_FILES`, `cleanSeen` keeps only what the app reads). A window of line L, on the entry
  of `lines[L].days` whose `dows` include the service day and whose listed spans equal today's (`hoursKey`), before
  `valid_until`: a usual direct transition from or to L (TRANSITION_PAD_S 30 min before the median leave to 30 min after
  the median join), after a break only 30 min around the join (the bus going on its break is not on its way), a usual
  shift start (a bus slot seen on START_MIN_DAYS 3+ days, +- 30 min); a shift end never. The bus must also head back toward
  its line (TOWARD_M: 100 m nearer than its farthest point in the stretch off it, track field `dx`) and be within
  TRANSITION_MAX_M (1 km). Then it is not hidden: offRouteStep returns it in `transitioning`, data/live.js keeps it in
  store.buses and lists it in `store.transitioning`, and (TRANSITION_TIMES false) drops its trip updates: its badge only,
  no times (with its times ghost times rose from 4.5% to 5.6% of bus-minutes with times; badge only left them unchanged).
  A badge-only bus counts as hidden for HELD, so its times stay off if it goes silent. Replay: 1,670 marked bus-min, 50%
  then served its line within 15 min (Friend Center/Metra 85%, Apostolic/Drexel 63%); ghost badges 2.3% -> 2.4%.
- The mark (map/layers.js `setTrans`, css `.sb-bus-tr`): a 14 px disc with two arrows at the badge's bottom right, in the
  badge ring and text colors (forced colors: Canvas / CanvasText); the marker's name / aria-label adds ", Transitioning to
  new line" (never the mark alone). main.js passes `transitioning` with drawBuses (BUS_KEYS). Tapped (it opens its route
  page picked, as any bus): the route page note says exactly "Transitioning to new line" (core/seen.js TRANSITION_TEXT)
  instead of "Showing Bus 2's times", and its "Where the buses are" row "Bus 2: Transitioning to new line". iOS: Kit
  `Seen` (+ `SeenData` parse, `StaticLoader.files` so the daily download carries service_seen.json), `OffRoute.stepMarked`,
  `LiveState.transitioning`, App `MapBus.transitioning` / `BusMarker(transitioning:)` (SF Symbol arrow.left.arrow.right,
  VoiceOver ", Transitioning to new line"), RouteDetailView note and `RouteText.busPositions(transitioning:)`.
- STEADY NUMBERS (core/busnum.js `numberStep` `held`, RULE_HOLD_S 15 min): the operating buses a rule hides (data/live.js
  `ruled`: off-route and idle) keep their number place from the hide for 15 min, so a bus that blinks off and on keeps its
  number and so do the others; past the hold the place is remembered as `out` and never given back while it stays hidden
  (no flip); a held bus that goes silent gets the usual 45 s drop-out hold. Replay: swaps 16.5 -> 10.7 per 10 service hours
  (DCC 119 -> 73, flips 838 -> 253); route-minutes whose numbers have a gap ("Bus 1" and "Bus 3" only) 711 -> 5,461. iOS:
  Kit `BusNumbers.heldStep` / `numberedPairs` (`LiveState.ruleHidden` / `numberHeld`), AppModel.publishBuses.
- The count line (core/busnum.js COUNT_NOTE = Kit `BusNumbers.countNote`): "Bus count reported by PassioGo can be
  unreliable." once on the route page, quiet secondary text (`.r-count`, footnote, label-2; never a warning color), under
  "Where the buses are" or under the count when there is no list; only while the route shows a live bus. Not on the Routes
  list rows (one per row would crowd the list: an owner decision if wanted).
- WIDER STILL RADIUS DOWNTOWN (core/idle.js `stillRadius`, STILL_DOWNTOWN_M 150 m north of DOWNTOWN_LAT 41.85, STILL_M 80 m
  elsewhere; serviceClock / hoursKey moved to core/schedule.js, idle.js re-exports them): replay: ghost times -34 bus-min,
  ghost badges -50, 2 more hidden minutes that were a bus coming to serve; 120 m everywhere cut fewer and hid 27 more serving
  minutes, 200 m downtown 19 more. Kit `Idle.stillRadius`.
- Accepted known gap (owner 2026-11-11): planner_leaving (no live signal predicts a leave, E29). Unchanged: GONE (question 2
  went back to the owner), sliding times of parked buses (parked_rolling, parked_now), off-line service runs' times
  (offroute_loop, offroute_fcm: their badges come back marked early).
- Tests: core-transition.js (heldStep, a hidden bus that goes silent in startLive), core-busnum.js (RULE_HOLD_S), core-idle.js
  (stillRadius), core-offroute.js (core/seen.js windows, the transitioning exemption), data-static.js (late file, cleanSeen),
  map-layers.js (the mark), route-busnum.js (count line, transitioning text), data-display.js (13 episodes: 6 guards now).
  Kit: TransitionTests, BusNumbersTests, IdleTests, SeenTests. sw `sb-v2-150`.

## Minutes to every station on the Current trip (2026-10-20, owner: "the distance in minutes away is shown on the right side of the station name")
- Passio splits one bus's predictions over its trip updates (the trip it is on, often 1 to 4 stops left, and its next trip), so
  the timeline only had times up to the end of the bus's current trip. `core/tripprogress.js vehicleTimes` merges every update
  that names the followed VEHICLE on the route (never another bus's: trip ids are shared) and `etasAlong` matches them in time order.
- `stopTimes(leg, now, ride)` gives every upcoming stop a time: Passio's live time, else an estimate (`est:true`) scaled between
  the live times around it, added from the last one, counted back from the first, from the bus's position (also while the bus is
  still before the first listed stop: from its next stop; 2026-10-20, Central had no Passio predictions at all), or (no live bus) from
  the plan's boarding time; `ride` = scheduled minutes between stops (`core/predict.js rideMinutes`, data/segments.json), else the
  plan's average per stop, added segment by segment along the list (a loop past the bus's own stop counts the full lap). Never
  earlier than now or the stop before. The view (`ui/views/tripprogress.js`) shows "N min" (live)
  or "~N min est." right of each station name; passed stops say "Passed". iOS: Kit `TripFollow.vehicleTimes` and
  `TripStopTimes.swift` (`TripFollow.stopTimes`), `TripText.stopTimes` / `stopEta` / `stopSay`, App `TripTimelineView`
  (ride minutes from `SchedulePredictor`); tests `TripStopTimesTests`.


## Tap a line on the map; a closed route shows its hours first (2026-10-27, owner: "If a user click on a line that is displayed on the actual map, the uppermost line on the layers ... should open as if the user clicked the specific route", "if a specific route that is running is closed, display the hours and service menu first")
- **Line taps.** Route lines stay non-interactive Leaflet layers (stop halos, buses, favorites and controls keep winning
  their own taps). `map.js`'s map click asks the network layer `lineAt(containerPoint)`: every drawn route polyline is
  projected to container pixels (only those whose bounds come near the tap) and `map/geometry.js lineAt` returns the
  TOPMOST line within `LINE_TAP_PX` (14 px) plus half its width (`lineTapWidth`: the widest line as drawn before 2026-11-04,
  TAP_WIDTHS + its 3 px edge + FOCUS_EXTRA, so the thinner lines keep the same reach), in the network's own draw order
  (`stackOrder`: routeOrder, focused routes above dimmed ones), even where a lower line passes closer. Hidden routes are
  not drawn, so never tapped. A hit fires `MapApi.onLineTap(rid)` instead of `onMapTap`; with no listener, or while a
  trip plan is drawn (the network is a dim backdrop then), the tap stays an empty-map tap.
- `main.js` opens the route like a Routes list tap (`openRoute`: route detail at its detent, map framed on the shape),
  unless `core/visibility.js lineTapOpens(state)` says no: Directions, Routes to station, and the Current trip view while
  a trip is in progress keep a map tap as "lower the sheet". A pointer shortcut only: the Routes list stays the
  accessible path (no hover cursor on desktop).
- **Closed route.** `ui/views/route.js routeClosed(state, rid, now)` = no bus of the route running and the schedule does
  not say it runs now (a scheduled route whose buses send no location is open; so is a bus running outside the
  timetable). Then "Hours & service" renders right after the status line and notes, and the stop timeline follows under
  a visible "Stops" heading (`.r-stops-h`); otherwise the order is unchanged. The render is a pure function of state and
  time, so the order flips once at the service boundary. Tests: `web/tests/map-linetap.js` (map.test.html),
  `route-view.js`. sw `sb-v2-68`.
- 2026-10-29 (owner: on a closed route the operator's route assistance numbers must not come first): closed = status, Today line, Hours & service (week, changes, scheduled buses by hour), then the no-bus help (operator alert, Call bus route help, Safety or urgent 773.702.8181), then Stops. Open routes keep the help right after the status. route.js renderRoute; tests route-view.js; sw sb-v2-70.

## Anonymous usage statistics (2026-10-27, owner: "track when a distinct user logs on (time of day), track how long they use it, track what locations they use it most often from", anonymously; visit start and distinct users "should collect regardless")
Website only; on since 2026-10-29 (`USAGE_URL` in web/js/data/usage.js = the owner's Apps Script web app; empty = off).
Owner steps, columns and privacy rules: **`docs/USAGE-STATS.md`**.
- `data/usage.js` (USAGE): `startUsage(store, {ver})` after the first render (main.js; never in demo mode, from
  automated browsers or off https). Rows: `start` always (Chicago day / weekday / time to the minute, app kind, version,
  first visit), `end` = seconds on screen this visit (store `usage.dur`, default on, off by default with Global
  Privacy Control / Do Not Track), `place` = nearest stop name within 400 m or "Away from stops", once per visit (store
  `usage.zone`, default off). Each row: `id` (random 128-bit, localStorage `sb:usageId`; a new one only when the site's data is cleared: the Settings button
  "Get a new anonymous number" was removed 2026-11-05, owner; `resetId()` stays as the tests' model of cleared data)
  and `sid` (random per visit; a new visit after 30 min in the background). No coordinates, IP, user agent or
  identity. Sender (2026-10-29): `fetch` text/plain POST (no preflight) with `credentials: "omit"` (no cookies, so no
  browser login rides along), redirect followed; Google's reply ("ok" / "dropped" / "error") is readable (the 302 and the
  echo both allow any origin). keepalive for rows sent while the page goes away; one beacon only if fetch throws (result
  "failed"). The start row's outcome: `lastSend()` + bus `usage:sent`, shown in Settings (`usageStatusText`: "This visit was
  counted at ..."). Never throws.
- A reload in the same tab (by hand, or ui/update.js reloading after an update) continues the visit: sessionStorage
  `VISIT_KEY` holds it and `begin()` resumes it when it was active under 30 min ago (no second start row; owner
  2026-10-30: double counted visitors). The receiver also refuses a repeated Visit number and cleans old repeats.
- Two-minute rule (owner 2026-10-30): a start less than `QUICK_REPEAT_S` (120 s) after this browser's last start row
  (localStorage `sb:usageLastStart`, any tab) continues that visit; the receiver also folds a number's start within 2 min
  of its previous one (alias for later rows) and cleans old ones at each summary refresh.
- State: `usage: {dur, zone}` persisted (`cleanUsage`, KEYS.usage).
- Settings > Usage statistics (only when configured): `USAGE_ALWAYS` (what is always counted; "Your identity is never
  collected"), switches `usageDur` / `usageZone` (no new-number button since 2026-11-05). The location note adds
  `LOC_ZONE_NOTE` while the nearest stop is shared. About adds `ABOUT_USAGE` and drops "no tracking". privacy.html
  describes it (always / unless you turn it off / only if you turn it on; the iPhone app collects nothing).
- Receiver `tools/usage/Code.gs` (Apps Script web app, tabs starts / ends / places, format checks, no formulas);
  report `tools/usage_report.py` (+ test_usage_report.py). Tests: tests/usage.test.html. sw cache bumped.

## Bug check 2026-10-29 (owner: "Run a full bug check and optimization on the app and data collection methods")
- data/live.js: `parseTrips` drops non-object `stop_time_update` entries (one null used to drop the whole poll), and any
  error inside a poll sets `failed` + `liveLoaded` and counts as a failed poll (stale-data honesty: never "loading" forever).
- data/usage.js: a page loaded in the background (restored or pre-opened tab) starts its visit when first shown.
- sw.js: offline, a page opened with a query string (About's `support.html?contact=1...`) gets that precached page
  before the app shell; tests/data-pwa.js runs the real fetch handler against a fake cache.
- index.html: `<link rel="modulepreload">` for the 74 first-render modules (main.js as `js/main.js?v=5`), so they load in
  parallel instead of 8 import levels deep (2.97 s -> 2.48 s at 150 ms per request over HTTP/1.1); a test keeps the list
  equal to the real first-render graph: a new static import in the boot path must be added there.
- tests/core-dst.js pins clocks, service days, night tails, Lines by Time and usage times on Nov 1 2026 / Mar 14 2027.
- Collector and tools: docs/DATA-COLLECTION-LOG.md DC-019. sw cache sb-v2-72.
- iOS: `BusMotion.startTicking` no longer runs two animation loops after a quick background and back (a generation
  counter, so each loop clears only its own handle); `LiveActivityController` sends updates and the final end in order
  (a `lastSend` chain), so the Lock Screen never shows older numbers than the app sent last; Kit `DSTTests` pin Nov 1
  2026 / Mar 14 2027 (with tools/test_dst.py and tests/core-dst.js). CI 40840132902.

## Numbered buses; a picked bus's own times (2026-10-30, owner: "if there are multiple buses on a line, name them with a number so that if a user clicks on a particular bus it will show their arrival times at each station instead of the closest one while that bus is clicked")
- core/busnum.js (pure; iOS Kit mirrors it): `busNumbers(store.buses)` names a route's buses 1, 2, ... only when it
  shows 2 or more, in vehicle id order (numeric when both ids are numbers, else text), so names stay put while the same
  buses run; `busKey` (vehicle id, else label), `busName` ("Bus 2" / "Bus <fleet label>" / "This bus"),
  `selectedBus(state)` (store.busId, only on that route's page and while the bus is shown), `busArrival` (one vehicle
  id's own prediction at a stop, never another bus's).
- Map (map/layers.js createBusLayer): a white disc with the number at the top right of the bus badge, updated in place
  (no rebuild, the motion of map/track.js continues); name/aria-label "Bus 2, <route name>"; the picked bus gets the
  `is-picked` ring. main.js passes `selected` with drawBuses (BUS_KEYS has busId).
- A bus tap opens its route with that bus picked (main.js onBusTap -> openRoute + store.busId; since 2026-11-20 a bus tap
  opens the bus menu and its "See the whole route" does this, see "Bus menu (2026-11-20)"); in the route page
  "Where the buses are" rows are buttons (`route:bus`, again = unpick, 44 px, aria-pressed). Picked: "Showing Bus 2's
  times" + "Show the next bus at each stop" (`route:allbuses`); every station's time is that bus's own (busArrival), none
  where it has no prediction; pills / rail markers say "Bus 2". main.js clears busId when the route page closes or the
  bus is no longer shown. State: `busId` (nav, not persisted). Tests: core-busnum.js, route-busnum.js, map-layers.js,
  e2e.js (a bus tap picks it, back clears it).
- 2026-10-30 (later): a picked bus left out of a feed poll keeps its pick for `PICK_HOLD_S` (45 s, like the map's badge, MISSING_S); leaving the route page still lets go at once (`busnum.pickCheck`, main.js). sw sb-v2-75.
- Arrivals name the numbered bus (2026-11-06, owner: "When showing which bus is about to arrive at station, it should
  state which bus number displayed on the route is about to arrive if there is more than 1 bus"). One source:
  core/busnum.js. An arrival is tied to a bus by its trip update's vehicle id (arrivalsFor `vehicleId`; else the label,
  as busKey: `arrivalKey`) and named "Bus 2" only when that bus is numbered on the arrival's own route
  (`arrivalBusName(state, a)`, `busNumber(state, rid, key)`); a Directions leg only with a live boarding time
  (`legBusName`: `waitLive` + the planner's `vehicleId`). No vehicle, a vehicle the app does not show, another route's
  bus, a schedule or estimated time: no number (never a guess). One bus on the line: unchanged (no number; the arrival
  row keeps "Live · Bus <fleet label>"). Where: arrival rows (ui/components.js arrivalRow: stop page, the Current trip
  next-bus card, Also nearby) "Live · Bus 2", with walking guidance "Live · Bus 2, leave in 3 min, est.", spoken
  "Route 53, 53rd Street, Bus 2, arrives in 4 minutes, live"; Favorites / Arriving soon / My Routes favorite stations
  "<route name> · Bus 2" (and in the row's label); the stop's collapsed header (badge, "Bus 2", ETA; text
  "RED, Bus 2 · 3 min"); a custom route's detail "2 buses running · Bus 2 in 3 min at X"; the route page timeline,
  when no bus is picked, "Bus 2" under each station's time (`.v-tlwho`, spoken "Main & 1st, Bus 2 in 3 min"; picked:
  the note names the bus, rows unchanged); Directions "Leave in 10 min for Bus 2, 3:11 PM at X", steps "Bus 2 arrives
  at X 3:11 PM" and "to catch Bus 2 at 3:11 PM"; the trip in progress: core/tripprogress.js puts `num` on the followed
  vehicle and core/tripyou.js `busName` / `busMid` prefer it, so the card ("Bus 2 is 3 stops away"), the timeline pills
  and chip, the map's You label and the trip alerts ("Red Line: Bus 2 is 2 stops away", "Red Line, Bus 2.") say the
  badge's number; station alerts (core/notify.js stopsAway `num`) "Bus 2 to Library."; the Settings alert preview.
- Numbers stay put while riders look (the same rule as the map, so a row never disagrees with a badge): data/live.js
  runs `numberStep` every poll and stores `store.busNums` = {of: buses, routes: {rid: {key: n}}}; a bus Passio leaves
  out of a poll while others report keeps its place for `NUM_HOLD_S` (45 s, the badge's MISSING_S), so the others keep
  their numbers; a bus more than a block off its route (store.away) leaves at once, like its badge; an empty poll lets
  every bus go (live.js already holds ONE odd empty answer). `routeNumbers(state)` reads busNums while it belongs to
  store.buses, else numbers store.buses (tests, a fresh store); main.js passes `numbers: numberMap(s)` to drawBuses
  (BUS_KEYS has busNums) and the route page uses the same map. A bus that leaves for good or joins renumbers the line in
  vehicle id order (every phone shows the same numbers for the same feed; a line back to one bus shows no number). iOS
  numbers what its map draws (BusMotion, 45 s), the same rule. Tests: core-busnum.js (numberStep, routeNumbers,
  arrivalBusName, legBusName), data-live.js (busNums hold), map-layers.js, route-busnum.js, arrive-busnum.js (rows,
  stop page and header, Current trip, My Routes, Directions, station and trip alerts), trip-view.js.
- Real episodes (RouteKnower E32, `web/tests/data-display.js`): guards `number_join`, `number_flap` (since 2026-11-11
  off-route toggles no longer renumber the Downtown Campus Connector); see "Display rules on real episodes".
- 2026-11-11 (owner: "keep numbers steady but indicate that this bus count reported by PassioGo is unreliable"): a bus a rule
  hides keeps its number place 15 min (RULE_HOLD_S); the route page line "Bus count reported by PassioGo can be
  unreliable."; see "Owner decisions on E32".

## Arriving In, trips with no bus, walk first (2026-10-30, owner: "the time that is shown when the menu is minimized ... should show the time until the next bus will arrive at their stop. Call it Arriving In: ... rather show the current walking time or the duration of the next step if the user's trip has no bus", "if the distance is very close, it is ok to just suggest the user to walk on their first travel option")
- Current trip header (main.js shows the view's meta at every detent, so also minimized): while a plan journey is on,
  nearby.js metaNearby / peekNearby return ui/views/tripprogress.js `tripMetaText`, from the same `tripNow` as the card:
  waiting = "Arriving In: 4 min" (bus at your boarding stop), on the bus = to the stop where you get off; "Arriving In:
  Now" under a minute; "~4 min" while live data is delayed (etaText, as the card); a planned time without live data
  = "Arriving In: ~4 min est." (never "Now"); no time = "No live bus time yet"; walking to the stop / after the last bus
  / a trip with no bus = "Walk 6 min" (walking minutes left: from your location to the stop or destination when known,
  else the plan's); off the last bus with no walk = "Arrived". No trip: the nearest stop's next bus, as before.
- Walk first: core/rank.js `walkFirst` (WALK_FIRST_MIN 10), applied by core/planner.js plan and again in Directions
  after the sidewalk refine: with at least one bus option, when walking the whole way takes 10 min or less or arrives
  no later than the best bus, a walk option {key:'walk', walkOnly:true, legs:[walk]} leads (selected first, "Close
  enough to walk", walking time, arrival, distance, its step and Start); bus options keep their ranked order; max 4 in
  all; the "Walking the whole way" footnote is dropped then. No bus option = the no-route screen and its help, unchanged.
- Trips with no bus: planJourney accepts the walk option (rids [], one walk leg, dest); it hides no route; the trip bar
  says "Walking the whole way, no bus"; Current trip shows "Trip to X", "Walk N min to X", "No bus needed: it is close
  enough to walk.", End trip, Trip steps (core/tripprogress.js `walkTrip` / `walkLeft`); no notification prompt.
- Tests: tests/trip-arriving.js (8), core-rank.js walk first (3), views-flows.js walk option. sw sb-v2-74.
- 2026-11-06: where the walk option goes is `walkPlace` (it can also come second, "Faster to walk"), see "The long way
  around" below.

## The long way around (2026-11-06, owner: "Fix the route recommendation to approve of taking the long way around routes to reach a location given that it is the least amount of walking and long wait is ok. For instance, for right now, the route is not recommending taking 53rd from regenstein to vue53 for some reason.")
- Cause: `pickOptions` dropped every option slower than max(2 x walking, walking + 15 min), 30 min for the 15 min walk
  from Regenstein to Vue53. The 53rd Street Express runs a one-way loop (west on 53rd, south on Ellis, east on 60th,
  north on Stony Island / Lake Park, Harper Court, then 53rd St & Kenwood), so from Ellis Ave & 57th St it rides 12
  stops around the loop: 3.6 min walking + 19 min ride (timetable) + the wait. With one bus every ~25 min at midday the
  wait was over 7.4 min most of the time, so the 53rd was dropped (it flickered in only right before a bus came). The
  loop handling itself was right (`pathIdx` wraps past the end of route_stops). Side effect seen in `?demo=1`: with
  everything inside 800 m dropped, the 1600 m fallback offered options walking more than walking the whole way.
- Rule (core/rank.js `LONG_WAY`, `savesWalking`, `pickOptions`): an option slower than the usual limit is kept when
  (1) it walks least of all candidates (0.5 min walking tolerance, transfers not worth taking left out), (2) it saves
  walking compared with the least walking of the options within the usual limit, or walking the whole way if that is
  less: at least 5 min less AND at most half, and (3) it takes at most 60 min door to door, a long wait included. Only
  that one long way (or ties) is added, so a second boarding stop of the same loop that walks more is not listed, and a
  slow option that saves only a few minutes over a usual one (a 47 min DCC walking 0.7 min vs a 25 min 53rd walking
  4.7) is not. A ride never goes a full loop: `pathIdx` stops before the boarding stop comes round again, and no stop
  repeats inside one loop in today's data. The idle, off-route and left-the-route filters apply as before
  (core/idle.js, core/offroute.js, core/transition.js: the planner never sees those buses or their times), and a headway
  guess is never used for a route past its listed hours.
- Ranking is unchanged (least walking first), so the long way around leads when it walks least. Walking the whole way
  (`walkPlace`): first when it takes 10 min or less (owner 2026-10-30, "Close enough to walk"); not listed when a bus
  arrives before it (the "Walking the whole way" footnote); otherwise, when the top option saves walking
  (`savesWalking` against walking the whole way), second under it with "Faster to walk" if walking arrives more than
  1 min earlier, and not listed if it is about as fast; when the top option does not save walking, first ("Faster to
  walk" when more than 1 min earlier, else "Close enough to walk"). With the walk option listed (first or second) every
  bus option goes through `besideWalk`, so the long way around says "Least walking" and never "Earliest arrival".
- The card says the trade-off (`criteriaLine`): "Least walking · walking is faster" on the option that walks least but
  arrives more than 1 min after walking would. Its steps already say "Wait ~18 min, then ride ~19 min (12 stops) ...
  from schedule, est." and the total "40 min est." (live wait, timetable ride).
- Network sweep (scratch harness, every pair of stops 5 to 40 min apart on foot, Wed 2026-11-04 noon, one bus per
  scheduled route, headway waits): 5,864 pairs, the long way around leads in 209 and is listed in 282; walking moved
  from first to second in 2,081 (a bus saves walking but walking is faster); the walk card gives way to the footnote in
  333 (a bus about as fast that walks much less). At 5 PM (more lines): the long way leads in 26 pairs.
- Live, 2026-11-06 12:47 PM, Regenstein to Vue53: before = "Close enough to walk" 18 min, DCC 20 min (walks 14), DCC
  20 min (walks 17); after = 53rd 40 min est. (walks 3, live bus at Ellis Ave & 57th St in 18 min, 12 stops)
  "Least walking · walking is faster", "Faster to walk" 18 min, DCC 21 min, DCC 21 min.
- iOS: Kit `Rank.longWaySaveMin` / `longWaySaveFrac` / `longWayMaxMin`, `savesWalking`, `pickOptions`, `walkPlace`
  (`WalkPlace.caption`), `walkFirst` (= placed first), `listedOptions` (besideWalk whenever the walk card is listed),
  `criteriaLine`; DirectionsView puts the walk card first or after the first option (`dirWalkSecond`) and OptionCard
  shows `criteriaLine`. Tests: web core-rank.js "long way" (5), core-planner.js "long way" (3, the real 53rd loop and
  timetable), views-flows.js (the cards); Kit LongWayTests (the same cases), BusNumbersTests walk first.

## Trip start time (2026-11-09, owner: "Additionally, when deciding a destination, the user should have an optional trip start time. This trip start time should schedule the arrivals based on the scheduled arrival time (this should have a larger disclaimer saying that most buses tend to run late on schedule and currently the UGo shuttles don't have a way of adjusting to this issue.")
- The control: under the Start / Destination fields (`ui/views/directions.js` `whenHTML`, region `dir-when`, css `.v-dwhen*`)
  a fill capsule "Leave now" with the clock in tint and a chevron (36 tall, 44 hit area, press state, reduced motion). A
  chosen time reads "Leave at 5:40 PM" (today), "Leave tomorrow at 5:40 PM" or "Leave Wed Nov 11 at 5:40 PM"
  (`core/timetable.js leaveLabel`) and gets a clear button ("Clear the start time and leave now", `dir:when-clear`) that
  goes back to Leave now in one tap. The time lives in `D.at` for this visit only: never in the store, localStorage or
  sessionStorage (tested); a time that has passed goes back to Leave now at the next plan. A new start time ends a started
  trip, like a new endpoint.
- The wheels (`ui/views/leavepick.js`, `dir:when`): the Lines by Time sheet (`ui/settings-overlay.js`, kind `leave`, title
  "Trip start time", Cancel / Set, Escape, scrim, swipe down, browser back): a day wheel (Today, Tomorrow, then the dates
  through the timetable's last date, at least a week, at most 31; `leaveDays`), the alarm-style hour / minute / AM-PM wheels
  (`ui/wheel.js`), a live line saying what Set will do (`previewText`), the rule in one sentence, a "Leave now" button
  that resets, the official contact. It starts at the chosen time, else now rounded up to 5 minutes; opening it starts
  loading the timetable.
- What a start time means (`core/timetable.js startMode`, Kit `Timetable.startMode`): none or already past = **now** (live,
  unchanged); less than `LIVE_SOON_MIN` (10) minutes away = **live** times planned from that time (the live predictions beat
  the timetable this close; the results say "Your start time is less than 10 minutes away, so these are live times from
  then."; Start stays); later = **timetable**. Why not the timetable for a time a few minutes off: Passio's live
  predictions already cover the next half hour better than the published times, which run late (docs/TEN-PERCENT-SHORTFALLS.md),
  and switching mode exactly when Start becomes useful keeps one rule: a plan you can start is live.
- Timetable plans (`core/planner.js plan({timetable})`, Kit `Planner.plan(timetable:)`): wait = scheduled departure minus
  your arrival at the stop, ride = scheduled arrival minus scheduled departure, walks unchanged. Of the next departures (at
  most 6, within an hour of the first) the planner takes the one that gets to your stop first: the published timetable
  has trips a later bus overtakes (Oct-Nov 2026: Midway Metra's morning loops grow 10 min longer every trip) and short
  trips that never reach the stop. A loop ride past the loop's end goes on with the route's trip that starts there within
  30 min (the 53rd from Ellis Ave & 57th St to 53rd St & Kenwood). Live trips, live buses and headway guesses are not used,
  so the idle / off-route / transition filters do not apply; listed hours and service days do (the timetable has no trip
  outside them; calendar_dates add and remove services; a night route's after-midnight trips belong to the evening
  before). The long way around, least walking first and walk first are unchanged. Bus legs say `source: 'timetable'`,
  `waitSched: true`, `tripId` = "rid:service date:pattern:start"; the result says `timetable: true`, Directions' `mode`.
  `refineWalking` keeps a scheduled departure fixed and re-plans with the next one when a longer sidewalk walk misses it.
  A timetable plan is not re-planned on live updates until its start time is under 10 minutes away (then live takes over).
- The larger disclaimer (`ttNoteHTML`, css `.v-ttnote`): a warnBg card above the options (more visible than the est. notes,
  not an alarm: a clock with an alert mark in warn, never red or green): "Scheduled times, not live" and "Planned from the
  timetable. Most buses run later than scheduled, and the campus shuttles currently have no way to adjust these times for
  that, so leave extra time. For live times, plan with Leave now." (`TT_TITLE`, `TT_DISCLAIMER`; the app's own words say
  "the campus shuttles", never "UGo", owner decision 2026-10-15), the outside-the-timetable note when the date is past the
  timetable's own dates (weekly pattern, holidays unknown, as Lines by Time), then "Unofficial." and the official contact.
  Every time reads as scheduled: "Scheduled bus at X 5:45 PM est.", "from the timetable", the card line "Scheduled bus 5:45
  PM at X, est." (no live dot, no bus number); the per-plan stale note is not shown (no live data used; the status banner
  still flags the feed). Instead of Start: "Start appears 10 minutes before your start time, when live times take over."
  (no trip, so no alerts or notifications for a plan for later). Nothing on the timetable then: "No scheduled shuttle
  trip" with the walk; the timetable not loaded: "The timetable could not be loaded. Check your connection, or plan with
  Leave now." with a Leave now button.
- Data: `web/data/timetable.json` (tools/build_gtfs.py `build_timetable`, about 11 kB; docs/DATA.md), loaded by
  `data/timetable.js loadTimetable` only when a start time is chosen or the sheet opens (never at boot: not in
  STATIC_FILES, so first paint never waits for it), precached by the service worker; the daily Pages deploy rebuilds it;
  the iPhone app bundles it and its daily schedule check downloads it with the set (`StaticLoader.files`).
- iOS (same rules and words, Kit `Timetable` = core/timetable.js + data/timetable.js): `TimetableData.parse`,
  `Planner.plan(timetable:)`, `BusLeg.waitSched`, `RideSource.timetable`, `TripInfo` "Scheduled bus at"; App
  `LeaveTimeRow` in the Directions card, `LeaveTimeView` (day wheel + hour / minute / AM-PM wheel, Cancel / Set, Leave
  now), `TimetableNote`, `AppModel.planStart` / `setStartTime` / `DirectionsState.at` + `planMode`. Tests: web
  core-timetable.js (14, the shared golden file included), data-timetable.js (4), views-tripstart.js (8),
  e2e-tripstart.js; tools/test_timetable.py (7); Kit TimetableTests (the same cases + `Fixtures/tripstart_golden.json`,
  a copy of web/tests/fixtures/tripstart_golden.json written by web/tests/tripstart-golden.html: 48 plans with the stops,
  route stops and timetable they were made from, replayed on those, so a data refresh never breaks it; refresh both
  copies only when the planner changes).
- Examples on the committed timetable (Tue Nov 10, 2026): Regenstein to Vue53 at noon = the 53rd Street Express from Ellis
  Ave & 57th St at 12:07 PM round the loop (its 12:30 PM trip) to 53rd St & Kenwood at 12:31 PM, 32 min door to door,
  walking 3.6 min, "Faster to walk" (15 min) under it; at 5:40 PM = East from Regenstein Library (N) at 5:45 PM to 53 &
  Kimbark (EB) at 5:48 PM, 10 min, then three more East / Central / North options (the 53rd's 6:00 PM trip is a 55 min
  loop that night, too slow).

## Line replaces line: Back after a line opened from a line (2026-11-02, owner: "Pressing back after selecting a specific line to view should not shift to the previous line but rather go to the previous menu view entirely")
- `ui/router.js navigate`: a view registered with `replaceSelf: true` (only `route`, ui/views/route.js) that is opened
  while the same view shows another id (a map line tap via main.js onLineTap, a bus tap via onBusTap) does not push the
  current entry: the new route page takes its place, so a route page never sits directly on another one in the back
  stack. Back then returns to the menu the first route page came from (My Routes / a custom route with its params and
  detent, the Routes list, a stop, Alerts, Current trip, search results). Route > stop > route keeps every step (the
  stop sits between them); a route already on the stack still pops back to it (no loops). The browser's back, Escape
  and the header Back all call `back()` (main.js keeps one history entry while in a sub view), so they agree.
- iOS: `AppModel.showPage` (used by `push` and `busTapped`) replaces a `.route` on top of the path with the new one.
- Tests: tests/ui-shell-router.js (4: My Routes > Central > 53rd > Back, from any menu, route > stop > route, stop >
  stop still stacks), tests/e2e-backnav.js in e2e.test.html (3, the real app with real map line taps: My Routes >
  Central > 53rd Street Express > Back or browser back = the custom route page, unchanged; Routes list > line > map tap
  on another line > Back = Routes list; a single line > Back and browser back). sw `sb-v2-80`.

## Add to Home Screen prompt (2026-11-09, owner 2026-11-07/09: "If the app/website is not opened from the home screen, create a popup that clearly shows how the user could add the app to their home screen. This notification should be closable but make the top of the notification clearly say: Add this website as a home screen app!. The instructions should use the actual apple safari or chrome symbols to make it as intuitive as possible. if there is a way that you could do it for the user where they just press a button, do so. If the app is opened from the home screen, do not show this notification.")
Website only (the iPhone app is a native app). Modules: `core/install.js` (the shared check, browser detection, the
show rules, the memory), `core/installsteps.js` (the words and steps), `ui/install-prompt.js` (the card), main.js (the
install event, start, the Settings action), `views/settings.js a2hsRowHTML`, css/base.css `.a2hs*`.
- **Installed = never.** One check, `isInstalled(installEnv())`: `navigator.standalone` (iPhone / iPad Home Screen apps)
  or a display mode only an installed web app has (standalone, fullscreen, minimal-ui, window-controls-overlay). In the
  installed app main.js never loads the popup and Settings has no row. `core/lochelp.js locEnv` and `data/usage.js
  appKind` use the same check (the usage rows keep app = "home-screen" / "browser"; the install choice is not reported).
- **When it shows by itself** (`autoBlocker`, pure): not installed, not in demo mode, not under the tests' seam
  (sessionStorage `sb-a2hs-off` = "1", set by every real-app test page), a browser that can install (`installPlatform`
  is not "none", or the browser offered its own install), never after an install from this browser or "Don't show
  again", and at most once every 14 days counted from the later of the last show and the last close (`RESHOW_DAYS`;
  a rider who leaves it open is not asked again on a reload either). Timing, rider safety first: `SHOW_AFTER_MS` 4 s
  after the live feed first answered (store liveLoaded or failed: the next bus is on screen first), `MAX_WAIT_MS` 12 s
  at the latest; a due card waits (`RETRY_MS` 5 s, `waitReason`) during a trip (journey.kind "plan"), with the sheet
  expanded, Settings / Lines by Time or a dialog open, a focused text field, a hidden page, or while the feedback button
  pings. The feedback button in turn never pings while the card is open (`pingBlocker` "install card open",
  `#a2hs[data-state="open"]`). A trip started while it is up: it closes quietly (no close remembered).
- **The card** (`#a2hs`, inserted after `#ctxbar`, so the focus order is the top rows, the card, the sheet): a non-modal
  `role="dialog"` (aria-modal false, labelled by its heading, described by the why line); no focus taken when it shows by
  itself. Under Row B (or under the trip chip), in the leading column so the Settings and feedback circles keep theirs
  (width min(360, screen - 24 - 44 - 8)); its height stops 8 above the collapsed sheet (the next bus) and scrolls; it
  moves down with Row B when the status banner shows, so a stale-feed warning is never covered; hidden while the sheet is
  expanded; inert under Settings. Solid in the glass family (glass spec 5.1: content is solid; 12.1 has no blur budget for
  a card this size): `--glass-solid` with the glass rim, edge and shadow, `--r-glass`, `--z-chip`; text label / label-2
  (contrast tested >= 4.5:1). Entrance: 220 ms rise and fade (reduced motion: none).
- **Words** (`core/installsteps.js`): heading `INSTALL_TITLE` "Add this website as a home screen app!" (exactly the
  owner's), then one line on why: iPhone "It opens full screen like an app, one tap from your Home Screen. There, bus
  alerts can also arrive as notifications (iOS 16.4 or later) while the app is open or was just used."; Android "It
  opens full screen like an app, one tap from your home screen."; computers "It opens in its own window like an app, one
  click away." Close = a 44 button named "Close" (a 32 fill circle with a cross; Escape inside the card does the same);
  last a small "Don't show again". Toasts: "Add to Home Screen stays in Settings." (Close), "It won't show again. Add to
  Home Screen stays in Settings.", "Added. Open Straight Bussing from your Home Screen." / "Installed. Open Straight
  Bussing from your apps."
- **One button where the browser can install for the rider.** Chrome, Edge and Samsung Internet (Android and computers)
  fire `beforeinstallprompt`: main.js prevents it (no mini-infobar) and keeps it from its first module run; the card
  then shows ONE primary button, "Add to Home Screen" on phones, "Install app" on computers, whose tap calls `prompt()`
  synchronously; accepted (or `appinstalled` from the address bar or menu, recorded by main.js even before the card
  exists) = installed for good, dismissed = a close. The steps fold away under "Other ways to add it". An offer that
  comes while the steps show swaps in the button. iPhone and iPad have no programmatic install: always steps.
- **Steps with the browsers' own glyphs** for the browser in hand (`installPlatform`, user agent read on the device only),
  numbered, each glyph inline at text size in a key-like chip with alternative text (`INSTALL_ICONS`: "Share button",
  "More button", "Add to Home Screen", "Menu button", "Install button", "App available button"); the other browsers fold
  away under "Other phones and browsers". Glyphs are Lucide lookalikes in ui/icons.js (`share` = square and arrow up,
  `square-plus`, `ellipsis`, `ellipsis-vertical`, `monitor-down`, `menu`, and a drawn `apps-plus` for Edge): Apple's SF
  Symbols license does not allow them on the web; Lucide (ISC) is already in Settings > Credits and About.
  - iPhone / iPad Safari: "Tap Share. Don't see it? Tap More next to the address bar first, then Share." / "Scroll down
    and tap Add to Home Screen. Not in the list? Tap "View More" first." / "If you see "Open as Web App", leave it on.
    Then tap Add." This covers iOS 26 and later in the default compact tab layout (Share sits behind the More button at
    the end of the address bar), the Bottom / Top layouts and iOS 17 and 18 (Share in the bottom toolbar on iPhone, at
    the top on iPad), the share sheet's "View More", and iOS 26's "Open as Web App" switch (on by default; earlier
    versions have none). Apple's guide lists iOS 27 as current; no change to this flow was found for it.
  - Chrome on iPhone: Share at the right end of the address bar, Add to Home Screen, Add. Other iPhone browsers: their
    menu, Share, Add to Home Screen, else Safari. In-app browsers (Instagram, the Google app, a web view): open in
    Safari first.
  - Android: Chrome's menu (three upright dots), "Add to Home screen" or "Install app" (the words differ between
    versions), "Install"; Samsung Internet's menu, "Add page to", "Home screen"; Firefox's menu; in-app: open in Chrome.
  - Computers: Chrome's install icon at the right end of the address bar, or the menu, "Cast, save, and share", "Install
    page as app"; Edge's "App available", or the menu, "Apps", "Install this site as an app"; Safari on a Mac (macOS
    Sonoma or later): Share or File, "Add to Dock". Firefox on a computer cannot install: no card (unless an install
    event comes).
  - Sources (checked 2026-11-09): MacRumors "iOS 26: Add Web App or Bookmark to iPhone Home Screen" (three dots right of
    the address bar, Share, Add to Home Screen, Open as Web App, Add); iPhone Life "How to Add a Website to Your Home
    Screen" (tested on iOS 26.4: More, Share, maybe View More, Add to Home Screen); Apple Support "Turn a website into an
    app in Safari on iPhone" and "Bookmark a website in Safari on iPhone"; Google Chrome Help "Create shortcuts for
    websites" (iPhone) and "Use web apps" (Android, computer); Microsoft Learn "Use Progressive Web Apps in Microsoft
    Edge"; Samsung Internet guides (menu, Add page to, Home screen). To confirm on a real iPhone (owner QA).
- **Memory** (`core/install.js`, core/storage.js, so demo writes stay in memory): localStorage `sb:a2hs` =
  `{shownAt, closedAt, never, installedAt}` (ms); blocked storage = this page load only. privacy.html "Your settings"
  (effective November 9, 2026) lists it and says the browser / device is read on the device only and nothing is sent.
- **Settings > Add to Home Screen**: a quiet row right above About ("Open it full screen like an app: the steps for this
  browser"), only outside the installed app and demo mode; action `install:open` (main.js) closes Settings and opens the
  card with focus on its heading (Close returns focus to the Settings circle). So a closed card is never a dead end.
- Tests: core.test.html core-install.js (the check, the user agents, the rules, the memory) and core-installsteps.js
  (words, glyphs, steps per browser); install.test.html install-prompt.js (the card: words, glyphs, button, waits,
  Close / Escape / Don't show again / installs, 14 days) and install-app.js (the real app: the install event kept and
  remembered, demo untouched, the Settings row, the Home Screen app, an iPhone Safari first visit with placement,
  contrast and no blur, the stale banner, the expanded sheet, Close and 14 days, Don't show again, the one-tap button,
  trip / demo / seam, privacy.html). sw `sb-v2-147`. Not yet seen on a real iPhone or Android phone.

## Route search on the Routes list (2026-11-04, owner: "You should be able to search routes from the routes menu which will bring them to the top. Allow keywords and smart search such as allowing 53rdst -> 53rd Street or 53rd St -> 53rd Street etc.")
- Logic `core/routesearch.js` (pure; iOS Kit `RouteSearch.swift` ports it 1:1):
  `buildRouteIndex(items [{id, short, long, stops:[names]}])` / `routeIndexFor(state, ids)`, `searchRoutes(index, q)`
  -> `[{id, score, stop?}]` best first (ties keep the list order), `splitByHits(ids, hits)` -> `{top, rest}`,
  `matchText(n)`, `routeWords(s, typing)`, `canon(w)`, `ordinal(digits)`, `TIER`, `CANON`.
- Text: `core/text.js norm` (the place search's: case, accents, punctuation, "/" and "&"; data/places.js now imports
  `norm` and `near1` from there), then letters split from digits with the ordinal dropped ("53rdst" = "53rd st" =
  "53 st"; the right suffix for the number or a wrong "th" / "nd" / "rd"; a wrong "st" stays a word: "53st" = "53
  street"; while typing, the start of the suffix: "53r"), number words ("fifty third" = 53), "and / the / of / for /
  at / to" ignored, abbreviations both ways (`CANON`: st / str street, ave avenue, blvd, dr, exp / expr express, ctr /
  cntr center, dt downtown, sth / nth, n / s / e / w as whole words, apt(s), hosp, sta / stn, univ, lib, ln line).
  Keywords: the short name (AP, DX, CEN, ...), every long-name word, the names of the route's stops. One typo
  (`near1`) on words of 4+ letters, never on the first letter of a 4 or 5 letter word ("west" is not "east").
- Ranking: exact short / long name 100; start of a name 90; every typed word a name word or its start 80+; the same
  after abbreviations 70+; name words plus the words of ONE stop 60+ (the hit names the stop); a name word with a typo
  50+; a stop word with a typo 45+. In a tier + 3 x the mean word weight (1 exact, 0.85 start, 0.7 typo) - 0.5 per
  long-name word not typed (max 3). Single letters only match the start of a name or a name word (no stop matches).
- View `ui/views/routes.js`: a third region `[data-region="routes-search"]` between the top (Edit map order + custom
  bar, still the first control) and the body: `searchHTML` (label "Search routes", placeholder "Search routes or
  stops", clear button "Clear route search", a visually hidden aria-live count). It is drawn once per mount and never
  rebuilt (patch only toggles `hidden`: map-order mode, no routes yet), so typing keeps focus and caret. Typing sets
  `R.q` (module memory: kept for the session, e.g. route page and Back, never stored) and patches the body:
  `listHTML(state, now, q)` = alerts as before, then "N routes match" with the matches best first (each row as usual:
  status, grayed + eye when hidden, plus "Stops at <stop>" for a stop match) or "No routes match" + Clear search,
  then the divider "Other routes" ("All routes" with no match), Show all / Show running / Hide all (unchanged scope
  and states), and the usual groups without the matches. Within the station filter (`routeIds`). Escape in a field
  with text clears it (consumed; an empty field lets Escape go Back); Enter hides a phone's keyboard; focusing the
  field opens the sheet (`setDetent("full")`). The live count follows 400 ms after typing stops.
- iOS `RoutesView`: the app's `SearchField` (clear label "Clear route search", identifier `routesQuery`) under the
  bar; `AppModel.routeMatches` (index cached per `staticVersion`), the same sections and wording, `RouteRow(stop:)`,
  a VoiceOver announcement of the count; UI test `testRouteSearch`.
- Tests: tests/core-routesearch.js (core.test.html: owner examples, keywords, words, the golden file),
  tests/routes-search.js (routes.test.html: placement, order, stop line, no match, filter, hidden rows, escaping, the
  mounted field keeps focus and caret, x / Escape / Clear search, nothing stored, order mode). Golden
  `web/tests/routesearch-golden.json` (a frozen copy of the route and stop names + every case's answer;
  `python tools/gen_routesearch_golden.py`, cases in tests/routesearch-cases.js) is checked by the web test and by
  Kit `RouteSearchTests` (ios.yml also runs when it changes). sw `sb-v2-86`.
- Active routes first (2026-11-05, owner: "Searching routes in the routes menu should still show results if they are
  inactive (the top results, unless the name is clearly specified, should priortize active routes--make it clearly
  show which ones are active by graying them out in results)"): every route stays findable (all of routes.json, Move
  In Charter included; only the station filter narrows the list, as before). `core/routesearch.js
  rankByActive(hits, active)` (Kit `RouteSearch.rankByActive`): a route the query names (score >= `NAMED_MIN` 88.5:
  exact name or the start of one) stays on top in score order whether or not it runs; then the matches operating
  now, then the rest, each by score. `active` = the Show running rule (`operatingIds` / `AppModel.operatingRoutes`: a
  bus reporting, or scheduled now with no live location); with live status unknown (`liveNotKnown` / `!liveLoaded ||
  liveOutage`) it is null: no reordering and no graying (an outage is never "not running"). `routeMatches(state, q,
  now)` returns `{top, stopOf, active}`. A match that does not operate now is drawn `.v-routerow.is-idle` (gray chip
  via `filter: grayscale(1)`, the name in `--text-2`, both AA in light and dark) and its status says so in words:
  `notRunningText` = myroutes.js `restingText` ("Not running now · Scheduled from 4:00 PM today", "Not running today")
  with "Not running now · " added where it does not start that way ("Not running now · No more service today").
  A hidden route keeps its own look (`.is-off` fade, crossed-out eye, "Hidden from map and times"); hidden and not
  running shows both, the hidden line on its own line (one middle dot per line). iOS `RouteRow(idle:)` the same
  (`.grayscale(1)`, `Schedule.restingText`). Golden file `active` cases (19: "metra" with one Metra line running,
  "53rd" named but not running, "drexel" / "drex" / "drexl", unknown status) replayed by both tests. sw `sb-v2-89`.
- Results first (2026-11-05, owner: "Routes that come up in searching for my routes should appear right under the
  search bar above the phone numbers and other information."): with text in the field `listHTML` starts with "N routes
  match" + the matches (or the "No routes match" card + Clear search); the station filter chip, the feed notice (No
  live locations / No shuttles running / Live bus status unavailable), "From the shuttle operator", the "Other routes"
  divider, the bulk capsules, the groups and the calls / official page follow. Nothing is removed (rider safety: the
  alerts and both numbers stay on the page, below the matches). With a station filter the heading names it ("1 route
  matches at Main") and an empty result says "Only routes to Main are searched. Clear the station filter to search
  every route." Empty field: the old order. iOS `RoutesView` the same (`matchSection(station:)` right after
  `searchSection`). Tests: tests/routes-search.js (the two "matches ... lead" cases).
- Glass web (2026-11-05): Edit map order is the sheet header's action (`routesMetaHTML`), so the search region sits
  between the custom-route bar and the body; the "No routes match" state is an empty-state card; the clear button is
  `circle-x-fill` (css `.rt-search`, `.rt-qx`, `.rt-qdiv`, `.rt-qnone`, `.rt-why`).

### Context bar stays when the sheet is expanded (2026-11-04, owner: "When the menu is expanded, the current trip showing at the top of the screen should still show (same way as the settings button)")
Web since 2026-11-05: the glass trip chip does this ("Glass redesign: shell contracts", "Trip chip at the full detent");
the paragraph below is the pre-glass web and the iPhone app.
The map context bar (#ctxbar: "Only showing routes for: <trip>" + Show all, "My route: <name>" + Clear, "Lines active
at <time>" + Clear) no longer hides at the full detent. Like the status pill it keeps its place under the search bar and
the full detent stops 8 px below it: sheet.css shortens `--v-full` by `--ctx-h` (ui/contextbar.js keeps it = the bar's
real height, so larger text works) when the bar shows, by both heights when the pill shows too. Only the expanded sheet
moves when the bar comes or goes; peek never does (tests ui-shell-layout.js, ui-shell-e2e.js "context chip"). The
locate and feedback buttons still step aside at the full detent. iOS: RootView `ctx` no longer checks `.full`; the bar
is part of `chromeH`, so the expanded sheet stops below it the same way.

## Faded buses, trip-only lines, thinner lines without outlines (2026-11-04, owner: "The buses on faded routes should also be faded. If on a trip, only the lines on the particular trip should be displayed.", "Remove the outlines on each line.", "Make the bus lines slightly thinner from the zoomed out view to not overclutter the map.")
- **One rule, core/visibility.js.** `tripRoutes(state)` = the trip in progress (`journey.kind === 'plan'`): its bus legs'
  routes, `[]` for a walk. `mapHidden(state)` = every route but the trip's while a trip is in progress (a walk draws no
  bus line), else `effectiveHidden`; `mapVisibility().hidden` is `mapHidden`, so main.js gives the network and the buses
  the same answer. A display rule only: nothing saved changes (hiddenRoutes, custom routes), and every line comes back
  when the trip ends or is cancelled. Lists and arrivals keep `effectiveHidden` (a walk still hides no route there).
  `mapFocus` gives no focus during a trip (a walk would otherwise bring back a custom route's highlights), except a
  route page the rider opens: it still draws that route (focused routes are drawn even when hidden), the trip's lines
  dimmed (owner to confirm). The Directions preview before Start is not a trip: every line stays, dimmed under the plan.
- **Faded buses.** `busFaded(rid, focus, plan)`: with routes in focus (route page, station filter, a custom route's
  highlights) a bus off them is faded; with no focus and a plan drawn (Directions, a started trip; map.js passes the
  plan's bus-leg routes as `plan`) a bus on a route the plan does not ride is faded; the bus to catch never is, nor the
  bus you ride. These buses used to be hidden while a focus was set (web) or drawn at full strength (web with a plan,
  iOS with a focus); now they show, faded. Faded (layers.js `dress`, css `.is-faded`): scale .8, opacity .42, under the
  other buses (z offset 300), no pulse, and no tap (`pointer-events: none`: a tap there reaches the map, its stops and
  its lines in focus). Label, heading and number stay; a stale faded bus keeps the gray stale edge at opacity .32.
- **No outlines.** Route lines, planned bus legs and the walking dots are drawn without the white (light) / dark gray
  (dark) casing (`sb-casing`, `sb-plan-casing`, `sb-walk-casing` and their panes are gone; the planned bus leg is
  `sb-plan-bus`). The dashed walk stays legible on both basemaps. Weakest without an edge: the yellow 53rd Street
  Express on the light basemap and the dark blue line on the dark one (for the owner; no edge added back). The dark map's
  dark lines are drawn lighter since 2026-11-06: "Route colors on the dark map" below.
- **Thinner zoomed out.** `layers.js lineWeight(z, focused)`: 30% thinner up to zoom 15 (3.5 px at the campus view, was
  5; 2.8 at z13), 15% at z16, unchanged from z17 (6 / 6.5 px); a focused route keeps the full weight so it reads above the
  rest and its chevrons fit. `lineTapWidth(z)` keeps the line tap reach as it was.
  **Web since 2026-11-05 (glass transfer): thinner at every zoom**, the experimental build's widths (owner there:
  "Remove the outlines for the lines but make the lines themselves thinner"): `LINE_WIDTHS` z13 2, z14 2.25, z15 3, z16 4,
  z17 5, z18 6 px, a focused line + `FOCUS_EXTRA` 2 at full opacity (the rest of the network 0.9, dimmed 0.2),
  `lineWeight(z)` has no focus argument any more. The iPhone app keeps the 30%-zoomed-out rule below.
- iOS: Kit `RouteVisibility.tripRoutes / mapHidden / busFaded` (VisibilityCustomTests), `RouteLineWidth.scale(zoom:)`
  (0.7 to 1 in 0.05 steps); AppModel `mapPlanRids`, `buildLayers` (focused routes drawn even when hidden, every line
  dimmed while a plan is drawn, as the web), MapScreen (faded `BusMarker` without a button, faded buses first, non-focused
  lines `width x MapCameraModel.lineScale` set when a camera move ends). The iPhone never had line outlines.
- Tests: core-custom.js (trip-only lines, walk, busFaded), map-layers.js (no outline, weights, faded buses, taps, plan,
  stale + faded, the bus you ride), map-direction.js, map-trip.js, e2e.js (the Directions preview fades the other buses;
  a started trip draws only its lines and buses; all come back after End trip). sw `sb-v2-88`.

## Route colors on the dark map (2026-11-06, owner: "Outline or change coloring of the dark shuttles to make them more noticable.")
- **One rule, core/routecolor.js.** `darkRouteColor(color)`: a route color with 3:1 against the dark land (`DARK_LAND`
  #202124 = style.js `PALETTE.dark.bg`) is drawn as published; a darker one is lifted by `liftForDark(color, bg, min)`:
  OKLab lightness up in 0.005 steps, hue and chroma kept (chroma only cut where sRGB cannot show it), until it has 3:1
  against the land AND the street fill (`DARK_STREET` #3A3B40 = `PALETTE.dark.minor`) and a badge in it carries AA text
  (`badgeTextOk`, core/esc.js textOn). `mapColor(color, dark)` (cached) = the published color on the light map,
  `darkRouteColor` on the dark one. The light map never changes.
- **What it draws.** map/layers.js: lines (focused ones too), one-route stop rings, chevrons (their color is textOn of the
  drawn line color) and bus badges (`--c`, `--t`; the heading notch follows `--c`); map/map.js renderPlan: planned bus
  legs and their board / alight rings. `MapApi.setTheme` recolors in place (network `setDark`: setStyle on the same paths;
  bus layer `setDark`: the badge's CSS variables; a drawn plan is redrawn), and `createMap(id, {dark})` starts in it.
  The sheet's route chips keep the published colors (they have their own ring rule against the card, spec 4.3).
- **The numbers (dark map, contrast against land / street fill, badge text).** Downtown Campus Connector #0E5700 1.83 /
  1.27 -> #509446 4.34 / 3.01; Regents Express #393B79 1.59 / 1.10 -> #7A80C5 4.39 / 3.04; Apostolic #0000FF 1.87 / 1.30 ->
  #487FFF 4.41 / 3.06; Friend Center/Metra #8C4600 2.29 / 1.59 -> #BE743D 4.41 / 3.06; Move In Charter #843C39 2.06 / 1.43
  -> #BD6F6A 4.33 / 3.00. Their badge text turns from white to #111114 (5.0 to 5.2:1; white would be 3.6:1). The other ten
  are 3.2:1 (Red Line/Arts Block) to 12.9:1 on the land and unchanged.
- **Why not more.** 3:1 against the main roads' lighter fill (#4D4E55, about 1 px each side of a line at zoom 15 to 17)
  needs luminance 0.325: ten of the fifteen colors in one light band (Red Line salmon; Friend Center/Metra 0.047 from
  Apostolic/Drexel in OKLab, closer than the closest published pair, 0.064). The lifted five stay at 0.060 or more from
  every other route (tests). **No edge:** a 1 px light edge on a 3 px line washes it toward gray and brings back the outline
  the owner removed on 2026-11-04.
- **Light map (not changed, for the owner):** under 3:1 against the light land #F5F3EE: 53rd Street Express 1.12, South
  Loop Shuttle 1.77, Central 1.93, East 2.19, Apostolic/Drexel 2.58, Drexel 2.91, North 2.95.
- iOS: Kit `RouteColor` (the same functions, bit for bit: RouteColorTests on the shared golden
  `web/tests/fixtures/routecolor_golden.json`); AppModel `buildLayers` gives each `MapLine` / `MapChevron` a `darkColor`,
  MapScreen picks it by `colorScheme`, planned bus legs and `BusMarker` (fill, heading triangle; text `RouteColor.textOn`
  in dark) use `RouteColor.mapColor`. The bus number chip keeps the published color (it sits on white). MapKit's dark map
  is lighter and bluer than the web's (land #384A61 in the CI simulator shots, run 42269968432): there the five go
  from 1.03 to 1.29:1 to 2.43 to 2.48:1, level with the mid-tone routes (Red Line 1.80, Midway Metra 1.90, South 2.32,
  North 2.77, Drexel 2.80) but under 3:1; 3:1 on that land would put Friend Center/Metra 0.049 from Apostolic/Drexel.
  The badges there also carry a white 2 pt ring.
- Tests: core-routecolor.js (golden, every real route, hue kept, routes kept apart), map-layers.js (lines, stop rings,
  chevrons, badges, plan legs, theme switch in place, dark launch), map-style.js (the palette link). sw `sb-v2-139`.

## Lines stay on the roads through zooms (2026-11-06, owner: "When switching line views while zoomed in, the map sometimes glitches the routes to not be matched to the roads. Fix this.")
- **Cause (Leaflet 1.9.4, measured in headless Edge).** Every line-view switch frames the map with a 0.6 s flight
  (`fitTo` = flyToBounds, `flyTo`). A flight cut short by `map._stop()` ends with no `zoomend`: Leaflet's drag handler
  calls `_stop()` when a finger or the mouse drags the map during the flight (setView and a new flight call it too).
  The SVG renderers reproject their paths only on `zoomend` / `viewreset` but move their viewBox to the new zoom at
  `moveend`, so the route lines, stops, chevrons and the plan stayed drawn at the scale of the zoom the flight started
  from (zoomed in at 17 and cut at 15.6: 1,000 to 8,200 px off the roads) until the next zoom. The same cut left
  maplibre-gl-leaflet in its zooming state (basemap sync paused), the bus layer's glides paused (no badge moved) and
  `sb-zooming` on the map (building names hidden). Second, a network redraw during a flight or a wheel / double-tap zoom
  animation (Back, Hide all, a custom route or Lines by Time cleared) projected the new lines at that frame's zoom
  inside renderers still framed on the start: 700 to 5,000 px off for the rest of the animation. And a fit asked for
  during a zoom animation ran on top of it (the animation's end jumps the view back mid-flight; a non-animated fit
  was dropped).
- **Fix (map/map.js).** `syncView(map)` (installed first by `createMap`) wraps `map._stop`: a zoom that started and
  is cut (not a CSS zoom animation, which ends by itself) gets `zoomend` then `moveend` at the view where it stopped,
  the way Leaflet ends a finished flight, so every layer settles there. `drawNetwork` (and the plan's dimming redraw)
  goes through `drawNet`: while `midZoom()` (a zoom started and has already moved the view) the latest network is held
  and drawn once at `zoomend`, against the final view; the lines drawn before stay, on the roads; `NET_HOLD_MS`
  (1.5 s) caps the hold (a long pinch). A redraw at the first frame of a flight (opening a route: navigate, then fit)
  is not held. `fitTo` / `flyTo` asked for during a zoom animation start when it has ended (`afterZoomAnim`, the
  latest request wins). Line taps (`lineAt`) project the drawn lines at tap time, so they use the final geometry.
- **Measured** (scratch matrix: open a route, Back, another route, line tap, custom route on / off, Hide all,
  Show all, Show running, Lines by Time on / off, Directions preview, trip start / end; each during a flight, cut by a
  drag, and during a wheel zoom, from zoom 17): after settling, every path within 1.4 px of the basemap (rounding;
  before, the eight cut cases were 990 to 8,200 px off); during flights within 2 px of the map, during zoom
  animations within 2.1 px of the basemap. Sheet drags never move the map.
- iOS: the lines are MapKit `MapPolyline` content drawn by MapKit with the camera (and `lineHit` converts at tap time),
  so the app has no equivalent; unchanged.
- Tests: `web/tests/map-viewsync.js` (map.test.html): a fit cut by a synthetic drag ends with zoomend then moveend,
  the held switch is drawn there, every path (lines, stops, chevrons) projected at the final zoom and drawn within
  1.5 px of `latLngToContainerPoint`, a line tap names the line; switches during a flight are held and drawn once at
  the end; the NET_HOLD_MS cap; buses glide again after a cut flight. Flights are stepped with Leaflet's own
  `_moveStart` / `_move` (headless virtual time starves requestAnimationFrame). sw `sb-v2-141`.

## Redesign: layout and shell contracts (2026-11-03, docs/DESIGN-SPEC.md; owner brief "Straight Bussing New Version.txt")
The navigation structure is unchanged (search bar with clock and gear, three sections in the bottom bar, sheet with two
resting states, back stack, Settings and Lines by Time overlays); what changed in the shell and the contracts views use:
- **Tokens** (`css/tokens.css`): the spec's token table under its CSS names; the old names stay as aliases. Root = body
  size (`html { font-size: 106.25% }`, `-apple-system-body` on iPhone Safari); every type role is `calc(1rem * n / 17)`.
  `js/ui/frame.js initTextSize` sets `html[data-text]` = `default` (< 20 px root), `large` (20 to 27), `ax` (28+);
  stylesheets stack rows, buttons, option lines and the sheet header's trailing slot at `ax`.
- **Icons**: `js/ui/icons.js` is the one set (`svg(name, size, {cls, stroke})`, `pair(name)` for outline / filled);
  `index.html` inlines the same SVGs for the static chrome; `components.js icon()` maps the old names onto it.
- **Sheet** (`css/sheet.css`, `js/ui/sheet.js`): opaque `bgSheet`, no backdrop blur; `--v-peek` is set on `#app` from the
  measured header height (first measurement without a slide), so the collapsed sheet grows with text; `.is-scrolled`
  shows the header hairline. Header markup: `.titletext` holds `#title` and `#subtitle`; `#titleRight` is the
  trailing slot.
- **View header contract** (main.js `renderHeader`): `def.title(state, o)`, `def.subtitle(state, o)` and
  `def.metaHTML(state, o)` (trusted markup built with esc(); else the plain-text `def.meta`), with `o = {detent}`; the
  header re-renders on every store change, on a sheet state change and on the bus event `sheet:header` (a view's own
  state changed, e.g. Directions selected another option). Header actions (`[data-action]` in `#titleRight`) are bound
  like the content's. Users: nearby (badge + ETA + live dot; during a trip the next step over "Trip to X" with Arriving
  In when collapsed, "Current trip" when expanded), stop (next arrival), route (`routeStatusText`), directions (selected
  total), routes (`routesMetaHTML`: Edit map order), myroutes (`myRoutesMetaHTML`: New).
- **Status** (`js/ui/pill.js`): `#pill[data-form]` = `chip` (simulated buses: 32 pt capsule, whole chip is the button)
  or `banner` (every feed state: full width, opaque warn / danger background, first sentence Semibold via
  `setPillText`). `--pill-h` and the expanded state below the banner work as before; the locate button moves under a
  banner. The banner's action (Retry or See alert, never both) is the FIRST child, a fixed 84 x 44 `.pillslot` on the
  leading edge (owner 2026-11-03, spec 10.3): after a Retry tap `pill.js` keeps the banner's height and content until
  `RETRY_HOLD_MS` (2.5 s) after the last tap; if the feed answers meanwhile it says `BACK_MSG` ("Live data is back.")
  with a check and Retry absorbs taps (`aria-disabled`), so the trip chip (whose Show all ends the trip) never slides
  under a tapping finger. Repeated taps join the running poll (`data/live.js pollNow`). Tests: `ui-shell-pill.js`
  (slot order, the hold) and the e2e "Retry tapped again and again during a trip".
- **Trip chip** (`js/ui/contextbar.js`): badges (up to 3, then "+N"), "Trip to X" / "Routes to X" / the Lines by Time
  name / the custom route's name, Show all / Clear; only the label truncates; no marquee.
- **Toast** (`css/base.css`): 12 above the collapsed sheet, 12 above the bottom bar when expanded, hidden while an
  overlay (Settings, Lines by Time) is open.
- **Map** (`js/map/layers.js`): `lineWeight` by the spec table (thinner since 2026-11-04: `LINE_WIDTHS`), `FOCUS_EXTRA` 2,
  no casing (the 2026-11-03 `CASING_EXTRA` / `casingClass` flip was removed on 2026-11-04), `stopStyle(z)`, `routeLabel` = the badge's chipText (never
  truncated), `notchRadius(w, h, deg)`; dimmed lines are drawn without casing. `js/map/landmarks.js` takes an `avoid()`
  callback (the location dot). `css/map.css` reads `--sb-accent` (tintFill) and `--sb-tint` (tint).
- Performance rules kept: the sheet's `--drag` stays non-inherited, `will-change` only while dragging, content insets
  change after a settle, bus markers update in place on requestAnimationFrame; at most four blurred elements.
Deviations from the spec: `docs/redesign/NOTES-web.md`; screens: `docs/redesign/after/web/`. sw `sb-v2-85`.

## Glass redesign: shell contracts (2026-11-04, docs/DESIGN-SPEC-GLASS.md, a delta on DESIGN-SPEC.md)
Apple Maps' iOS 26 layout in Liquid Glass; functions, words and states unchanged. What moved and the contracts views
and tests rely on:
- **Glass** (`css/tokens.css` glass tokens, `.glass` in `css/base.css`): only the control layer over the map (tab bar,
  search circle, Settings circle, lower-right group, simulated-buses chip, trip chip, the collapsed card's plate, the
  feedback circle as the one tinted glass).
  `#app.is-moving` (ui/sheet.js, while the sheet drags and settles) and `.glass--moves` make moving glass solid;
  `html.glass-lite` (ui/frame.js `initGlassLite`, a slow device) and Increase Contrast / Reduce Transparency make all
  glass solid. Budget: at most 6 blurred surfaces on at most 22% of the screen at rest (e2e "glass budget").
- **Top rows** (fixed, `css/base.css`): `#pill` = Row A (banner form, topmost, Retry / See alert slot leading, 2.5 s
  hold) or Row B leading (chip form); `#topbar` = the Settings circle (Row B trailing); `#ctxbar` beside Settings or
  under the chip. `--banner-h` (from `--pill-h`), `--row-b-top`, `--ctx-top` on `#app`.
- **Bottom row** `#bottomrow`: `<nav id="tabs" class="tabcap">` (the three sections, `.tab-pill` moved by `--tab-i`,
  written by main.js) and `#searchBar` (the search circle, `dir:open` + `data-focus="to"`). `--nav-h` = the space it
  takes from the bottom (`--bottom-inset` + 56). Hidden while a sheet text field has focus on touch screens and under
  Settings / Lines by Time.
- **Sheet** (`css/sheet.css`, `js/ui/sheet.js`): bottom at the screen's bottom, `--v-max` tall; collapsed visible
  height `--v-peek-vis` (card + 8 + the bottom row; the peek probe measures it), expanded `--v-full`. `.sheet-bg`
  holds `.sheet-glass` (the card's plate, header height, inset 12) and `.sheet-solid` (the opaque sheet); while
  dragging, `paintP()` writes opacity / transform on `.sheet-solid`, `#content` and `#mapctl` from the progress p
  (opaque by p .35, the group gone by p .30); at rest css drives them from `data-detent`. `--card-k` (card width /
  sheet width) on `#app`. The sheet element takes no taps while collapsed except its header and `#mapctl`.
- **Lower-right group** `#mapctl` (inside `#sheet`, `bottom: calc(100% + 8px)`): `#timeBtn` over `#locateBtn`; rides
  with the sheet's transform, hidden when expanded. The map's bottom inset adds its height while collapsed
  (`MapApi.setBottomInset(px, controls)`), the credit does not.
- **Directions**: the Start / Destination card is the first child of the view, sticky; `#dirbar`, the search bar morph
  and `barRects` / `useBar` are gone.
- **Settings / Lines by Time** (`ui/settings-overlay.js`): a sheet of its own (top = safe + 10, bottom 0), zooming out
  of its opener (`zoomOrigin`), swipe down on the header closes (`SWIPE_CLOSE_PX`), Done = checkmark named "Done",
  Cancel = cross named "Cancel"; it no longer moves the app's sheet; the app behind is inert.
- **Confirm dialogs** grow out of their button (`ui/confirm.js zoomFrom`). Buttons and segmented controls are capsules.
- **Compact status banner** (owner 2026-11-04: "Reduce the size of the reconnecting notification."; `ui/pill.js`,
  `css/base.css`): one 44 pt line in the footnote role, a CSS grid of [action slot 84 x 44] [icon] [`.pillmore`]. The
  slot keeps the owner's Retry rule (leading, fixed, 2.5 s hold). `pillState().short` is the line ("Live data lost. Times
  may be off.", "No live data. Don't rely on times.", "Last update 1:23 PM. Times approximate."; it always says the times
  can't be relied on), `msg` the full sentence in `#pillText` (always in the live region for screen readers, visually
  hidden until open). `.pillmore` (name "Details", `aria-expanded`, `aria-controls="pillText"`) opens the sentence and
  `.pillcall` "Call 773.702.8181" (`tel:`) under the line; the line never moves, the banner only grows downward (Row B
  follows `--pill-h`), so fast taps on it never land on the trip chip. Open stays open across state changes; a banner
  that comes back starts closed. The demo chip has no Details.
- **Feedback circle** `#feedbackBtn` inside `#topbar` under Settings (see "Beta feedback" above).
- **Trip chip at the full detent** (owner 2026-11-04: "When the menu is expanded, the current trip showing at the top of
  the screen should still show (same way as the settings button)"): `#ctxbar` no longer hides when expanded; beside
  Settings it needs no room; in Row C (with the simulated-buses chip) `--v-full` shrinks by 36 + 8 so the expanded
  sheet starts 8 below it (sheet.css). Peek never moves for it.
- **Current trip with no trip** (owner 2026-11-04: "if a current trip is not selected, don't display nearby routes, rather,
  just show that no current trip is selected. Keep the favorites and search station bar. Also keep the alerts."; spec 18
  D6): `views/nearby.js` renders the alert row, `noTripHTML()` ("No current trip selected", `NO_TRIP_HINT`, a
  Search for a destination button = `dir:open`), the station search with its links, and the favorites; `nextHTML`,
  `locHTML` and the Arriving soon / Also nearby lists run only during a trip (or for a typed place, the search's own
  result); `metaNearby` / `metaNearbyHTML` are empty and the collapsed subtitle is `NO_TRIP_TITLE`. Tests run the nearby
  list with a trip (`views-fixtures.js onTrip`).
- **Basemap roads** (owner 2026-11-04: "Do not make the main streets yellow. The highways being yellow is ok."): only
  motorways (and motorway bridges) are yellow-orange; main streets white / gray (`map/style.js PALETTE`); a test checks
  no other road layer has a yellow or orange hue.
Deviations from the glass spec: `docs/redesign/NOTES-glass-web.md`; screens: `docs/redesign/glass/web/`. sw `sb-v2-93`.

## Glass interface on the live site (2026-11-05, owner: "Transfer the interface of the experimental build to the current main build of straight bussing. Check for bugs and data collcetion for logins that may be messed up during the change.")
The website's interface came over from the experimental repository (github.com/blobberus/straight-bussing-experimental,
main at 682facd; fetched by URL, copied by path, never merged and nothing pushed there). The two sections above
("Redesign: layout and shell contracts", "Glass redesign: shell contracts") are its contracts; docs/DESIGN-SPEC.md,
docs/DESIGN-SPEC-GLASS.md, docs/APPLE-MAPS-STUDY.md, docs/REDESIGN-AUDIT.md and docs/redesign/NOTES-*.md came with it
(screenshots stay in the experimental repository). sw `sb-v2-98` (one above both repos: live sb-v2-89, experimental
sb-v2-97).
- **Came over:** every file in `web/` except the ones below: css, index.html, js (main.js, ui/, map/, `core/esc.js`
  `contrast()`, the new `ui/icons.js`), sw.js, tests. Files with Windows line endings on the experimental side (main.js,
  sw.js, usage.js) were stored with Unix ones.
- **Kept from live:** `web/icons/*` and `tools/make_icons.py` (the experimental icons have a yellow ring that marks the
  test site), `web/data/**` (the daily GTFS refresh), the workflows, README and project notes. `core/` and `data/` were
  already the same in both repos (the experimental build had ported every live change of 2026-11-02 to 11-05: feedback
  button, popup removal, Retry first, off-route buses, route search and active-first ranking, heading cone on the first
  tap, trip chip when expanded, faded buses, trip-only lines, no outlines).
- **Differences decided:** line widths = experimental (thinner at every zoom; live had thinned only zoomed out);
  Retry = experimental's 2.5 s banner hold instead of live's 1 s context-bar guard (the same rule, stronger); Current
  trip with no trip = experimental's "No current trip selected" without nearby buses (the owner's choice there, spec 18
  D6; a departure from ship checklist item 3, to confirm for the live site); the context bar's marquee is gone (the trip
  chip truncates its label, spec 10.5).
- **Usage statistics** (data/usage.js): unchanged rows. The experimental site's path guard came along: it only stops
  counting on /straight-bussing-experimental/ (so a future copy there never mixes test visits into the owner's Sheet);
  /straight-bussing/ counts exactly as before. A test seam `_configureUsage({loc, nav})` stands in for location and
  navigator. Checked: tests/usage-core.js (the live path counts; the experimental path, http and automated browsers
  never; the exact row fields the receiver accepts; home screen vs browser; the version), tests/usage-app.js (the real
  glass app sends nothing in the test suite; Settings > Usage statistics with both labeled 44 px switches that save the
  choice), and a real run of the live path in headless Edge with the receiver stubbed (start, reload, two-minute rule,
  home screen, length off, nearest stop, demo, automated browser, experimental path): every row the same as before the
  transfer, field by field.
- **iPhone app:** keeps its interface; only the two owner changes of 2026-11-05 (yellow favorite stars; route search
  results right under the field) were made there too.

## Schedule by hour on the route page (2026-11-09, owner: "Clicking on a particular line and going to the bottom should display it's schedule by hour (i.e.: Every 30 minutes between x times). This time specification should have a disclaimer that the bus schedules don't often follow this schedule. This schedule should be listed for the line below the bus count for each hour as text showing how often a bus will show.")

- **Data.** `tools/build_gtfs.py` `ref_stops` picks each route's reference stop (the stop most of its trips leave from;
  a trip's last stop never counts, ties to the earliest stop in route order) and `trip_departures` / `dep_list` add the
  departures there to every service.json day entry and calendar change as `dep` (delta-coded service-day minutes: after
  midnight + 24 h, frequency trips expanded, times between timepoints interpolated, duplicates dropped); the route entry
  gets `at`. Calendar changes now also carry `buses`. service.json 11 KB to 21 KB (1.1 KB gzipped); the daily refresh
  (pages.yml) is unchanged. data/static.js keeps `at`. Test: tools/test_truth.py
  `build_gtfs_lists_departures_at_each_routes_reference_stop`.
- **Rule** (`core/schedule.js hourlyHeadways`, Kit `Schedule.hourlyHeadways`, the same golden file): a gap of 90 min or
  more ends a stretch of service ("No service, 9:54 AM to 3:41 PM" between two stretches of one day). In a stretch,
  runs of 3 or more gaps within a minute of each other are steady: "Every N min" from the first to the last of those
  buses (neighbouring steady runs one minute apart join: timetable rounding). Other gaps are uneven: "About every N min",
  the average gap (to the minute, to 5 min from 17.5 up), hour by hour (a one-gap hour joins its neighbour). A lone gap
  between two steady runs is the hand-over (no line; the next line starts at its bus) unless it is within a minute of a
  neighbour's pace; a lone first or last bus reads "1 trip, 7:00 PM"; a stretch of two buses "2 trips, 11:00 and 11:40
  PM". Then each stretch is tidied (`tidy`; the experimental repo's CTA timetables need it, the shuttles barely do):
  neighbours of the same pace merge (a minute apart, two when either is "About": "About every 10" next to "Every 10";
  two steady runs of one pace across an odd gap under twice the pace stay "Every N"), a range under 30 min joins its
  neighbour of closer pace (a burst of extra buses), and while a stretch has more than 6 lines the two of closest pace
  merge; a merged line reads its own average ("About every"). Integer arithmetic only, so web and Swift agree to the
  minute.
- **Day** (`scheduleDay`, Kit `Schedule.scheduleDay`): the current service day (after midnight a night route is still on
  yesterday's: "Wednesday"), calendar changes applied (an extra day shows its own timetable as "today"; a cancelled day
  that weekday's regular one: "Thursdays"), else the first weekday with service ("Mondays"). The "Scheduled buses by
  hour" bars use the same day now; before, a holiday showed the regular weekday's bars as "today".
- **Superseded 2026-12-08** (owner: "laid out in a confusing way"): the view below became the Schedule card (week, "How
  often" with the time range first, the last bus, all times, then the bars on the same day), see "The posted schedule"
  at the end of this file. The rule (hourlyHeadways) is unchanged and still words windows the page posts no pace for.
- **View** (`ui/views/route.js renderHeadways`, css/route.css `.r-freq`): inside Hours & service, right after the bars
  (shown even when the bars are not: one bus all day), so a closed route shows it first too: "Schedule by hour, today",
  a card with one row per range (how often semibold on the left, the times right-aligned in tabular numbers, wrapping
  under at large text; "No service" in regular weight), times in the device's 12 / 24 hour style (`core/time.js
  clockOfDay`). Screen readers hear one sentence per row (`.v-sr` "Every 30 minutes, 7:00 to 10:00 AM", the visible
  halves aria-hidden). The card's last row is the disclaimer (info glyph, footnote, label 2): `headwayNote` "Timetable
  only, times at <reference stop>. Buses often don't keep to this schedule, so go by the live times when buses are
  running." No departures known (an older cached service.json): no card. sw `sb-v2-145`.
- **Real examples** (timetable of 2026-11-08): Red Line/Arts Block weekdays "About every 10 min, 6:30 to 11:28 AM",
  "Every 20 min, 11:28 AM to 3:48 PM", "About every 10 min, 3:48 to 9:08 PM" (at Garfield Red Line Station (WB)); 53rd
  Street Express "Every 30 min, 7:00 to 8:00 AM", "Every 15 min, 8:00 to 10:30 AM", "Every 30 min, 10:30 AM to 6:00 PM",
  "1 trip, 7:00 PM"; Downtown Campus Connector "Every 25 min, 6:30 AM to 9:55 PM"; North "Every 15 min, 4:00 to 11:00
  PM", "Every 30 min, 11:00 PM to 4:00 AM"; Midway Metra "About every 11 min, 5:41 to 9:54 AM", "No service, 9:54 AM to
  3:41 PM", "Every 10 min, 3:41 to 6:51 PM". CTA 47 weekdays (experimental): "About every 20 min, 4:03 to 5:05 AM",
  "About every 9 min, 5:05 AM to 10:08 PM", "About every 20 min, 10:08 to 11:11 PM", "About every 25 min, 11:11 PM to
  12:21 AM", "Every 22 min, 12:21 to 1:28 AM".
- **Tests:** web/tests/route-schedule.js (rule, words, clock, scheduleDay, real data, the golden file),
  web/tests/route-hourly.js (the section: order, closed route, spoken rows, disclaimer, calendar changes, escaping,
  320 px at 200% text), web/tests/data-static.js (`at` kept); golden web/tests/fixtures/headways_golden.json (made by
  web/tests/headways-golden.html; an identical copy in the Kit's test Fixtures); Kit HeadwayTests.
- **iPhone:** RouteDetailView `RouteScheduleView.headways` + `HeadwayRow` (times under the words at accessibility sizes,
  one VoiceOver element per row), Kit `RouteText.headways` / `headwayNote` / `scheduleWhen`, `TimeFmt.clockOfDay`
  (`RouteText.headways` became `headwayCard` with the follow-up below).
- **All times, day tabs, Now / Next** (follow-up 2026-11-09, owner: "The schedule by hour should be expandable to show
  exactly what time of day the bus can be expected. The table should highlight the current time. It can break it down
  between the weekday and weekend."):
  - *Tabs* (`scheduleTabs`, Kit `Schedule.scheduleTabs`): consecutive days with the same timetable (the same departures,
    else the same hours) grouped in week order and named by the data: "Every day" (no control shown), "Weekday" /
    "Weekend", "Weekday" / "Saturday" / "Sunday", past three tabs short names ("Mon-Thu", "Fri", "Sat", "Sun"). Today's
    tab (the service day: after midnight a night route's evening) is selected by default and carries today's real
    timetable, with "Holiday schedule today", "Holiday schedule today: no service" or "Extra service today" when a
    calendar change applies (the bars keep the weekday's regular one, as before). A tab with no service reads "No
    service" + "Next service Monday" (today's: the next date with service, calendar changes applied; others: the
    regular week). The section title follows the tab: "today", "Wednesday" (after midnight), "weekends", "Saturdays".
  - *Disclosure:* "Show all times" / "Hide times", a 44 px text button with `aria-expanded` (and `aria-controls` while
    open; iPhone: a DisclosureGroup), collapsed on every visit: store.freq `{rid, open, tab}` is never saved and main.js
    clears it off the route page (iPhone: @State in `HeadwaySection`, `.id(rid)`).
  - *Table* (`hourRows`, route.js `timesTable`, Kit `RouteText.timesTable`): one row per hour of the service day with a
    departure, the hour on the left ("7 AM", "07" on a 24 hour clock: core/time.js clock24 / Kit TimeFmt.uses24Hour),
    its departures as minutes on the right (":00 :15 :30 :45"): the printed-timetable layout, the shortest that still
    gives every exact time, and it scans down the minutes; a night route's 12 AM to 4 AM rows come after its evening.
    The caption names the reference stop; the disclaimer stays under the table.
  - *Now / Next, today's tab only* (`nowMinute`, `nextDeparture`): "now" on the service day's clock (+ 24 h in
    yesterday's tail; a 24 hour route's cycle wraps, `allDay`); the current hour's row on the tint background with "Now"
    under the hour, the next bus outlined in the tint with "Next" (words and a shape, never color alone), and "Next
    scheduled bus 6:30 PM" / "No more scheduled buses today." above the table. The 15 s render tick keeps them current
    (iPhone: TimelineView every minute). Screen readers: "10 AM, now" and "10:00 AM, 10:15 AM, next, 10:30 AM". Opening
    scrolls the current hour (else the next bus) into view with `scrollIntoView({block: "nearest"})`, so the sheet moves
    as little as possible and the page never does. Other tabs show the plain table.
  - *Data:* service.json already had `dep` for every weekday and calendar change; nothing new to build.
  - *Tests:* route-schedule.js (tabs, calendar changes, rows, now / next across midnight and on a 24 hour cycle, golden
    rows + probes), route-hourly.js (collapsed by default, aria, Now / Next on today only, after midnight, no-service tab,
    holiday and extra-service notes, 320 px at 200%), e2e-hourly.js (the real app: open, Weekend, Back, collapsed
    again), data-state.js (store.freq), Kit HeadwayTests (the same cases, golden rows + probes). sw `sb-v2-149`.
- *Scheduled buses by hour* (the bars above it; owner 2026-11-30: "Bus scheudle over day each day in the histogram
  breakdown should show the amount (integer) above each bar"): every bar has its count above it, on days of more than 14
  hours too (route.css `.r-bars.is-dense .r-barn`: the tab size, at most 11 px) and 0 for an empty hour (`.is-zero`,
  muted); the numbers stop growing at 16 px (11 px dense) so they fit a bar at 393 px and 200% text, since the bars are
  decorative and the list under them says the same for screen readers (tests/route-hourly.js measures the overlap).

## Station times (2026-11-20, owner: "The upcoming arrivals seem to be broken when looking at individual routes. Additionally, how does the bus schedule work? Shouldn't each statement [station] have a predicted arrival time when viewing it?")
- *What was broken:* Passio's tripUpdates give most stops a filler time, the previous listed stop's time + 2 s (sometimes
  3): about 55% of the rows since Oct 28 (8 to 11% before; docs/DATA-COLLECTION-LOG.md DC-031, docs/PASSIO-FEED-ISSUES.md
  section 2). A route page showed the same "10 min" at 14 stops in a row; a line with no trip update (Red Line/Arts
  Block that day) showed nothing at all.
- *Filler rule* (core/eta.js `markFiller`, FILLER_S = 3): in one trip update, in listed order, an entry 0 to 3 s after the
  previous listed entry's time is filler; the head of a run stays live. data/live.js parseTrips marks it (`u.filler`).
  Everything that SHOWS a time skips it (core/arrivals.js arrivalsFor, notify.js, planner.js, tripprogress.js, eta.js);
  operating.js and idle.js ("does the trip go on") keep counting it.
- *Lead decision (2026-11-30):* planner.js and notify.js keep Passio's non-filler times as they are, including a trip's
  time at a stop the bus already passed (stop_sequence below the bus's current_stop_sequence). They err early there,
  the safe side for a rider. The behind-the-bus rule ("never an anchor, its arrival row dropped") applies only in
  core/eta.js busTimes / stationTimes, i.e. the station lists below.
- *Three kinds, one set of words* (core/eta.js `timeWords`, `ETA_WORDS`; iOS Kit StationTimes the same strings):
  - live: a real Passio time: "3 min", "Now" under a minute, "~3 min" while the feed is stale; said "in 3 min".
  - est: from where a bus of the route is and the timetable's ride times between stops (data/segments.json through
    core/predict.js, `defaultRide`), scaled to that bus's own live times where it has them (busTimes on
    core/tripprogress.js stopTimes + matchTimes), one lap ahead at most: "~5 min" with "est." (never "Now"); said "in
    about 5 min, estimated". More than EST_MAX_MIN (10) minutes ahead no minutes: "3 stops away" / "1 stop away" /
    "Heading here" (`awayWords`) with "Not live"; said "next bus is 3 stops away, not live" (RouteKnower E33 / E34: the
    estimate beats the filler at 1 to 10 min ahead, not further).
  - sched: no bus of the route can give a time there and the route is scheduled now (core/schedule.js isScheduledNow):
    the timetable's next time at the stop (`scheduledAt` on data/timetable.json): "6:01 PM" with "Scheduled"; said
    "scheduled 6:01 PM, not live". A closed route keeps no times.
  An estimate is always labeled in words (ship checklist 2); est., Not live and Scheduled times use the secondary label
  color, the words carry the kind (never color alone).
- *Per-line rule* (2026-11-30, lead decision, rider safety first; RouteKnower E34b,
  experiments/routeknower/E34-scripts/per_line_rule.py: fit Oct 28 to Nov 15, held on the test days Nov 16 to 29):
  core/eta.js `EST_LINE_SCALE` is the one table: only 53rd Street Express (4346), Central (1078) and Midway Metra (5703)
  at ride scale 1 and the Downtown Campus Connector (5704) at 0.7 show estimates in minutes (still capped at
  EST_MAX_MIN); every other line, and any line not in the table, shows its estimates as the stops-away words with "Not
  live" at every lead (`estMinutes`, `estFar`, used by timeWords and stationList; rows carry `rid`: the route page adds
  it to a picked bus's busTimes rows, the bus menu to its rows). Passio's real (non-filler) times are unchanged. Test
  days at 5 min, every row as the app shows it: a late time 20% (more than 2 min late 6%) against 32% (12%) for the
  shipped estimate and 36% (22%) for Passio as sent; minutes on 63% of rows (shipped 91%); band B 26% (20%, 16%). Refit
  (per_line_rule.py) when the timetable or Passio's feed changes.
- *Route page* (ui/views/route.js `stationTime`, `stationSay`, `stationFoot`): each station one time: the route's next
  (stationTimes: live, else the est. of a bus of the route), else Scheduled; under the time "est. · Bus 2" on a line
  with several buses (one middle dot at most). A picked bus (store.busId) shows its own times for one lap (busTimes)
  and its own later live times past that lap (its next trip), never another bus's or the timetable's ("no prediction
  for Bus 2"). The footer explains each mark shown: only live "Times are live predictions. Bus positions are
  approximate."; otherwise ETA_NOTES.live ("Unmarked times are live predictions. ...") + ETA_NOTES.est / .sched; a
  stale feed's note replaces the first sentence. css: views.css `.v-tleta.is-far` (words at the row detail size).
- *Stop page* (ui/views/stop.js `stopRows`; owner 2026-11-30: "Stations and clicking on them should show the next
  arrival time and which bus on the line"): every visible line serving the stop that runs or is scheduled now always
  gets a row with its next time and its bus ("Live · Bus 2", "est. · Bus 2", "Not live · Bus 2"; one bus on the line:
  its fleet label "Bus 1651"): its first stationTimes row, else a Scheduled row while it is scheduled now; later buses
  fill the list by time up to MAX_ARRIVALS (10; every line's first row stays past it); `core/eta.js stationList`: an
  estimate without minutes only for a line with no sooner time (a line with four buses shows one "stops away" row,
  not four). A line that runs or is scheduled now with no time here gets a row that says why (`STOP_NO_TIME`:
  "Running, no time here yet", "Scheduled now, no live location"; `noTimeRow`, opens the line), after the timed rows;
  when no bus reports at all the silent-service message stays instead. A closed line is not listed. stationTimes
  merges a bus's own live time up to `SAME_VISIT_S` (180 s) after its estimate into one row (Passio files a bus's next
  stop under its next trip; the stop listed the bus twice). The row says
  its kind in the Live label's place ("est. · Bus 2", "Not live", "Scheduled"); a line under the list explains the
  marks (`.v-etanote`); only Scheduled times: `SCHED_ONLY_NOTE` ("No bus is sending a live time here, so we can't
  confirm the scheduled times. Call 773.702.8181 before you rely on them.") and the no-bus help when nothing reports;
  a feed outage keeps "Live times unavailable" first. The collapsed header shows the next live or est. time (est.
  gets "est.", never the live dot; a Scheduled or far time: none).
- *Current trip* (ui/views/nearby-cards.js `nearbyRows`, `subText`, `whenSay`): stop cards, Favorites, Arriving soon: live
  and est. rows (stationTimes + stationList), "est. · Midway Metra, Bus 2"; an estimate past 10 min gets no leave time
  (guidedRow). No Scheduled times on this tab: the timetable never loads for it, so first paint never waits on it.
- *My Routes:* the favorite rows the same as Current trip; a saved route's "next at your nearest stop" says "~5 min
  est." for an estimate and nothing past 10 min.
- *Bus menu:* its own busTimes, see "Bus menu (2026-11-20)".
- *Shared row parts* (ui/components.js): `stationEta` (the time slot: etaBlock for live, `.eta.est` / `.eta.far` /
  `.eta.clock.sched`), `kindTag` (the words), `stationWhen` (screen readers); `arrivalRow` takes rows with `kind`.
  css: components.css `.eta.est`, `.eta.sched`, `.eta.far`; views.css `.v-schednote`.
- *The timetable:* `store.timetable` (data/timetable.js `watchTimetable`, main.js): loaded the first time a route or stop
  page opens (TIMETABLE_VIEWS), never at boot; a failed load is tried again on the next such page; the page fills in
  its Scheduled times when it arrives.
- Tests: core.test.html (core-eta.js: filler, busTimes, stationTimes, scheduledAt, words, stationList), route.test.html
  (route-eta.js: filler never live, est., far words, Scheduled only while scheduled now, picked bus, stale, footer,
  words), views.test.html (views-eta.js: stop rows, Scheduled, the only-Scheduled note, row parts, Current trip rows,
  My Routes favorites), data.test.html (data-timetable.js watchTimetable, data-state.js store.timetable), e2e.js (no
  timetable at boot; a stop page loads it). iOS: Kit StationTimes (24086ee9) and the views (ios-eta2, ios/README.md).

## Bus menu (2026-11-20, owner: "There should be an ability for the user to click a particular bus on the map which will show its next stop, line, and schedule. In this menu, at the bottom should be report and feedback: this button should eventually link to a google form where I can collect feedback data but for now gray this button out and keep the feature functionality and how it should work within the github info.")
- *Open:* a tap on a bus badge (main.js `onBusTap` > `openBus`) opens the bus menu, view `bus` (ui/views/bus.js, registered
  with `detent: "half"` = the sheet keeps its state, and `replaceSelf`); before it opened the route page with that bus
  picked, which is now the menu's "See the whole route". The map keeps its view (no camera move, owner 2026-10-09),
  focuses the bus's line (core/visibility.js `mapFocus` for the `bus` view, like a route page) and rings the bus
  (drawBuses `selected` = `core/busmenu.js menuBusKey`, else the route page's pick). A tap that names no vehicle id
  still opens its route. "Where the buses are" on a route page keeps its own pick (unchanged).
- *Which bus:* `navigate("bus", {routeId, bus})` (the router's params keep the bus key, so Back to a bus menu brings it
  back) + `store.busMenu` (the key, core/busnum.js busKey; nav, not persisted). A main.js subscription runs
  `menuSync(state, currentParams().bus)`: busMenu follows the params, is null off the menu, and a bus Passio moved to
  another line re-navigates the menu to its new routeId (replaceSelf: Back unchanged; the map's focus follows).
  Back: a bus menu opened from a bus menu takes its place, so Back returns where the rider was; a route page or a stop
  opened from the menu stacks on it (Back = the same bus's menu); a bus menu opened from a route page stacks on it.
- *Content, in order* (core/busmenu.js `busMenuModel` + `BUS_MENU` words, the iPhone app's BusDetailView ports both):
  - Sheet header: the line's name (title), its badge + "Bus 2" (core/busnum.js busName: the map badge's number, one bus
    on the line "Bus <fleet label>") on the right; collapsed, also "Heading to <stop>" under the title and the next
    stop's time beside the bus, so a tap on a collapsed sheet answers at once.
  - Status card: "Heading to" + the next stop (the vehicle's stop_id) + its time and kind: live "4 min" ("Now" under a
    minute, "~" while the feed is late or failing) with the Live label (dot + words), or est. "~5 min" + "est." (never
    "Now"); ", location from 2 min ago" when the report is older than 60 s (STALE_BUS_S, the route page's). A
    transitioning bus (core/seen.js): TRANSITION_TEXT and no times. One aria-label sentence ("Bus 2, heading to Levi
    Hall, in 4 minutes, live").
  - "Next stops": core/eta.js `busTimes(state, bus, now)` for one lap from the next stop (loops wrap; Passio filler never
    a live time; estimates from core/eta.js defaultRide on data/segments.json), on the route's rail (.v-tl); each row
    is a 44 px stop button (`stop:open`) with its time in the station times' words (core/eta.js `timeWords`: "4 min",
    "~5 min" + "est." under it, past EST_MAX_MIN "3 stops away" + "Not live"), the first marked "Next" with the filled
    dot; a loop adds "Loop: continues to <first stop>". A next stop estimated past EST_MAX_MIN gives the status card no
    minutes. Footer: "Times are live predictions. Bus positions are approximate.", or with an estimate on screen
    ETA_NOTES.live + ETA_NOTES.est ("Unmarked times are live predictions. ..." / "est. = estimated from where the bus
    is and the timetable's travel times."), or the stale note.
  - "Line schedule": `lineHours` = today's hours in the route page's words ("Today 4:00 PM to 4:29 AM", "Friday service"
    after midnight, "(reduced schedule)" / "(schedule change)" / "(extra service)") + "Scheduled now" / "Not scheduled
    now" (words in label colors, never the live green); "No published schedule for this line." without data.
  - "See the whole route" (`bus:route`): the route page with this bus picked (store.busId: its own time at each station,
    main.js pickCheck as before) and the map framed on the line.
  - At the very bottom "Report and feedback": grayed out until `BUS_REPORT_URL` (ui/feedback.js, next to FEEDBACK_URL)
    is set: a real `<button aria-disabled="true">` (focusable and read: "Report and feedback, not available yet", no
    action), gray words on the plain fill (css/bus.css; >= 4.5:1 in light and dark, no press effect), 44 px, with
    "Coming soon: report a problem with this bus or send feedback." under it (aria-describedby). Once set: a link to the
    Google Form in a new tab with ONLY the line name, bus number shown, next stop, Chicago time to the minute and app
    version prefilled (`core/busmenu.js reportInfo` > `busReportLink`, `BUS_REPORT_ENTRIES` entry ids); never a
    location, identity or device id. What it does now, how it should work and the owner's steps: docs/BUS-REPORT.md.
- *A bus that goes:* missing from the feed, the menu keeps its last copy `PICK_HOLD_S` (45 s, the map badge's
  MISSING_S; `heldBus`), then "This bus is no longer reporting" (empty state) with See the whole route (no pick), the
  Line schedule and Report and feedback; more than a block off its route (store.away): "This bus is away from its
  route" at once, as its badge goes at once.
- Tests: bus.test.html (core-busmenu.js: model, hold, menuSync, hours, times, report details, words; bus-report.js:
  the link builder; bus-view.js: the render, 44 px, the grayed button, the link with a form set, gone / away /
  transitioning / stale, escaping, contrast light + dark), ui-shell-router.js (bus menu replaces bus menu; route page
  and stop under a bus menu), e2e-busmenu.js in e2e.test.html (the real app: tap a bus > its menu > See the whole route
  > Back = the same bus's menu > Back = the Routes list), e2e.js (a bus tap keeps the camera and the sheet collapsed),
  data-state.js (store.busMenu). css/bus.css; sw see web/sw.js.

## The posted schedule (2026-12-08, owner: "the bus schedules especially 53st are laid out in a confusing way. They are also not following the posted proper schedule on the UCHIcago bus schedule. Fix this.")

- **What was wrong.** Passio's timetable differs from the schedule the University posts
  (https://safety-security.uchicago.edu/en/transportation/shuttle-services), and the logged arrivals side with the
  posted one. The 53rd Street Express has a 7:00 PM trip that never ran on 43 weekdays, so the page said "Scheduled
  until 7:25 PM", "1 trip 7:00 PM" and "11 AM to 8 PM: 1 bus". North, South and East had trips from midnight to
  4:30 AM, against a posted 4 PM to 12 AM. The night routes ran every 15 min after 9 PM, against a posted every 30 on
  the hour and half-past. South ran every 15, against a posted 30. Friend Center/Metra ran on weekends; it is posted
  Mon-Fri. Drexel and Apostolic had 10:00 AM departures; their posted final departure is 9:50. Central ended at
  11:14 PM; it is posted until 12. Evidence and open questions: docs/POSTED-SCHEDULE.md, DC-034.
- **Data.** `data/posted_schedule.json` holds the page's schedule per route (its `_about` explains the fields).
  `tools/posted_schedule.py apply()` rewrites Passio's GTFS tables in memory (module docstring):
  - the posted days (a calendar copied per route);
  - academic breaks for the South Loop Shuttle;
  - trips inside the posted windows and no later than the final departure;
  - in a window with set times, only trips on the grid, and a missing set time is filled from Passio's own nearest
    trip when Passio has at least half of that window's times;
  - frequency trips written out one per start;
  - stops past the posted end + 15 min (South Loop 30) cut.

  `build_gtfs.py --posted` builds only service.json and timetable.json from it, with `posted_service`: posted hours as
  first / last / spans, bus counts inside them, and the `posted` blocks. pages.yml deploys with `--posted`. The
  collector (collect.yml, service_gate), the archive, replays and the research builds call build_gtfs without it and
  keep Passio's raw timetable, so collection windows and model baselines did not move. Routes, stops, shapes, segments
  and data/route_patterns.json are byte-identical either way. Tests: tools/test_posted.py (collector-tests.yml);
  tools/test_timetable.py reads the committed 53rd at 7:00 AM to 6:00 PM.
- **Route page** (web/js/ui/views/route.js `renderService`; core/schedule.js `postedOf`, `scheduleRows`,
  `untimedWindows`, `timesRows`, `untimedText`; Kit `Schedule` the same). One section, "Schedule", read like the
  posted page:
  1. Calendar changes and route alerts first.
  2. Then one card:
     - the week's hours ("Mon-Fri 7:00 AM to 6:00 PM", "Sat-Sun No service");
     - day tabs only for days with service (a weekday route on a weekend shows its weekday schedule under "No
       service today. Next service Monday.");
     - "How often, today", one row per posted window with the time range first ("7:00 to 8:00 AM" "Every 30 min";
       a posted range "Every 15 to 30 min"; "approximately every 25" "About every 25 min"; no posted pace: the
       timetable's, hourlyHeadways);
     - "Last bus 6:00 PM from Harper Court (NE Corner)";
     - Show all times, where a window with a posted pace but no set times is one row ("Every 15 to 30 min, no set
       times"), never Passio's minutes, and the button is hidden when nothing has set times (Red Line, Downtown
       Campus Connector). A departure at a window's end belongs to the window after it; one before the first window
       or after the last belongs to that window (the Red Line's 9:08 PM at its reference stop is the tail of its
       posted 6:30 AM to 9:00 PM, 7e2c8b1c). The line above the table: "Now: Every 15 to 30 min, no set times"
       inside such a window, "Buses from 4:00 PM, every 15 to 30 min, no set times" before one (and the set time
       after it is not marked Next; North at 2 PM said "Next scheduled bus 9:00 PM", 1ebb2781), else "Next
       scheduled bus ..." or "No more scheduled buses today.";
     - the disclaimer ("Posted schedule, times at ...").
  3. The bars for the same day.
  4. "No schedule changes in the next 30 days.", only with no calendar change and no listed alert (next to a detour
     alert it read as all clear, 59c13e84).
  5. The source line, with a link only to the University's page and its checked date (none when the date is not a
     real one, 506f95a5).

  sw `sb-v2-163`. iOS: `RouteText.scheduleCard` / `timesTable` / `sourceFoot`, RouteDetailView (af55bce0 to
  cc67c46a; the four follow-ups on branch ios-fix until ios.yml is green). About's "How times work" says where the
  hours come from (b6551cc9, sw `sb-v2-164`).
- **Stop list.** With no live bus, the stations' Scheduled times jump back where the timetable has a bus out (the
  stations behind it wait for the next trip). `schedGhosts` finds those places: a Scheduled time later than the next
  station's. The page lists "Scheduled bus between X and Y, not live" above the stops and draws a dashed marker with a
  clock on the rail, never a filled bus. sw `sb-v2-159`, `sb-v2-160`.
- **Posted hours for riders, Passio's listed hours for the display rules.** Where the posted hours differ, a service.json
  day keeps Passio's spans as `listed` (`posted_service(..., raw)`). Riders read the posted ones: hours, Scheduled
  now / until, no-live-location texts, Lines by Time, the bus menu, the demo. `core/schedule.js isListedNow` (Kit the
  same) is what the rules tuned and replayed on Passio's hours keep reading:
  - which buses are in service (core/operating.js rule 3: a 53rd bus finishing its 6:00 PM trip at 6:05 PM stays on
    the map without a Passio prediction; DC-034 watch);
  - operator detour alerts (core/offroute.js inListedHours, also used by core/idle.js);
  - the est. chain (core/eta.js);
  - planner headways.

  `hoursKey` reads `listed` too, so idle.json and service_seen.json, keyed by Passio's hours, keep applying.
  sw `sb-v2-161`. A day only the posted schedule removes (the South Loop Shuttle's academic breaks) carries Passio's
  hours that date as the exception's `listed` (build_gtfs `posted_service`), and both read it, so on a break night
  riders see no service while a reporting bus is treated as before (sw `sb-v2-165`).
- **Keeping it right.** `.github/workflows/posted-check.yml` runs `tools/check_posted.py` every Monday: each route's
  listing and final-departure sentence must still be on the page word for word, and the page must still list 15 UGo
  shuttles. A failed run means the page changed; `python tools/monitor.py status` prints the last result (line
  `posted`). Also re-check after Passio changes its timetable. Edit data/posted_schedule.json (its `checked` date too),
  run `python tools/test_posted.py`, rebuild with `python tools/build_gtfs.py --posted` and commit web/data too:
  test_posted fails when the committed service.json does not carry the file's blocks (the iPhone app bundles it and
  pages.yml falls back to it).
