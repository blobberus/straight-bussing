import Foundation
import MapKit
import Observation
import SwiftUI
import UIKit
import StraightBussingKit

enum Tab: String, CaseIterable, Identifiable {
    case current, routes, myroutes
    var id: String { rawValue }
    var title: String {
        switch self {
        case .current: return "Current trip"
        case .routes: return "Routes"
        case .myroutes: return "My Routes"
        }
    }
    var icon: String {
        switch self {
        case .current: return "location.north.line.fill"
        case .routes: return "point.topleft.down.to.point.bottomright.curvepath"
        case .myroutes: return "bookmark.fill"
        }
    }
}

/// Pages pushed on a tab inside the bottom sheet (the web's router views). `bus(rid, key)`: the bus menu of the bus with
/// that key (`BusNumbers.key`) on that line (owner 2026-11-20, web ui/views/bus.js).
enum SheetPage: Hashable {
    case route(String), stop(String), customRoute(String), editCustom(String?), about, directions, alerts, pick
    case bus(String, String)
}

/// The sheet's two resting states (owner spec 2026-10-12: no midway stop): collapsed (grab bar + title line with its
/// one-line summary) and expanded.
enum Detent: Int, CaseIterable { case peek, full }

/// How Routes to station finds the station (web pick.js modes): current location, by name, near a place.
enum PickMode: String { case loc, sel, addr }

/// A directions endpoint (the web's {lat, lon, label, stop?, me?}).
struct Endpoint: Hashable, Sendable {
    var label: String
    var coord: LatLon
    var stopId: String? = nil
    var isMe = false
    /// Subtitle shown in suggestions (place kind · address · walk to the nearest stop).
    var sub: String? = nil
}

/// Directions endpoints and the plan. The typed field text lives in DirectionsView (@State), so keystrokes
/// never redraw views that read `dir` (the map draws the selected option).
struct DirectionsState {
    var from: Endpoint?
    var to: Endpoint?
    var result: PlanResult?
    var selected = 0
    /// Sidewalk routes are being fetched for `result` ("Checking sidewalk routes…").
    var refining = false
    /// The chosen trip start (owner 2026-11-09; nil = Leave now). Never stored: this launch only; a time that has passed
    /// goes back to Leave now (`AppModel.planStart`).
    var at: Double? = nil
    /// How `result` was planned (Kit `Timetable.startMode` when it was made): `.timetable` = scheduled times, the larger
    /// disclaimer, no Start.
    var planMode: Timetable.Mode = .now
}

/// A started trip (Directions > option > Start). `journey` is what the timeline follows (web store.journey).
struct ActiveTrip: Equatable {
    var option: TripOption
    var label: String
    var startedAt: Double
    var journey: TripJourney
}

/// A direction-of-travel chevron along a focused route (web map: 1-3 focused routes).
struct MapChevron: Identifiable {
    let id: String
    let coord: CLLocationCoordinate2D
    let bearing: Double
    let color: Color
    /// The color on the dark map (Kit `RouteColor.mapColor`: a dark route lifted, owner 2026-11-06).
    let darkColor: Color
}

/// The map camera in its own observable: fits and user pans only redraw the Map, never views reading AppModel.
@MainActor @Observable
final class MapCameraModel {
    static let campus = MKCoordinateRegion(center: CLLocationCoordinate2D(latitude: 41.7920, longitude: -87.5960),
                                           span: MKCoordinateSpan(latitudeDelta: 0.03, longitudeDelta: 0.03))
    var position: MapCameraPosition = .region(MapCameraModel.campus)
    /// The follow camera of a started trip (web spec 2026-10-13): on at Start and by the re-center button, off as soon
    /// as the rider drags or zooms the map (or another screen moves it). While on, the map keeps `TripYou.frame` in view.
    var follow = false
    /// Route line width factor for the camera's zoom (Kit `RouteLineWidth.scale`, owner 2026-11-04: thinner zoomed out),
    /// written by MapScreen when a camera move ends and only when it changes (0.05 steps), so the lines redraw rarely.
    var lineScale: Double = 0.7
    /// The part of the map the rider can see, in global points: below the floating chrome, above the sheet (RootView
    /// writes it when the chrome or the settled sheet changes; the follow check runs again then).
    var visibleRect: CGRect = .zero
    /// The rect MapKit fits a `.region` into, in global points (the map minus its bottom padding).
    @ObservationIgnored var safeRect: CGRect = .zero
    /// Phase and leg of the last follow frame ("on-bus|1"): a new one frames again.
    @ObservationIgnored var followKey: String?
    /// The points and visible map of the last follow frame, and when it was made.
    @ObservationIgnored var lastFramed: [LatLon] = []
    @ObservationIgnored var lastFramedRect: CGRect = .zero
    @ObservationIgnored var lastFrameAt: Double = 0
}

/// A route polyline ready for MapKit (coordinates converted and color parsed once per visibility change). `rid` and
/// the bounding box serve a tap on the line (MapScreen `lineHit`, Kit `LineTap`). `width` is the full width (street level,
/// and the tap reach); MapScreen draws a line that is not `focused` thinner when the camera is far out (`lineScale`).
/// `darkColor` is drawn on the dark map (Kit `RouteColor.mapColor`: a dark route lifted in its own hue, owner 2026-11-06).
struct MapLine: Identifiable {
    let id: String
    let rid: String
    let coords: [CLLocationCoordinate2D]
    let color: Color
    let darkColor: Color
    let width: CGFloat
    let focused: Bool
    let minLat: Double, maxLat: Double, minLon: Double, maxLon: Double

    init(id: String, rid: String, coords: [CLLocationCoordinate2D], color: Color, darkColor: Color? = nil, width: CGFloat, focused: Bool = false) {
        self.id = id
        self.rid = rid
        self.coords = coords
        self.color = color
        self.darkColor = darkColor ?? color
        self.width = width
        self.focused = focused
        minLat = coords.map(\.latitude).min() ?? 0
        maxLat = coords.map(\.latitude).max() ?? 0
        minLon = coords.map(\.longitude).min() ?? 0
        maxLon = coords.map(\.longitude).max() ?? 0
    }
}

struct MapStop: Identifiable {
    let stop: Stop
    let isFav: Bool
    var id: String { stop.id }
}

/// Route lines (bottom -> top), the stops served by a visible route, and travel-direction chevrons. `hidden` and `focus`
/// also decide the buses (MapScreen): a hidden route's bus is never drawn unless its route is in focus, and a bus on a
/// faded route is faded (Kit `RouteVisibility.busFaded`).
struct MapLayers {
    var lines: [MapLine] = []
    var stops: [MapStop] = []
    var hidden: Set<String> = []
    var focus: [String]? = nil
    var chevrons: [MapChevron] = []
}

/// A bus marker. `stale` (report older than 60 s) is computed when live data or the clock updates, so the map
/// never reads the clock. `coord` and `bearing` are where `BusMotion` draws it now (on its route line, moving along it)
/// and its heading rotation (unwrapped degrees, so a turn across north goes the short way).
struct MapBus: Identifiable, Equatable {
    let id: String
    let rid: String
    let label: String
    let coord: LatLon
    let bearing: Double?
    let stale: Bool
    /// "Bus 2": its number when its route shows two or more buses (Kit `BusNumbers`, owner 2026-10-30).
    var number: Int? = nil
    /// Off its route on its usual way to a new line (Kit `Seen`, owner 2026-11-11): the badge is marked.
    var transitioning = false
}

/// The bus picked on its route page: each station shows that bus's own time (owner 2026-10-30, web store.busId).
/// `vehicleId` is the bus key (`BusNumbers.key`: vehicle id, else label), the map marker's id.
struct SelectedBus: Equatable {
    let rid: String
    let vehicleId: String
}

/// The app store (web/js/state.js) as an Observable model. Pure rules live in StraightBussingKit; this type
/// only holds state, persists prefs, polls feeds and routes the UI.
///
/// Performance rule: views redraw when a property they read is *assigned*, even with an equal value, so live
/// slices, the stale level and the map focus are only written when they actually change, and derived map
/// data (route lines, stops) is cached.
@MainActor @Observable
final class AppModel {
    let config: LaunchConfig
    @ObservationIgnored let prefsStore: Prefs
    @ObservationIgnored let location = LocationProvider()
    @ObservationIgnored let liveActivity = LiveActivityController()
    @ObservationIgnored let mapCamera = MapCameraModel()
    /// When Retry was last tapped on the status pill. The map context bar ignores taps for a second after it (owner
    /// 2026-11-03: a fast second tap as the pill vanishes, the bar moving up into its place, must never end the trip;
    /// web main.js RETRY_GUARD_MS).
    @ObservationIgnored var retryTappedAt: Date = .distantPast
    var contextBarGuarded: Bool { Date().timeIntervalSince(retryTappedAt) < 1 }
    /// Building and place names on the map (bundled web/data/landmarks.json), in their own observable like the camera.
    @ObservationIgnored let mapLabels = MapLabelModel()
    @ObservationIgnored let busAlerter = BusAlerter()
    /// Bus markers riding their route line (Kit BusTrack, web map/layers.js): `refreshStatus` feeds it the reports,
    /// its steps republish `mapBuses` (`publishBuses`).
    @ObservationIgnored let busMotion = BusMotion()
    /// Sidewalk routes (Apple Maps walking directions) behind the Kit's cache; nil in `-demo` (deterministic CI).
    @ObservationIgnored let walkCache: WalkRouteCache?
    /// Photon address search (only when the on-device index has < 5 matches); nil in `-demo` (no network in CI shots).
    @ObservationIgnored let placeSearcher: PlaceSearcher?
    /// Downloaded schedule files (Library/Caches/schedule); nil in `-demo` (bundled data only, no network).
    @ObservationIgnored let scheduleStore: ScheduleStore?
    @ObservationIgnored var scheduleTask: Task<Void, Never>?
    /// A downloaded schedule waiting for a safe moment to replace the one in use (see `applyPendingSchedule`).
    @ObservationIgnored var pendingStatic: StaticLoader.Loaded?
    /// When a stop or bus on the map was last tapped (a map tap right after it is not an "empty map" tap).
    @ObservationIgnored var lastAnnotationTap: Double = 0
    @ObservationIgnored var lastUserForDirections: LatLon?
    @ObservationIgnored var toastTask: Task<Void, Never>?
    @ObservationIgnored var pollTask: Task<Void, Never>?
    @ObservationIgnored var clockTask: Task<Void, Never>?
    @ObservationIgnored var planTask: Task<Void, Never>?
    /// Background re-plan of the open Directions with new live data (see `refreshDirections`).
    @ObservationIgnored var dirRefreshTask: Task<Void, Never>?
    @ObservationIgnored var lastDirRefresh: Double = 0
    @ObservationIgnored let epoch = Date().timeIntervalSince1970
    @ObservationIgnored var failures = 0
    @ObservationIgnored var booted = false
    /// The app is on screen (scene active or inactive, not background): polling may run.
    @ObservationIgnored var inForeground = true
    @ObservationIgnored var lastAlertsPoll: Double = 0
    /// Polls applied since the app came to the front: before the first one, data from before the break is old
    /// because nothing polled, which is not an outage (no "Live data delayed" alert for it).
    @ObservationIgnored var pollsSinceActive = 0
    /// The notification prompt is up: alerts wait for the answer (never spent on a banner hidden behind it).
    @ObservationIgnored var notifAsking = false
    /// Horizontal accuracy (m) of the last location fix, nil when unknown (TripYou trusts an accurate fix over the
    /// followed bus position).
    @ObservationIgnored var userAccuracy: Double?
    /// The `now` the current `tripFollow` was computed for (trip alerts re-checked later use the same moment).
    @ObservationIgnored var tripFollowNow: Double = 0
    /// Last content sent to the Live Activity (ActivityKit updates are throttled; see `pushLiveActivity`).
    @ObservationIgnored var lastActivityPush: (snap: LiveTripSnapshot, at: Double)?
    /// The merged feed state (`LiveState.applying` works on it). Views read the observed slices below.
    @ObservationIgnored var liveState = LiveState()

    // Static
    var staticData = StaticData()
    var staticFailed: [String] = []
    /// Bumped whenever `staticData` is replaced (part of the map layer cache key).
    var staticVersion = 0
    /// Route search index for the Routes list (RouteSearch.Index), rebuilt when `staticVersion` changes.
    @ObservationIgnored var routeSearchCache: (version: Int, index: RouteSearch.Index)?
    /// The schedule in use: bundled with the app, or a newer validated download from the web app's site.
    var scheduleSource: ScheduleSource = .bundled
    var places: PlaceIndex?
    var predictor: SchedulePredictor?
    // Live: each slice is assigned only when it changes (see `applyLive`).
    var buses: [VehiclePosition] = []
    /// Buses more than a block off their route (Kit `OffRoute`, `LiveState.awayBuses`): hidden, still tracked; never
    /// counted as running. The route page counts them (`RouteText.awayText`).
    var away: [VehiclePosition] = []
    /// Buses off their route on their usual way to a new line (Kit `Seen`, `LiveState.transitioning`): shown, marked,
    /// "Transitioning to new line" on the route page when tapped (owner 2026-11-11).
    var transitioning: [String] = []
    var trips: [TripUpdate] = []
    var alerts: [ServiceAlert] = []
    var liveLoaded = false
    var liveFailed = false
    var lastOk: Double = 0
    var feedTs: Double = 0
    /// Stored, not derived from `now`: the layout only reacts when the level changes.
    var staleLevel: StaleLevel = .err
    /// Stop id -> live arrivals (`Arrivals.index`), rebuilt once per change of `trips`.
    var arrivalIndex: [String: [Arrival]] = [:]
    var mapBuses: [MapBus] = []
    // Prefs + visibility (persisted subset saved on change)
    var routeState = RouteState(routeIds: [])
    var notify = NotifyPrefs()
    var theme = "auto"
    /// System notification permission for bus alerts (checked at launch and on every return to the app).
    var notifPermission: BusAlerter.Permission = .unknown
    /// In-app banner text (bus alerts when system notifications are not allowed, and short confirmations).
    var toast: String?
    /// SF Symbol of the banner ("bell.fill" for bus alerts).
    var toastIcon = "bell.fill"
    /// The status pill under the search bar (web main.js renderPill), written only when it changes.
    var statusPill: LiveText.Pill?
    // User
    var user: LatLon?
    var locState: LocationProvider.State = .unknown
    // Navigation
    var tab: Tab = .current
    var paths: [Tab: [SheetPage]] = [:]
    var detent: Detent = .peek
    /// Location is off and the rider asked for it: offer iOS Settings (RootView alert).
    var showLocationOff = false
    var showSettings = false
    /// Lines by Time (the clock next to the gear; Views/TimePickView.swift).
    var showTimePick = false
    /// Directions' trip start time sheet (Views/LeaveTimeView.swift, owner 2026-11-09).
    var showLeavePick = false
    var showLiveActivityPreview = false
    /// The map feedback button's sheet (Views/FeedbackViews.swift, owner 2026-11-02).
    var showFeedback = false
    /// The rider gave feedback or silenced the ask (UserDefaults `sb.feedbackDone`, AppModel+Feedback.swift): the
    /// map's feedback button is gone for good.
    var feedbackDone: FeedbackAsk.Done?
    /// Bumped at each ping of the feedback button (its badge pulses on the change).
    var feedbackPing = 0
    @ObservationIgnored var feedbackPingTask: Task<Void, Never>?
    /// A sheet covers the map (Settings, Lines by Time, the Live Activity preview, the feedback sheet): the bus markers
    /// stop gliding and move at once until it closes (nothing to see, and no main-thread work for a map nobody looks
    /// at). RootView calls `mapCoverChanged` when it flips.
    var mapCovered: Bool { showSettings || showTimePick || showLeavePick || showLiveActivityPreview || showFeedback }
    var editingOrder = false
    /// The bus whose own times its route page shows instead of the next bus at each stop (owner 2026-10-30): set by
    /// tapping a bus on the map or its row on the route page (again = unpick); cleared when that page closes or the map
    /// no longer draws the bus (it keeps a bus missing from one poll for 45 s, and the pick with it).
    var selectedBus: SelectedBus?
    /// The bus menu's 45 s hold for a bus missing from a poll (Kit `BusMenu.held`; web bus.js `mem`): not observed, it
    /// only carries the last copy of the bus between renders.
    @ObservationIgnored var busMenuMemory: BusMenu.Memory?
    /// The station times' live snapshot and every bus's busTimes for this second and poll (`stationSnapshot`): not
    /// observed, a cache shared by every station on screen (the web memoizes busTimes per bus).
    @ObservationIgnored var stationMemo: StationMemo?
    /// "Bus 1", "Bus 2" per route (route id -> bus key -> number), from the buses the map draws (Kit `BusNumbers`),
    /// written only when it changes.
    var busNumbers: [String: [String: Int]] = [:]
    var confirmDelete: CustomRoute?
    /// Where to land after a confirmed delete: "list" | "detail" | "edit" (web deleteWithConfirm `from`).
    var confirmDeleteFrom = "list"
    /// Stops ring-highlighted on the map by Routes to station (nothing until a mode is chosen).
    var pickHighlights: [String] = []
    /// "Only show the chosen station's routes" (session preference, web pick.js PREF.only).
    var pickOnly = false
    /// A place standing in for your location on Current trip ("Showing stops near X").
    var nearAnchor: Endpoint?
    /// The Directions field being edited (map stop taps fill it, web onStopTap).
    var dirActiveTo = true
    /// "My location" was chosen but location is off (Directions says so).
    var dirMeDenied = false
    /// A "My location" endpoint waiting for the first fix: true = destination, false = start.
    @ObservationIgnored var pendingMe: Bool?
    /// Routes to station mode (nil = the chooser; nothing highlighted until a mode is chosen).
    var pickMode: PickMode?
    /// Demo screenshots: text typed into Directions on open (`-screen search`).
    var demoQuery: String?
    /// Settings > Simulated buses (demo), this session only (AppModel+Simulation.swift). Also what the status pill
    /// and Live Activity labels follow: `-demo` alone simulates without them.
    var simulating = false
    /// Settings opens scrolled to the Simulated buses switch (the "Simulated buses" pill), then resets.
    var settingsAtDemo = false
    /// Bumped when the feed source changes, so a poll still in flight from the other source is dropped.
    @ObservationIgnored var feedGeneration = 0
    /// When the app went to the background while simulating (turns simulated buses off after a long absence).
    @ObservationIgnored var backgroundSince: Double?
    // Directions + trip
    var dir = DirectionsState()
    var activeTrip: ActiveTrip?
    /// The started trip followed against live data (Kit `TripFollow`, web core/tripprogress.js): ONE evaluation per
    /// refresh feeds the timeline, the map's You marker (`tripYou`), the trip alerts and the Live Activity.
    var tripFollow: TripFollow?
    /// Where you are on the trip (Kit `TripYou`, web core/tripyou.js), from the same `tripFollow`: the map's You
    /// marker, its stop labels and the follow camera's frame.
    var tripYou: TripYou?
    // Clock for countdowns
    var now = Date().timeIntervalSince1970

    init(config: LaunchConfig = .parse()) {
        self.config = config
        self.prefsStore = Prefs(demo: config.demo)
        self.walkCache = config.demo ? nil : WalkRouteCache(fetch: { a, b in try await AppleWalkDirections.route(a, b) })
        self.placeSearcher = config.demo ? nil : PlaceSearcher()
        self.scheduleStore = config.demo ? nil : ScheduleStore.standard
        busMotion.onStep = { [weak self] in self?.publishBuses() }
    }

    var colorScheme: ColorScheme? {
        let t = config.theme ?? theme
        return t == "dark" ? .dark : t == "light" ? .light : nil
    }

    // MARK: Prefs

    @ObservationIgnored private var loadingPrefs = false

    func loadPrefs() {
        loadingPrefs = true
        defer { loadingPrefs = false }
        let p = prefsStore.load()
        var s = RouteState(routeIds: staticData.routeIds)
        s.hiddenRoutes = p.hiddenRoutes; s.routeOrder = p.routeOrder; s.customRoutes = p.customRoutes
        s.activeCustom = p.activeCustom; s.prevHidden = p.prevHidden; s.favStops = p.favStops
        routeState = s
        notify = p.notify
        theme = p.theme
    }

    func savePrefs() {
        guard !loadingPrefs else { return }
        let s = routeState, b = s.timeView?.before   // Lines by Time is temporary: what was shown before it is saved
        prefsStore.save(Prefs.Stored(hiddenRoutes: b?.hiddenRoutes ?? s.hiddenRoutes, routeOrder: s.routeOrder, customRoutes: s.customRoutes,
                                     activeCustom: b != nil ? b?.activeCustom : s.activeCustom, prevHidden: b?.prevHidden ?? s.prevHidden,
                                     favStops: s.favStops,
                                     notify: notify, theme: theme))
    }

    /// Apply a core/custom.js-style patch and persist.
    func apply(_ p: StatePatch) {
        routeState.apply(p)
        // Lines by Time: the moment the shown lines change (one deselected or added) the "Lines active at" name goes and
        // the lines stay (web main.js settleTimeView)
        let settle = Custom.settleTimeView(routeState)
        if !settle.isEmpty { routeState.apply(settle) }
        savePrefs()
    }

    /// A bus-alert setting changed: save, then check the station and the trip alerts with it (the 2 stops / 1 stop /
    /// minutes / in-app choices apply to both).
    func updateNotify(_ change: (inout NotifyPrefs) -> Void) {
        change(&notify)
        savePrefs()
        checkBusAlerts()
        checkTripAlerts(tripFollow, now: tripFollowNow)
    }

    func setTheme(_ t: String) {
        theme = t
        savePrefs()
    }

    // MARK: Navigation

    var path: [SheetPage] { paths[tab] ?? [] }
    var page: SheetPage? { path.last }

    func select(_ t: Tab) {
        if t == tab { paths[t] = [] } else { tab = t }
        editingOrder = false
        if detent == .peek { detent = .full }       // switching tabs from collapsed expands (owner 2026-10-12)
        syncMapFocus()
    }

    func push(_ p: SheetPage) {
        showPage(p)
        switch p {
        case .directions, .about, .editCustom: detent = .full
        // pages that opened at the midway stop keep the rider's current state (owner 2026-10-12: two states only)
        case .route(let rid): fitRoute(rid)   // only choosing a route moves the map (web main.js openRoute)
        case .stop, .customRoute, .alerts, .pick, .bus: break
        }
        syncMapFocus()
    }

    /// Puts a page on the current tab's path. Line replaces line (owner 2026-11-02, web ui/router.js `replaceSelf`): a
    /// route page opened from another route page (a map line or bus tap) takes its place, so Back returns to the menu
    /// the first route page was opened from (My Routes, the Routes list, a stop, Alerts, ...), never to the previous line.
    func showPage(_ p: SheetPage) {
        var stack = paths[tab] ?? []
        if case .route(_) = p, case .route(_)? = stack.last { stack.removeLast() }
        // a bus menu opened from a bus menu takes its place too (web bus view replaceSelf): Back returns where the rider was
        if case .bus = p, case .bus? = stack.last { stack.removeLast() }
        stack.append(p)
        paths[tab] = stack
    }

    func back() {
        guard !path.isEmpty else { return }
        if path.last == .pick { pickHighlights = [] }
        paths[tab]?.removeLast()
        syncMapFocus()
    }

    func popToRoot() { paths[tab] = []; syncMapFocus() }

    /// The service alerts on the current tab (status pill "See alert"; Back returns to where the rider was).
    func openAlerts() {
        // rider safety: an alert the rider asked to read is never left under a collapsed sheet
        if page == .alerts { if detent == .peek { detent = .full }; return }
        push(.alerts)
        if detent == .peek { detent = .full }
    }

    /// The route detail view focuses its route on the map (core/visibility.js mapFocus). Writes only on a
    /// real change: every write would redraw the map and every view reading `routeState`.
    func syncMapFocus() {
        var view = "nearby", rid: String? = nil
        if case .route(let r) = page { view = "route"; rid = r }
        if case .bus(let r, _) = page { view = "route"; rid = r }   // the bus menu focuses the bus's line (web mapFocus "bus")
        if routeState.view != view { routeState.view = view }
        if routeState.routeId != rid { routeState.routeId = rid }
    }

    var title: String {
        switch page {
        case .route(let rid): return staticData.routes[rid]?.displayName ?? "Route"
        case .stop(let id): return staticData.stops[id]?.name ?? "Stop"
        case .customRoute(let id): return routeState.customRoutes.first { $0.id == id }?.name ?? "Custom route"
        case .editCustom(let id): return id == nil ? "New custom route" : "Edit custom route"
        case .about: return "About"
        case .directions: return "Directions"
        case .alerts: return "Alerts"
        case .pick: return "Routes to station"
        case .bus(let rid, let key): return busMenuTitle(rid: rid, key: key)
        case nil: return tab.title
        }
    }

    // MARK: Map camera

    func fitRoute(_ rid: String) {
        let pts = (staticData.shapes[rid] ?? []).flatMap { $0 }
        fit(pts.isEmpty ? (staticData.routeStops[rid] ?? []).compactMap { staticData.stops[$0]?.coord } : pts)
    }

    /// Frame points on the map. Any move other than the trip's own follow framing turns the follow camera off
    /// (the rider went to look at something else; the re-center button turns it back on).
    func fit(_ pts: [LatLon], keepFollow: Bool = false) {
        let ok = pts.filter(\.isValid)
        guard let minLat = ok.map(\.lat).min(), let maxLat = ok.map(\.lat).max(),
              let minLon = ok.map(\.lon).min(), let maxLon = ok.map(\.lon).max() else { return }
        if !keepFollow && mapCamera.follow { mapCamera.follow = false }
        let span = MKCoordinateSpan(latitudeDelta: max(0.006, (maxLat - minLat) * 1.35), longitudeDelta: max(0.006, (maxLon - minLon) * 1.35))
        withAnimation(UIAccessibility.isReduceMotionEnabled ? nil : .easeInOut(duration: 0.6)) {
            mapCamera.position = .region(MKCoordinateRegion(center: CLLocationCoordinate2D(latitude: (minLat + maxLat) / 2, longitude: (minLon + maxLon) / 2), span: span))
        }
    }

    func flyTo(_ p: LatLon?, span: Double = 0.008) {
        guard let p, p.isValid else { return }
        if mapCamera.follow { mapCamera.follow = false }
        withAnimation(UIAccessibility.isReduceMotionEnabled ? nil : .easeInOut(duration: 0.6)) {
            mapCamera.position = .region(MKCoordinateRegion(center: CLLocationCoordinate2D(latitude: p.lat, longitude: p.lon),
                                                            span: MKCoordinateSpan(latitudeDelta: span, longitudeDelta: span)))
        }
    }

    // MARK: Map layers (cached)

    private struct LayersKey: Equatable {
        var vis: RouteVisibility.MapVisibility
        var favs: [String]
        var planDim: Bool
        var version: Int
    }

    @ObservationIgnored private var layersMemo: (key: LayersKey, layers: MapLayers)?

    /// Route lines + stops for the map. Rebuilt only when visibility, focus, map order, favorites, a plan being drawn
    /// or the static data change (about 4,000 shape points and every route color), never on a poll, clock tick or
    /// location update.
    var mapLayers: MapLayers {
        let key = LayersKey(vis: mapVisibility, favs: routeState.favStops, planDim: mapPlanRids != nil, version: staticVersion)
        if let memo = layersMemo, memo.key == key { return memo.layers }
        let layers = Self.buildLayers(key.vis, favs: key.favs, planDim: key.planDim, staticData)
        layersMemo = (key: key, layers: layers)
        return layers
    }

    /// The trip drawn on the map: the started one, else the selected Directions option.
    var mapPlan: TripOption? {
        if let t = activeTrip { return t.option }
        if page == .directions, let r = dir.result, r.options.indices.contains(dir.selected) { return r.options[dir.selected] }
        return nil
    }

    /// Directions with no shuttle option: the walk the whole way (sidewalk route once refined), like the web.
    var mapWalkOnly: [LatLon]? {
        guard activeTrip == nil, page == .directions, let r = dir.result, r.options.isEmpty,
              let f = dir.from?.coord, let t = dir.to?.coord else { return nil }
        return r.walkOnlyCoords ?? [f, t]
    }

    /// Route ids of the drawn plan's bus legs (web map.js planRoutes): its buses stay at full strength while every other
    /// bus fades (Kit `RouteVisibility.busFaded`); [] for a walk; nil when no plan is drawn.
    var mapPlanRids: [String]? {
        if let o = mapPlan {
            var out: [String] = []
            for l in o.busLegs where !out.contains(l.rid) { out.append(l.rid) }
            return out
        }
        return mapWalkOnly != nil ? [] : nil
    }

    /// Lines bottom to top. A focused route is drawn even when hidden (the web's stackOrder: its route page during a
    /// trip, or a route the rider hid). Dimmed: routes out of focus, and every line while a plan is drawn (the web's
    /// dimAll; the plan's own legs are drawn bold on top). No chevrons while a plan is drawn (as the web).
    static func buildLayers(_ vis: RouteVisibility.MapVisibility, favs: [String], planDim: Bool = false, _ S: StaticData) -> MapLayers {
        let hidden = Set(vis.hidden), focus = vis.focus.map { Set($0) }
        let drawn = { (rid: String) in !hidden.contains(rid) || focus?.contains(rid) == true }
        var lines: [MapLine] = []
        // Bottom -> top: MapKit draws later content above earlier content.
        for rid in vis.order.reversed() where drawn(rid) {
            guard let r = S.routes[rid] else { continue }
            let focused = focus?.contains(rid) == true
            let dim = planDim || (focus != nil && !focused)
            let color = dim ? Color.dimmed(hex: r.color) : Color(hex: r.color)
            let dark = RouteColor.mapColor(r.color, dark: true)   // a dark route lifted for the dark map (owner 2026-11-06)
            let darkColor = dim ? Color.dimmed(hex: dark) : Color(hex: dark)
            for (i, line) in (S.shapes[rid] ?? []).enumerated() {
                lines.append(MapLine(id: "\(rid)-\(i)", rid: rid, coords: line.map(\.cl), color: color, darkColor: darkColor, width: dim ? 3 : 5, focused: focused))
            }
        }
        var ids = Set<String>()
        for (rid, list) in S.routeStops where drawn(rid) { ids.formUnion(list) }
        let fav = Set(favs)
        let stops = ids.compactMap { S.stops[$0] }.sorted { $0.id < $1.id }.map { MapStop(stop: $0, isFav: fav.contains($0.id)) }
        // 1-3 focused routes get direction-of-travel chevrons (GTFS shape point order = travel direction)
        var chevrons: [MapChevron] = []
        if !planDim, let f = vis.focus, (1...3).contains(f.count) {
            for rid in f {
                let color = Color(hex: S.routes[rid]?.color)
                let darkColor = Color(hex: RouteColor.mapColor(S.routes[rid]?.color, dark: true))
                for (li, line) in (S.shapes[rid] ?? []).enumerated() {
                    // every 320 m like the web, but at most `maxChevrons` per line: each one is a SwiftUI
                    // annotation view, and the longest routes (33 km) would otherwise add 100 each
                    let spacing = max(320, Geometry.pathLength(line) / Double(maxChevrons))
                    for (k, c) in chevronPoints(line, spacingM: spacing).enumerated() {
                        chevrons.append(MapChevron(id: "\(rid)-\(li)-\(k)", coord: c.at.cl, bearing: c.bearing, color: color, darkColor: darkColor))
                    }
                }
            }
        }
        return MapLayers(lines: lines, stops: stops, hidden: hidden, focus: vis.focus, chevrons: chevrons)
    }

    /// Chevrons per shape line at most (3 focused routes: at most about 120 annotations).
    static let maxChevrons = 40

    /// Chevron spots every `spacingM` meters along a polyline, each with the travel bearing there.
    static func chevronPoints(_ line: [LatLon], spacingM: Double = 320) -> [(at: LatLon, bearing: Double)] {
        var out: [(at: LatLon, bearing: Double)] = []
        guard line.count >= 2 else { return out }
        var carry = spacingM / 2
        for i in 1..<line.count {
            let a = line[i - 1], b = line[i]
            let d = Geo.hav(a, b)
            guard d > 0 else { continue }
            var pos = carry
            while pos <= d {
                let f = pos / d
                out.append((LatLon(lat: a.lat + (b.lat - a.lat) * f, lon: a.lon + (b.lon - a.lon) * f), Geo.bearing(a, b)))
                pos += spacingM
            }
            carry = pos - d
        }
        return out
    }

    // MARK: Trip geometry (cached)

    @ObservationIgnored private var roadMemo: [String: [LatLon]] = [:]

    /// A bus leg as drawn on the map: along the route's road shape between its stops (Kit `BusLeg.roadPath`,
    /// the web's map/map.js renderPlan), never a straight stop-to-stop line while the stops are on the shape.
    /// Cached per leg and static data version, so the map body can call it on every redraw.
    func roadPath(_ leg: BusLeg) -> [LatLon] {
        let key = "\(staticVersion)|\(leg.rid)|\(leg.board.id ?? "")>\(leg.alight.id ?? "")|\(leg.stopIds.joined(separator: ","))|\(leg.board.lat),\(leg.board.lon)>\(leg.alight.lat),\(leg.alight.lon)"
        if let p = roadMemo[key] { return p }
        let p = leg.roadPath(shapes: staticData.shapes, routeStops: staticData.routeStops)
        if roadMemo.count > 64 { roadMemo.removeAll() }
        roadMemo[key] = p
        return p
    }

    // MARK: Derived

    var hidden: [String] { RouteVisibility.effectiveHidden(routeState) }
    var mapVisibility: RouteVisibility.MapVisibility { RouteVisibility.mapVisibility(routeState) }

    func route(_ rid: String) -> Route? { staticData.routes[rid] }
    func running(_ rid: String) -> Int { Arrivals.runningCount(buses: buses, rid: rid) }
    /// The feed is in error with no last-known buses: nothing can be said about which shuttles run (web
    /// core/arrivals.js liveUnknown). A feed outage is not a service outage.
    var liveOutage: Bool { liveLoaded && buses.isEmpty && staleLevel == .err }
    /// Fresh but empty feed while routes are scheduled (Operating.silentService): never "no shuttles running".
    var silentService: Bool {
        Operating.silentService(loaded: liveLoaded, buses: buses, level: staleLevel, routeIds: staticData.routeIds,
                                service: staticData.service, now: now)
    }
    /// Silent-service explanation naming the visible scheduled routes. With `among` (a stop's routes): nil when
    /// none of those is scheduled now.
    func silentText(among: Set<String>? = nil) -> String? {
        let rids = Operating.scheduledRoutes(staticData.routeIds, service: staticData.service, now: now, hidden: Set(hidden), among: among)
        if among != nil && rids.isEmpty { return nil }
        return Operating.silentText(rids, routes: staticData.routes, service: staticData.service, now: now, phone: "773.702.8181")
    }
    /// Live arrivals at a stop from the per-poll index (same result as `Arrivals.arrivalsFor`).
    func arrivals(at stopId: String, routeId: String? = nil) -> [Arrival] {
        Arrivals.arrivals(in: arrivalIndex, stopId: stopId, routeId: routeId, hidden: routeId == nil ? Set(hidden) : [], now: now)
    }
    var activeAlerts: [ServiceAlert] { Arrivals.activeAlerts(alerts, now: now) }
    /// The feed never answered: never "No active alerts" then (Kit `Arrivals.alertsUnknown`, web alertsUnknown).
    var alertsUnknown: Bool { liveLoaded && Arrivals.alertsUnknown(failed: liveFailed, lastOk: lastOk, alerts: alerts) }
    func isFav(_ stopId: String) -> Bool { routeState.favStops.contains(stopId) }
    /// Live data is delayed or down (arrival times get "~", rows say "Live, delayed" / "Last known").
    var isStale: Bool { staleLevel != .fresh }
    /// Short route name for chips and sentences (web nameOf: short, else long, else id).
    func shortName(_ rid: String) -> String {
        guard let r = route(rid) else { return rid }
        return !r.short.isEmpty ? r.short : !r.long.isEmpty ? r.long : rid
    }
    /// Long route name (web longName: long, else short, else id).
    func longName(_ rid: String) -> String { route(rid)?.displayName ?? rid }

    /// Header text right of "Current trip": the next bus at the nearest stop ("53RD · 4 min"; web metaNearby); on a line
    /// with several buses it names the bus as on its map badge, "53RD, Bus 2 · 4 min" (owner 2026-11-06, web metaStop).
    /// Since 2026-11-20 (station times) the first live or est. time there in minutes, as the web's stop header (metaStop
    /// headRow): an estimate "53RD · ~5 min est."; never an estimate without minutes (past 10 min, or a line without
    /// minutes under the per-line rule).
    var nearbyMeta: String {
        guard liveLoaded, let p = user ?? nearAnchor?.coord,
              let s = StationSearch.near(staticData, p, maxM: 5000, max: 1, hidden: Set(hidden)).first,
              let a = nearbyRows(at: s.id).first(where: { !StationTimes.noMinutes($0, now: now) }) else { return "" }
        let m = TimeFmt.minsUntil(a.t, from: now), num = BusNumbers.arrivalName(a.arrival, numbers: busNumbers)
        let t = a.kind == .est ? "\(StationTimes.words(a, now: now)?.text ?? "") \(StationTimes.Words.est)" : m < 1 ? "Now" : (isStale ? "~" : "") + "\(m) min"
        return shortName(a.rid) + (num.isEmpty ? "" : ", " + num) + " · " + t
    }

    /// The merged live state for Kit functions called from views (built from the observed slices, so the
    /// calling view redraws when they change).
    var live: LiveState {
        var s = LiveState()
        s.buses = buses; s.trips = trips; s.alerts = alerts; s.feedTs = feedTs; s.lastOk = lastOk
        s.failed = liveFailed; s.loaded = liveLoaded
        return s
    }
}
