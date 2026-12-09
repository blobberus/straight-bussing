import Foundation
import SwiftUI
import UIKit
import StraightBussingKit

/// Loading, polling, location, directions and the started trip.
extension AppModel {
    /// Service alerts change rarely: fetched every 60 s; vehicles + trip updates every 10 s.
    static let alertsEveryS = 60.0

    /// Boot: bundled static data, prefs, then live polling (or the demo feed). Idempotent.
    func start() {
        guard !booted else { return }
        booted = true
        liveActivity.endLeftovers()   // an activity from an earlier run would show old numbers forever
        Task { await boot() }
    }

    func boot() async {
        guard let dir = Bundle.main.url(forResource: "data", withExtension: nil) else {
            staticFailed = ["data (bundle folder missing)"]
            finishBoot()
            return
        }
        // JSON parsing and the place index are pure work on Sendable values: keep them off the main thread.
        // The schedule is the newest valid copy on the device (a download from the web app's site, else the
        // bundled one); checking the site for a newer one waits until the app is up (`refreshSchedule`).
        let store = scheduleStore
        let staticTask = Task.detached(priority: .userInitiated) { ScheduleStore.loadBest(bundled: dir, store: store) }
        let placesTask = Task.detached(priority: .utility) { ScheduleStore.loadBestPlaces(bundled: dir, store: store) }
        // map labels: bundled only (curated names, not part of the daily schedule download); missing = no labels
        let landmarksTask = Task.detached(priority: .utility) { StaticLoader.loadLandmarks(from: dir) }
        let best = await staticTask.value
        staticData = best.loaded.data
        staticFailed = best.loaded.failed
        scheduleSource = best.source
        staticVersion += 1
        finishBoot()
        mapLabels.setLandmarks(await landmarksTask.value)
        places = await placesTask.value
        if config.demo { applyLaunchScreen() } else { refreshSchedule() }
    }

    /// Everything that needs the static data: predictor, prefs, location, clock, polling.
    func finishBoot() {
        predictor = SchedulePredictor(segments: staticData.segments, routeStops: staticData.routeStops)
        loadPrefs()
        location.onUpdate = { [weak self] p, acc, st in
            guard let self, !self.config.demo else { return }
            if self.locState != st { self.locState = st }
            if let p { self.userAccuracy = acc; self.user = p; self.userMoved(p) }
            if st == .denied, self.pendingMe != nil { self.pendingMe = nil; self.dirMeDenied = true }
        }
        if config.demo {
            if !config.noLocation {   // -noloc: the "Use my location" first state
                user = DemoConfig.origin
                locState = .granted
            }
            seedDemo()
        } else {
            locState = location.state
            location.resumeIfAuthorized()
        }
        startBusAlerts()
        startClock()
        resumePolling()
        loadFeedback()   // the map's feedback button and its pings (AppModel+Feedback.swift)
    }

    // MARK: Polling

    /// The static data is in (or failed): polling and the clock may run.
    var bootDone: Bool { !staticData.isEmpty || !staticFailed.isEmpty }

    func resumePolling() {
        // never from the background (a switch of the feed source can finish its first poll after the app left)
        guard pollTask == nil, bootDone, inForeground else { return }
        pollTask = Task { [weak self] in
            while !Task.isCancelled {
                guard let self else { return }
                await self.pollOnce()
                let delay = self.pollDelay
                try? await Task.sleep(nanoseconds: UInt64(delay * 1_000_000_000))
            }
        }
    }

    func pausePolling() {
        pollTask?.cancel()
        pollTask = nil
    }

    /// Seconds between polls while the app is open: 10 like the web; 20 in Low Power Mode (still far inside the
    /// 60 s "can't reach" limit, so every freshness flag works the same); 30 after 3 failures in a row; 5 with
    /// simulated buses. In the background nothing polls (`didEnterBackground`).
    var pollDelay: Double {
        if feedSimulated { return 5 }
        if failures >= 3 { return 30 }
        return ProcessInfo.processInfo.isLowPowerModeEnabled ? 20 : 10
    }

    /// Back in the app: the clock and the freshness flags first (data from before the break must never look
    /// fresh while the first new poll is on its way), then polling, the clock tick, permissions, schedule check.
    func didBecomeActive() {
        inForeground = true
        if !mapCovered { busMotion.resume() }
        pollsSinceActive = 0   // data from before the break is old because nothing polled: not an outage
        now = Date().timeIntervalSince1970
        refreshStatus()
        refreshTrip()   // the trip timeline and the Live Activity say "delayed" too, not only the pill
        resumePolling()
        if clockTask == nil && bootDone { startClock() }
        refreshNotifPermission()
        refreshSchedule()
    }

    /// Leaving the app: one fresh Live Activity update, then no polling and no clock tick in the background.
    func didEnterBackground() {
        inForeground = false
        busMotion.pause()   // no animation work in the background: every move ends where it was going
        flushLiveActivity()
        pausePolling()
        clockTask?.cancel()
        clockTask = nil
    }

    func pollOnce() async {
        let poll: FeedPoll
        let gen = feedGeneration
        if config.noBus {
            poll = DemoConfig.noBusPoll(now: Date().timeIntervalSince1970)
        } else if feedSimulated {
            poll = DemoFeed.poll(staticData: staticData, now: Date().timeIntervalSince1970, epoch: epoch)
        } else {
            let started = Date().timeIntervalSince1970
            let withAlerts = started - lastAlertsPoll >= Self.alertsEveryS
            poll = await FeedClient().poll(alerts: withAlerts)
            guard gen == feedGeneration else { return }   // switched to simulated buses meanwhile: never mix
            // paused mid-request (the app left): a cancelled request is not a feed failure, drop it
            if Task.isCancelled { return }
            if withAlerts, (try? poll.alerts.get()) != nil { lastAlertsPoll = started }   // a failed fetch retries next poll
        }
        let t = Date().timeIntervalSince1970
        applyLive(liveState.applying(poll, staticData: staticData, now: t), now: t)
        failures = liveState.failed ? failures + 1 : 0
        pollsSinceActive += 1
        refreshTrip()   // the trip alerts go out from the same evaluation (BusAlerts.swift checkTripAlerts)
        refreshDirections()
        checkBusAlerts()
        if pendingStatic != nil { applyPendingSchedule() }
    }

    // MARK: Schedule updates (newer web/data from the web app's site; ScheduleUpdate.swift in the Kit)

    /// Ask the site for a newer schedule if the daily check is due (the Kit's `ScheduleUpdater` keeps the
    /// date of the last check, so calling this on every return to the app costs one small file read). Never in
    /// `-demo`; never blocks anything: the download, the validation and the new place index run off the main
    /// thread, and the result is swapped in only when it is safe.
    func refreshSchedule() {
        guard let store = scheduleStore, scheduleTask == nil, bootDone else { return }
        let current = staticData.generated, currentPlaces = places?.generated
        let updater = ScheduleUpdater(store: store)
        scheduleTask = Task { [weak self] in
            let r = await updater.run(current: current, currentPlaces: currentPlaces, now: Date().timeIntervalSince1970)
            guard let self else { return }
            self.scheduleTask = nil
            if let p = r.places { self.places = p }
            if let d = r.data {
                self.pendingStatic = d
                self.applyPendingSchedule()
            }
        }
    }

    /// Swap in a downloaded schedule while nothing in progress was planned with the old one: not during a
    /// started trip or with Directions open (then after a later poll). Prefs, map order and favorites stay.
    func applyPendingSchedule() {
        // Directions on another tab's stack still shows a plan made with the old stops
        guard let d = pendingStatic, activeTrip == nil, !paths.values.contains(where: { $0.contains(.directions) }) else { return }
        pendingStatic = nil
        staticData = d.data
        staticFailed = d.failed
        scheduleSource = .downloaded
        staticVersion += 1
        predictor = SchedulePredictor(segments: staticData.segments, routeStops: staticData.routeStops)
        if routeState.routeIds != staticData.routeIds { routeState.routeIds = staticData.routeIds }
        refreshStatus()
    }

    /// Publish a merged poll: every observed slice is assigned only when it differs, so a view that reads
    /// `alerts` is not redrawn because buses moved, and an unchanged feed redraws nothing but the clock.
    func applyLive(_ s: LiveState, now t: Double) {
        liveState = s
        if buses != s.buses { buses = s.buses }
        if away != s.awayBuses { away = s.awayBuses }
        if transitioning != s.transitioning { transitioning = s.transitioning }
        if trips != s.trips {
            trips = s.trips
            arrivalIndex = Arrivals.index(trips: s.trips)
        }
        if alerts != s.alerts { alerts = s.alerts }
        if liveLoaded != s.loaded { liveLoaded = s.loaded }
        if liveFailed != s.failed { liveFailed = s.failed }
        if lastOk != s.lastOk { lastOk = s.lastOk }
        if feedTs != s.feedTs { feedTs = s.feedTs }
        now = t
        refreshStatus()
    }

    /// Stale level, status pill and bus marker staleness for `now`, written only when they change.
    func refreshStatus() {
        let level = liveState.staleLevel(now: now)
        if staleLevel != level { staleLevel = level }
        let pill = LiveText.pill(level: level, polled: liveLoaded, lastOk: lastOk, feedTs: feedTs, loaded: liveLoaded,
                                 busCount: buses.count, silent: silentService, alerts: activeAlerts.count)
        if statusPill != pill { statusPill = pill }
        // buses ride their route line (Kit BusTrack, BusMotion; web map/track.js): a changed report starts a move from
        // where the badge is now; `-demo` (CI), Reduce Motion and a sheet over the map move at once
        let reports = liveState.buses.enumerated().map { i, b in
            BusMotion.Report(id: BusNumbers.key(b) ?? "bus-\(i)", rid: b.trip.routeId ?? "", label: b.displayLabel, coord: b.coord,
                             bearing: b.bearing, vt: b.timestamp)
        }
        // a bus more than a block off its route (Kit OffRoute) leaves the map at once, not after the 45 s drop-out hold
        let awayIds = Set(liveState.awayBuses.compactMap { BusNumbers.key($0) })
        busMotion.update(reports, shapes: staticData.shapes, version: staticVersion, now: now,
                         reduce: UIAccessibility.isReduceMotionEnabled || config.demo || mapCovered, away: awayIds)
        publishBuses()
    }

    /// A sheet opened over the map or closed: stop the glides (each bus is drawn where it is going) or let them run again.
    func mapCoverChanged() {
        if mapCovered { busMotion.pause() } else if inForeground { busMotion.resume() }
    }

    /// The bus markers where `busMotion` draws them now (stale for `now`), set as is: every step is a point on the
    /// route line (no SwiftUI animation, which would draw a straight line across the block). A bus missing from the
    /// last poll while others report stays for up to 45 s (`BusMotion.missingS`).
    func publishBuses() {
        let t = now
        let drawn = busMotion.drawn()
        // "Bus 1", "Bus 2" on routes the map shows with two or more buses (owner 2026-10-30): numbered from what is drawn,
        // so a bus missing from one poll (kept 45 s) keeps its number and its pick; a bus a rule hides (off its route,
        // idle) keeps its place up to 15 min, so the others keep their numbers while it blinks (owner 2026-11-11)
        let nums = BusNumbers.byRoute(BusNumbers.numberedPairs(drawn: drawn.map { (rid: $0.rid, key: Optional($0.id)) },
                                                               held: liveState.numberHeld, now: t))
        if busNumbers != nums { busNumbers = nums }
        let trans = Set(liveState.transitioning)   // off its route on its way to a new line (Kit Seen): marked
        let markers = drawn.map { d in
            MapBus(id: d.id, rid: d.rid, label: d.label, coord: d.coord, bearing: d.rotation, stale: d.vt > 0 && t - d.vt > 60,
                   number: nums[d.rid]?[d.id], transitioning: trans.contains(d.id))
        }
        if mapBuses != markers { mapBuses = markers }
    }

    func startClock() {
        clockTask?.cancel()
        clockTask = Task { [weak self] in
            while !Task.isCancelled {
                try? await Task.sleep(nanoseconds: 15_000_000_000)
                guard let self else { return }
                self.now = Date().timeIntervalSince1970
                self.refreshStatus()
                // a started trip ages with the clock too (freshness, "Leave in N min"), not only on a poll
                self.refreshTrip()
            }
        }
    }

    // MARK: Location

    /// The feed is really being polled now (the app is in front and has polled since it came back): only then is
    /// old data an outage worth one "Live data delayed" alert.
    var feedPolling: Bool { inForeground && pollTask != nil && pollsSinceActive > 0 }

    func locate() {
        if config.demo { user = DemoConfig.origin; locState = .granted; flyTo(user, span: 0.012); return }
        location.request()
        if let u = user { flyTo(u, span: 0.012) }
    }

    func nearestStops(max: Int = 3) -> [Geo.NearStop] {
        guard let u = user else { return [] }
        return Geo.nearestStops(staticData.stops, u, max: max, maxM: 1500, routeStops: staticData.routeStops)
    }

    // MARK: Directions

    var plannerData: PlannerData {
        PlannerData(stops: staticData.stops, routeStops: staticData.routeStops, routeOrder: staticData.routeStopIds,
                    trips: liveState.trips, buses: liveState.buses, service: staticData.service)
    }

    /// Open Directions (optionally to a destination) and plan. Returns the planning task (demo screens await it).
    @discardableResult
    func openDirections(to: Endpoint? = nil) -> Task<Void, Never>? {
        // a new destination is a new trip: a started one ends (else "Trip to X" would follow a plan to Y)
        if let to, to != dir.to, activeTrip != nil { endTrip() }
        if dir.from == nil, let u = user { dir.from = Endpoint(label: "My location", coord: u, isMe: true) }
        if let to { dir.to = to }
        if page != .directions { push(.directions) }
        return replan()
    }

    /// Stop detail "Directions" (web dir:to-stop): to the stop, from your location when the start is empty or is
    /// this stop. A started trip ends when the destination changes (`openDirections`).
    func directionsTo(stopId: String) {
        guard let st = staticData.stops[stopId] else { return }
        if dir.from == nil || dir.from?.stopId == stopId {
            if activeTrip != nil { endTrip() }
            dir.from = user.map { Endpoint(label: "My location", coord: $0, isMe: true) }
        }
        dirActiveTo = false
        openDirections(to: Endpoint(label: st.name, coord: st.coord, stopId: stopId))
    }

    /// Stop detail "From here" (web dir:from-stop): the stop as the start, the destination to be typed. New
    /// endpoints are a new trip, so a started one ends.
    func directionsFrom(stopId: String) {
        guard let st = staticData.stops[stopId] else { return }
        if activeTrip != nil { endTrip() }
        dir.from = Endpoint(label: st.name, coord: st.coord, stopId: stopId)
        dir.to = nil
        dirActiveTo = true
        openDirections()
    }

    /// New endpoints mean a new trip: a started one ends (web directions.js endPlanJourney).
    func setEndpoint(_ which: WritableKeyPath<DirectionsState, Endpoint?>, _ e: Endpoint?) {
        if activeTrip != nil { endTrip() }
        dir[keyPath: which] = e
        replan()
    }

    /// Set the trip start time (owner 2026-11-09; nil or a time already past = Leave now) and re-plan. A new start time is a
    /// new trip, like a new endpoint: a started one ends.
    func setStartTime(_ at: Double?) {
        let keep: Double? = Timetable.startMode(at, now: Date().timeIntervalSince1970) == .now ? nil : at
        if keep == dir.at { return }
        if activeTrip != nil { endTrip() }
        dir.at = keep
        replan()
    }

    func swapEndpoints() {
        if activeTrip != nil { endTrip() }
        let f = dir.from
        dir.from = dir.to
        dir.to = f
        replan()
    }

    /// "My location" for a Directions field: now when known, else after the location prompt (web useMyLocation).
    func useMyLocation(to: Bool) {
        dirMeDenied = false
        if let u = user {
            setEndpoint(to ? \DirectionsState.to : \DirectionsState.from, Endpoint(label: "My location", coord: u, isMe: true))
            return
        }
        if locState == .denied { dirMeDenied = true; showLocationOff = true; return }
        pendingMe = to
        locate()
    }

    /// A new location: fill a pending "My location", keep a my-location start current (moves over 50 m re-plan,
    /// like the web), and re-follow the started trip.
    func userMoved(_ p: LatLon) {
        if let to = pendingMe {
            pendingMe = nil
            setEndpoint(to ? \DirectionsState.to : \DirectionsState.from, Endpoint(label: "My location", coord: p, isMe: true))
        } else if page == .directions, dir.from?.isMe == true, Geo.hav(lastUserForDirections ?? dir.from!.coord, p) > 50 {
            lastUserForDirections = p
            dir.from = Endpoint(label: "My location", coord: p, isMe: true)
            replan()
        }
        if activeTrip != nil { refreshTrip() }
    }

    /// A card tapped in Directions: select and frame it; during a trip the timeline follows that option (web
    /// syncJourney(picked) replaces the stops and bus to follow, even on the same route).
    func selectOption(_ i: Int) {
        guard let r = dir.result, r.options.indices.contains(i) else { return }
        dir.selected = i
        fit(planPoints(r.options[i]))
        if let trip = activeTrip, let j = TripJourney.plan(r.options[i], to: trip.label), j.legSignature != trip.journey.legSignature {
            activeTrip = ActiveTrip(option: r.options[i], label: trip.label, startedAt: trip.startedAt, journey: j)
            routeState.journey = Journey(rids: j.rids, label: j.label, kind: .plan)
            refreshTrip(forceActivity: true)
        }
    }

    /// New endpoints: plan on a background thread, then select the first option and frame it on the map, then
    /// swap in sidewalk routes (`refineDirections`). Cancelling the task (new endpoints) drops both results.
    @discardableResult
    func replan() -> Task<Void, Never>? {
        planTask?.cancel()
        planTask = nil
        if dir.refining { dir.refining = false }
        guard let f = dir.from, let t = dir.to else {
            if dir.result != nil { dir.result = nil }
            return nil
        }
        dir.result = nil
        dir.selected = 0
        let task = Task { [weak self] in
            guard let self else { return }
            let (r, mode) = await self.computePlan(from: f.coord, to: t.coord)
            guard !Task.isCancelled, self.dir.from == f, self.dir.to == t else { return }
            self.dir.planMode = mode
            self.dir.result = r
            self.dir.selected = 0
            if let o = r.options.first { self.fit(self.planPoints(o)) }
            await self.refineDirections(r, from: f, to: t)
        }
        planTask = task
        return task
    }

    /// Sidewalk routes for the plan on screen (web directions.js replan): the straight-line estimates show first,
    /// then the routed walks replace them (never shorter than the straight line, every time still "est."),
    /// options are re-ranked and dropped if their bus would now be missed, and the walk-only line is routed.
    /// Keeps the card the rider picked (by route key); a newer plan (cancelled task, new endpoints) wins.
    func refineDirections(_ r: PlanResult, from f: Endpoint, to t: Endpoint) async {
        guard let router = walkCache?.router else { return }
        dir.refining = true
        let data = plannerData, predict = predictor, tt = dir.planMode == .timetable ? staticData.timetable : nil
        let refined = await Planner.refinePlan(r, from: f.coord, to: t.coord, walkRoute: router, data: data, predict: predict, timetable: tt)
        guard !Task.isCancelled, dir.from == f, dir.to == t, let cur = dir.result else { return }
        let opts = cur.options
        let oldKey = opts.indices.contains(dir.selected) ? opts[dir.selected].key : nil
        let picked = dir.selected != 0
        let sel = (picked ? oldKey.flatMap { k in refined.options.firstIndex { $0.key == k } } : nil) ?? 0
        dir.result = refined
        dir.selected = sel
        dir.refining = false
        // re-ranking can put another route first: frame that one
        if refined.options.indices.contains(sel), refined.options[sel].key != oldKey { fit(planPoints(refined.options[sel])) }
    }

    /// Minimum seconds between background re-plans of the open Directions.
    static let dirRefreshS = 8.0

    /// New live data while Directions is open: re-plan in the background with the new predictions (like the
    /// web's replan on trips/buses changes) so "(live)" boarding times and waits stay current. Keeps the
    /// selected option (by route key), never moves the map, skipped while a new-endpoint plan is running.
    func refreshDirections() {
        // `dir.result` is nil while a new-endpoint plan runs (replan clears it), so this never races it.
        guard page == .directions, let f = dir.from, let t = dir.to, dir.result != nil, !dir.refining,
              dirRefreshTask == nil, !liveState.failed else { return }
        let wall = Date().timeIntervalSince1970
        guard wall - lastDirRefresh >= Self.dirRefreshS else { return }
        // a timetable plan uses no live data: nothing to refresh until its start time is near (then live times take over)
        if dir.planMode == .timetable && Timetable.startMode(dir.at, now: wall) == .timetable { return }
        lastDirRefresh = wall
        dirRefreshTask = Task { [weak self] in
            guard let self else { return }
            let (r0, mode) = await self.computePlan(from: f.coord, to: t.coord)
            var r = r0
            if let router = self.walkCache?.router {   // cached sidewalk routes: the walks stay routed
                r = await Planner.refinePlan(r, from: f.coord, to: t.coord, walkRoute: router, data: self.plannerData,
                                             predict: self.predictor, timetable: mode == .timetable ? self.staticData.timetable : nil)
            }
            self.dirRefreshTask = nil
            // Drop it if the endpoints changed meanwhile (a fresh plan is coming) or Directions closed.
            guard self.page == .directions, self.dir.from == f, self.dir.to == t, let old = self.dir.result else { return }
            let key = old.options.indices.contains(self.dir.selected) ? old.options[self.dir.selected].key : nil
            self.dir.planMode = mode
            self.dir.result = r
            self.dir.selected = key.flatMap { k in r.options.firstIndex { $0.key == k } } ?? min(self.dir.selected, max(0, r.options.count - 1))
            // a live re-plan never moves the boarding stop of a started trip; only another set of routes replaces it
            if let trip = self.activeTrip, r.options.indices.contains(self.dir.selected),
               let j = TripJourney.plan(r.options[self.dir.selected], to: trip.label), Set(j.rids) != Set(trip.journey.rids) {
                self.activeTrip = ActiveTrip(option: r.options[self.dir.selected], label: trip.label, startedAt: trip.startedAt, journey: j)
                self.routeState.journey = Journey(rids: j.rids, label: j.label, kind: .plan)
                self.refreshTrip()
            }
        }
    }

    /// When the plan starts and how (owner 2026-11-09, Kit `Timetable.startMode`): now; a chosen time under 10 minutes away
    /// (live times from then); later (the timetable). A chosen time already past goes back to Leave now.
    func planStart() -> (t0: Double, mode: Timetable.Mode) {
        let wall = Date().timeIntervalSince1970
        if dir.at != nil, Timetable.startMode(dir.at, now: wall) == .now { dir.at = nil }
        let mode = Timetable.startMode(dir.at, now: wall)
        return (mode == .now ? wall : dir.at ?? wall, mode)
    }

    /// `Planner.plan` off the main thread (its inputs are Sendable value snapshots), from `planStart`: a timetable plan
    /// reads `staticData.timetable` (none loaded = no options; DirectionsView says the timetable could not load).
    func computePlan(from: LatLon, to: LatLon) async -> (PlanResult, Timetable.Mode) {
        let start = planStart(), data = plannerData, predict = predictor
        let tt = start.mode == .timetable ? staticData.timetable : nil
        if start.mode == .timetable && tt == nil {
            return (Planner.plan(from: from, to: to, now: start.t0, data: nil), start.mode)   // walking only
        }
        let r = await Task.detached(priority: .userInitiated) {
            Planner.plan(from: from, to: to, now: start.t0, data: data, predict: predict, timetable: tt)
        }.value
        return (r, start.mode)
    }

    /// Everything the map draws for an option (sidewalk walks, road-following bus legs), for framing it.
    func planPoints(_ o: TripOption) -> [LatLon] {
        o.legs.flatMap { l -> [LatLon] in
            switch l {
            case .walk(let w): return w.coords ?? [w.from.coord, w.to.coord]
            case .bus(let b): return roadPath(b)
            }
        }
    }

    /// Directions suggestions for a field's text (web directions.js computeSugs): My location, then stations whose
    /// name has the whole typed word(s), strong nearby places (on-device, whole-word name match), stations that only
    /// partly match, other places (Photon's merged in). With a spelling assumption, stations are matched with the
    /// corrected text too. Pure and nonisolated, so it runs off the main thread.
    nonisolated static func suggestions(_ q: String, user: LatLon?, staticData S: StaticData, places: [PlaceHit],
                                        assumed: SearchAssumption?) -> [Endpoint] {
        let t = q.trimmingCharacters(in: .whitespacesAndNewlines)
        var out: [Endpoint] = []
        if t.isEmpty || "my location".hasPrefix(t.lowercased()) {
            out.append(Endpoint(label: "My location", coord: user ?? LatLon(lat: .nan, lon: .nan), isMe: true,
                                sub: user != nil ? "Use current location" : "Allow location access"))
        }
        guard !t.isEmpty else { return out }
        let qw = PlaceIndex.norm(t).split(separator: " ").map(String.init)
        var found = StationSearch.match(S.stops, stopRoutes: S.stopRoutes, t, max: 5)
        if found.isEmpty, let a = assumed { found = StationSearch.match(S.stops, stopRoutes: S.stopRoutes, a.to, max: 5) }
        func routesText(_ id: String) -> String {
            (S.stopRoutes[id] ?? []).map { rid in
                guard let r = S.routes[rid] else { return rid }
                return !r.short.isEmpty ? r.short : !r.long.isEmpty ? r.long : rid
            }.joined(separator: ", ")
        }
        let stops = found.map { m -> (e: Endpoint, whole: Bool) in
            let words = Set(PlaceIndex.norm(m.name).split(separator: " ").map(String.init))
            return (Endpoint(label: m.name, coord: m.coord, stopId: m.id, sub: "Shuttle stop · " + routesText(m.id)), qw.allSatisfy { words.contains($0) })
        }
        let pl = places.map { (e: Endpoint(label: $0.label, coord: $0.coord, sub: $0.sub.isEmpty ? "Place" : $0.sub), strong: $0.local && $0.score >= 85) }
        out += stops.filter(\.whole).map(\.e) + pl.filter(\.strong).map(\.e) + stops.filter { !$0.whole }.map(\.e) + pl.filter { !$0.strong }.map(\.e)
        return out
    }

    /// A destination inside the shuttle area (`Coverage`, web core/coverage.js): a stop, or within 800 m of a stop a
    /// route serves; true until the schedule loads. Outside it Directions still plans, under `Coverage.text` /
    /// `Coverage.advice`.
    func covered(_ e: Endpoint) -> Bool { Coverage.covered(e.coord, stopId: e.stopId, in: staticData) }

    func placeSubtitle(_ e: Endpoint) -> String {
        if e.isMe { return e.sub ?? "Current location" }
        if let sub = e.sub { return sub }
        if let id = e.stopId { return "Shuttle stop" + (staticData.addresses[id].map { " · " + $0.address } ?? "") }
        return "Place"
    }

    // MARK: Routes to station (web ui/views/pick.js)

    /// Choose the station: only the routes serving it on the list and map ("Routes to <station>"); with
    /// "Only show the chosen station's routes" also a station journey hiding the others. Opens Routes.
    func chooseStation(_ id: String) {
        var rids: [String] = []
        for r in staticData.stopRoutes[id] ?? [] where !rids.contains(r) { rids.append(r) }
        guard !rids.isEmpty else { return }
        let label = staticData.stops[id]?.name ?? "station"
        apply(StatePatch(routeFilter: .some(RouteFilter(ids: rids, label: label))))
        if pickOnly && activeTrip == nil { routeState.journey = stationJourney() }
        pickHighlights = []
        pickMode = nil
        paths[.current] = (paths[.current] ?? []).filter { $0 != .pick }
        paths[.routes] = []
        tab = .routes
        if detent == .peek { detent = .full }       // a tab switch from collapsed expands
        syncMapFocus()
        fit(rids.flatMap { (staticData.shapes[$0] ?? []).flatMap { $0 } })
    }

    /// Journey for the station filter: its routes the user has not hidden (all of them if every one is hidden).
    func stationJourney() -> Journey? {
        guard let f = routeState.routeFilter, !f.ids.isEmpty else { return nil }
        let hiddenByUser = Set(routeState.hiddenRoutes)
        let vis = f.ids.filter { !hiddenByUser.contains($0) }
        return Journey(rids: vis.isEmpty ? f.ids : vis, label: f.label, kind: .station)
    }

    /// Clear "Routes to <station>" (a station journey ends with it).
    func clearRouteFilter() {
        apply(StatePatch(routeFilter: .some(nil)))
        if routeState.journey?.kind == .station { routeState.journey = nil }
    }

    /// "Only show these routes" / "Show all routes" for the station filter.
    func toggleStationJourney() {
        if routeState.journey?.kind == .station { routeState.journey = nil }
        else if activeTrip == nil { routeState.journey = stationJourney() }
    }

    /// "Show all" on the map context bar / journey bar: ends the trip or the station journey (web journey:end).
    func endJourney() {
        guard let j = routeState.journey else { return }
        if j.kind == .plan { endTrip() } else { routeState.journey = nil; apply(StatePatch(routeFilter: .some(nil))) }
    }

    /// A tap on the map that is not a stop or bus tap: on a route line (`line`, MapScreen `lineHit`) it opens that
    /// route as the Routes list does (owner 2026-10-27, web main.js onLineTap), where `lineTapOpens`; else it lowers the
    /// sheet to peek (web onMapTap). Never right after a stop or bus tap.
    func mapTapped(line: String? = nil) {
        let at = Date().timeIntervalSince1970
        Task { @MainActor [weak self] in
            try? await Task.sleep(nanoseconds: 180_000_000)
            // a stop / bus tap delivered just before or after this one: that was not the empty map
            guard let self, self.lastAnnotationTap < at - 0.4 else { return }
            if let rid = line, self.lineTapOpens, self.staticData.routes[rid] != nil, self.page != .route(rid) {
                // the Routes list's tap: the route page, the map framed on the route; tapped on a route page it takes that
                // page's place, so Back returns to the menu under it (owner 2026-11-02, AppModel.showPage)
                self.push(.route(rid))
                return
            }
            if self.detent != .peek { self.detent = .peek }
        }
    }

    /// Does a tap on a route line open it (web core/visibility.js lineTapOpens)? Not in Directions or Routes to station,
    /// and not on Current trip while a trip is in progress: the map shows the trip there and a tap lowers the sheet.
    var lineTapOpens: Bool {
        switch page {
        case .directions?, .pick?: return false
        default: return !(activeTrip != nil && tab == .current && page == nil)
        }
    }

    /// A bus tapped on the map opens its bus menu (owner 2026-11-20, web main.js openBus): its line, where it heads and
    /// when, its next stops, the line's hours, See the whole route (the route page with this bus picked, what a bus tap
    /// did before) and Report and feedback. The map does not move and the sheet keeps its state (owner 2026-10-12); a bus
    /// menu opened from a bus menu takes its place (`showPage`). A bus the feed does not name (no id, no label, or
    /// missing from the last poll while its badge stays) opens its route as before.
    func busTapped(_ rid: String, vehicleId: String? = nil) {
        lastAnnotationTap = Date().timeIntervalSince1970
        guard staticData.routes[rid] != nil else { return }
        guard let key = vehicleId, !key.isEmpty, BusMenu.bus(live, key: key) != nil else {
            selectedBus = nil
            if page != .route(rid) { showPage(.route(rid)); syncMapFocus() }
            return
        }
        if page == .bus(rid, key) { return }
        showPage(.bus(rid, key))
        syncMapFocus()
    }

    /// A stop tapped on the map: picks it in Routes to station or fills the Directions field being edited (web
    /// onStopTap), else opens the stop.
    func stopTapped(_ id: String) {
        lastAnnotationTap = Date().timeIntervalSince1970
        switch page {
        case .pick?: chooseStation(id)
        case .directions?:
            guard let st = staticData.stops[id] else { return }
            let e = Endpoint(label: st.name, coord: st.coord, stopId: id)
            setEndpoint(dirActiveTo ? \DirectionsState.to : \DirectionsState.from, e)
        default: push(.stop(id))
        }
    }

    // MARK: Trip

    /// Start the selected option: only its routes on the map ("Only showing routes for: To X"), Current trip shows
    /// the progress timeline following the planned bus, the map follows the trip (You marker, stop labels), trip
    /// alerts are armed and the Live Activity starts (if enabled). With trip alerts on and notifications never asked
    /// for, this is when iOS asks (the documented flow: at the first armed alert or at Start, never at launch); the
    /// first alerts wait for the answer.
    func startTrip(_ o: TripOption, label: String) {
        if page == .directions && dir.planMode == .timetable { return }   // a plan for later: Start comes with live times
        guard let j = TripJourney.plan(o, to: label) else { return }
        activeTrip = ActiveTrip(option: o, label: label, startedAt: now, journey: j)
        routeState.journey = Journey(rids: j.rids, label: j.label, kind: .plan)
        paths[.current] = []
        tab = .current
        detent = .full       // Start opens Current trip expanded (owner 2026-10-12)
        location.setTripMode(true)
        if notify.trip && notifPermission == .unknown { requestNotifPermission() }   // never in -demo
        mapCamera.follow = true
        mapCamera.followKey = nil
        mapCamera.lastFramed = []
        refreshTrip()
        if notify.liveActivity, let snap = tripFollow?.snapshot(staticData: staticData, now: now) {
            // labeled "Simulated (demo)" only for the Settings switch; `-demo` screenshots look like real use
            liveActivity.start(title: "To \(label)", state: snap, simulated: simulating)
            lastActivityPush = (snap: snap, at: Date().timeIntervalSince1970)
        }
        // the expanded sheet hides the map: show the whole plan under it; the follow camera frames you on the trip
        // once the map shows (MapScreen)
        if mapCamera.visibleRect.height < Self.followMinVisibleH { fit(planPoints(o), keepFollow: true) }
    }

    func endTrip() {
        if let snap = tripFollow?.snapshot(staticData: staticData, now: now) { liveActivity.end(final: snap) } else { liveActivity.end() }
        activeTrip = nil
        tripFollow = nil
        tripYou = nil
        lastActivityPush = nil
        mapCamera.follow = false
        mapCamera.followKey = nil
        if routeState.journey?.kind == .plan { routeState.journey = nil }
        location.setTripMode(false)
    }

    /// ONE evaluation of the started trip for `now`: the timeline (`tripFollow`), the map (`tripYou`), the Live
    /// Activity and the trip alerts all read this value, so they never disagree on a stop count.
    func refreshTrip(forceActivity: Bool = false) {
        guard let trip = activeTrip else { return }
        let t = now
        // the followed bus is named as on its map badge ("Bus 2"), from the same numbers the map draws (Kit BusNumbers)
        let p = TripFollow.compute(trip.journey, staticData: staticData, live: liveState, user: user, now: t, numbers: busNumbers)
        if tripFollow != p { tripFollow = p }
        tripFollowNow = t
        let y = TripYou.compute(p, user: user, accuracy: userAccuracy, staticData: staticData, dest: trip.dest)
        if tripYou != y { tripYou = y }
        if let snap = p?.snapshot(staticData: staticData, now: t) { pushLiveActivity(snap, force: forceActivity) }
        checkTripAlerts(p, now: t)
    }

    /// The Live Activity refresh interval when nothing visible changed (it marks itself stale 120 s after the
    /// last update, so this keeps it fresh while the app runs).
    static let activityRefreshS = 60.0

    /// Send `snap` to the Live Activity only when what it shows changed (asOf ignored, countdown targets within
    /// 20 s and the same clock minute count as equal), the arrival entered its last minute ("Now") since the last
    /// update, or the last update is `activityRefreshS` old. ActivityKit updates cost battery and the system budgets
    /// them; on iOS 18 the whole minutes count down on their own in between.
    func pushLiveActivity(_ snap: LiveTripSnapshot, force: Bool = false) {
        guard liveActivity.isRunning else { return }
        let t = Date().timeIntervalSince1970
        if !force, let last = lastActivityPush, last.snap.sameContent(as: snap), t - last.at < Self.activityRefreshS,
           last.snap.isDue(now: last.at) == snap.isDue(now: t) { return }
        liveActivity.update(snap)
        lastActivityPush = (snap: snap, at: t)
    }

    /// Going to the background: one fresh update so the Lock Screen starts from current numbers (its stale
    /// mark then appears 120 s later if no push server takes over).
    func flushLiveActivity() {
        guard activeTrip != nil else { return }
        now = Date().timeIntervalSince1970
        refreshTrip(forceActivity: true)
    }

    // MARK: Demo

    func seedDemo() {
        var s = routeState
        s.customRoutes = DemoConfig.customRoutes(staticData)
        // -noloc shows the state with nothing to go on: no location and no favorite stop
        s.favStops = config.noLocation ? [] : DemoConfig.favoriteStops.filter { staticData.stops[$0] != nil }
        routeState = s
        notify.stopId = DemoConfig.favoriteStops.first
    }

    var demoDestination: Endpoint {
        let hit = places?.search(DemoConfig.destinationLabel).first { abs($0.lat - DemoConfig.destination.lat) < 0.002 }
        return Endpoint(label: hit?.label ?? DemoConfig.destinationLabel, coord: hit?.coord ?? DemoConfig.destination, sub: hit?.sub)
    }

    /// Open the screen named by `-screen` (simulator screenshots).
    func applyLaunchScreen() {
        Task { @MainActor in
            await pollOnce()
            switch config.screen ?? "current" {
            case "trip":
                _ = await openDirections(to: demoDestination)?.value
                if let o = dir.result?.options.first(where: { !$0.busLegs.isEmpty }) { startTrip(o, label: demoDestination.label) }
            case "routes": select(.routes)
            case "route": select(.routes); push(.route(staticData.routes[DemoConfig.routeForDetail] != nil ? DemoConfig.routeForDetail : staticData.routeIds.first ?? ""))
            case "schedule":   // the 53rd Street Express page at its Schedule card (CI gallery; RouteDetailView scrolls there)
                select(.routes); push(.route(staticData.routes[DemoConfig.routeForSchedule] != nil ? DemoConfig.routeForSchedule : DemoConfig.routeForDetail))
            case "myroutes": select(.myroutes); apply(Custom.applyCustom(routeState, "demo-commute"))
            case "directions": _ = await openDirections(to: demoDestination)?.value
            case "stop": push(.stop(DemoConfig.stopForDetail))
            case "bus":   // the bus menu of a bus on the route detail's line (CI gallery)
                let b = buses.first { $0.trip.routeId == DemoConfig.routeForDetail } ?? buses.first
                if let b, let rid = b.trip.routeId { busTapped(rid, vehicleId: BusNumbers.key(b)) }
            case "settings": showSettings = true
            case "feedback": showFeedback = true   // the map feedback button's sheet (with -feedback, CI gallery)
            case "liveactivity", "livestates", "livestatesend":   // livestates: every arrival state of the card (CI only)
                _ = await openDirections(to: demoDestination)?.value
                if let o = dir.result?.options.first(where: { !$0.busLegs.isEmpty }) { startTrip(o, label: demoDestination.label) }
                showLiveActivityPreview = true
            case "tripstop":   // UI test: a stop opened during a started trip (its Directions must end the trip)
                _ = await openDirections(to: demoDestination)?.value
                if let o = dir.result?.options.first(where: { !$0.busLegs.isEmpty }) { startTrip(o, label: demoDestination.label) }
                push(.stop(DemoConfig.stopForDetail))
            case "about": select(.myroutes); push(.about)
            case "alerts": push(.alerts)
            case "custom": select(.myroutes); apply(Custom.applyCustom(routeState, "demo-commute")); push(.customRoute("demo-commute"))
            case "editor": select(.myroutes); push(.editCustom("demo-commute"))
            case "order": select(.routes); editingOrder = true
            case "settingsdemo":   // the switch as a rider turns it on (status pill "Simulated buses"); Settings opens at it
                simulating = true
                refreshStatus()
                openSimulatedSetting()
            case "pick": pickMode = .loc; push(.pick)
            case "near": locate()   // "Show my location": the map closer in (CI map-label shots)
            case "search":
                openDirections()
                demoQuery = "regnstien"
            default: break
            }
            // screenshots and UI tests open a screen expanded; -detent peek collapses it (the old "half" = expanded)
            if let d = config.detent { detent = d == "peek" ? .peek : .full } else if config.screen != nil { detent = .full }
            if config.tour { await runTour() }
        }
    }

    /// Automatic walk-through for the simulator recording (~25 s).
    func runTour() async {
        func pause(_ s: Double) async { try? await Task.sleep(nanoseconds: UInt64(s * 1_000_000_000)) }
        await pause(2.5)
        _ = await openDirections(to: demoDestination)?.value
        await pause(3)
        if dir.result?.options.count ?? 0 > 1 { dir.selected = 1; await pause(1.5); dir.selected = 0; await pause(1) }
        if let o = dir.result?.options.first(where: { !$0.busLegs.isEmpty }) { startTrip(o, label: demoDestination.label) }
        await pause(3)
        detent = .full
        await pause(3)
        detent = .peek
        select(.routes)
        await pause(2.5)
        push(.route(DemoConfig.routeForDetail))
        await pause(3)
        select(.myroutes)
        await pause(2.5)
        push(.alerts)
        await pause(2)
        showSettings = true
        await pause(3)
        showSettings = false
        select(.current)
        await pause(3)
    }
}
