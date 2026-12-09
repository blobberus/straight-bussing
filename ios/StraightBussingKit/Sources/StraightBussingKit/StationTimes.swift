import Foundation

/// A time at every station (owner 2026-11-20: "Shouldn't each station have a predicted arrival time when viewing it?"):
/// a port of web/js/core/eta.js (the same rules, numbers and words; StationTimesNetworkTests replays web/tests/core-eta.js
/// on its fixture, eta-fixtures.js).
///
/// Passio's tripUpdates give most stops a FILLER time: the previous listed stop's time + 2 s (sometimes 3), so a route
/// page showed "10 min" at 14 stops of 53rd Street Express in a row (live feed Fri Nov 20 12:37 PM; 55% of the rows
/// since Oct 28, DC-031). A filler time is not a forecast: the screens that show a time skip it (Arrivals, Planner,
/// Notify, TripFollow) and estimate it instead; the checks that only ask "does this trip go on" (Operating, Idle) still
/// count it.
public enum StationTimes {
    /// A stop time 0 to `fillerS` seconds after the previous listed stop's time in one trip update is filler.
    public static let fillerS = 3.0

    // Estimate tuning, in ONE place (web EST_MAX_MIN, EST_RIDE_SCALE, EST_EARLY_S; RouteKnower E33: dc-filler fits them on
    // predictions.csv so that the late rate is no worse than Passio's filler at every lead; until then these values).
    /// The farthest ahead an est. time is shown in minutes; past it the station says how many stops away the bus is, not
    /// live (2026-11-20: estimates 15 to 30 min ahead came late about 15% of the time, filler 1 to 8%).
    public static let estMaxMin = 10
    /// The timetable's ride times between stops are multiplied by this.
    public static let estRideScale = 1.0
    /// An estimate is moved this many seconds earlier (never before now or the stop before).
    public static let estEarlyS = 0.0

    /// A bus's own live time at a stop up to this many seconds after its estimate there is the same visit, not its next lap
    /// (a lap takes longer): `stationTimes` keeps Passio's time and adds no estimate (web SAME_VISIT_S, 2026-11-30: Passio
    /// files a bus's time at its next stop under its next trip, so busTimes estimated that stop and the stop page listed
    /// the bus twice, "~1 min est." and "Now").
    public static let sameVisitS = 180.0

    /// Per-line rule (lead decision 2026-11-30, rider safety first; RouteKnower E34b, web core/eta.js EST_LINE_SCALE, the same
    /// table): only the lines listed here show an estimate in minutes, with this ride scale (in place of `estRideScale`):
    /// on their filler rows the estimate came too late no more often than Passio's filler at every goal lead. Every other
    /// line, and any line not listed, shows its estimates as the stops-away words with "Not live" at every lead (its
    /// estimates are anchored to Passio's own late head times and came too late more often than the filler at any scale).
    /// Passio's real times are unchanged.
    public static let estLineScale: [String: Double] = [
        "4346": 1,     // 53rd Street Express
        "1078": 1,     // Central
        "5703": 1,     // Midway Metra
        "5704": 0.7,   // Downtown Campus Connector (scale 1 came too late 83% of the time at 5 min)
    ]
    /// Tests: another per-line table in place of `estLineScale` (nil: it; web _setLineScale).
    nonisolated(unsafe) static var lineScaleOverride: [String: Double]? = nil
    static var lineScale: [String: Double] { lineScaleOverride ?? estLineScale }

    /// Does this line show its estimates in minutes (`estLineScale` lists it)?
    public static func estMinutes(_ rid: String?) -> Bool {
        guard let rid, !rid.isEmpty else { return false }
        return lineScale[rid] != nil
    }

    /// The ride scale of a line's estimates: its `estLineScale` entry, else `estRideScale` (no minutes shown then).
    public static func lineRideScale(_ rid: String?) -> Double {
        guard let rid, let x = lineScale[rid] else { return estRideScale }
        return x
    }

    /// Is a station time an estimate shown without minutes (the stops-away words with "Not live"): more than `estMaxMin`
    /// ahead, or on a line without minutes (`estLineScale`). Without a line (`rid` nil) it goes by `estMaxMin` alone.
    public static func estFar(kind: Kind, t: Double, rid: String?, now: Double) -> Bool {
        guard kind == .est else { return false }
        return TimeFmt.minsUntil(t, from: now) > estMaxMin || (rid != nil && !estMinutes(rid))
    }

    /// Marks Passio's filler times (`StopTimeUpdate.filler`, web markFiller): walking the stop times in listed order, an
    /// entry whose time (arrival, else departure) is at least 0 and at most `fillerS` seconds after the previous listed
    /// entry that has a time is filler. The first entry of a run (its head) stays a live time; an entry without a time
    /// is never filler and does not break a run. Idempotent: the flags come from the times alone.
    public static func markFiller(_ tu: TripUpdate) -> TripUpdate {
        var out = tu
        var prev: Double? = nil
        for i in out.stopTimeUpdates.indices {
            let t = out.stopTimeUpdates[i].time
            guard t != 0 else { out.stopTimeUpdates[i].filler = false; continue }
            let d = prev.map { t - $0 }
            out.stopTimeUpdates[i].filler = d.map { $0 >= 0 && $0 <= fillerS } ?? false
            prev = t
        }
        return out
    }

    /// `markFiller` on every trip update.
    public static func markFiller(_ trips: [TripUpdate]) -> [TripUpdate] { trips.map(markFiller) }

    /// Plain words of the kinds of time (web ETA_WORDS): a live time is shown as it is ("3 min"); an estimate "~5 min" +
    /// "est." (VoiceOver "in about 5 min, estimated"); past `estMaxMin` "3 stops away" + "Not live"; a timetable time
    /// "1:15 PM" + "Scheduled" (VoiceOver "scheduled 1:15 PM, not live").
    public enum Words {
        public static let est = "est."
        public static let sched = "Scheduled"
        public static let estSay = "estimated"
        public static let schedSay = "scheduled, not live"
        public static let notLive = "Not live"
        public static let notLiveSay = "not live"
    }

    /// How far a bus is from a station, in stops (web awayWords): 0 = it is heading there ("Heading here"), "1 stop
    /// away", "3 stops away".
    public static func awayWords(_ away: Int) -> (text: String, say: String) {
        let n = max(0, away)
        if n == 0 { return ("Heading here", "a bus is heading here") }
        let s = "\(n) stop\(n == 1 ? "" : "s") away"
        return (s, s)
    }

    /// The route page's footer sentences, one per kind shown (web ETA_NOTES).
    public enum Notes {
        public static let live = "Unmarked times are live predictions. Bus positions are approximate."
        public static let est = "est. = estimated from where the bus is and the timetable's travel times."
        public static let sched = "Scheduled = the timetable, not live."
    }

    /// The three kinds of station time.
    public enum Kind: String, Sendable {
        /// A real Passio time of that bus (not filler).
        case live
        /// Estimated from where a bus of the route is now and the timetable's travel times between stops, scaled to that
        /// bus's own live times where it has them.
        case est
        /// The next timetable time at the stop (no bus of the route can give one).
        case sched
    }

    /// One of a bus's next stops (web busTimes rows).
    public struct BusTime: Hashable, Sendable {
        public var stopId: String
        /// Index in the route's stop order (`Notify.routeOrder`: a loop's repeated last stop dropped).
        public var idx: Int
        public var t: Double
        public var kind: Kind
        /// Stops the bus passes before it (0 = its next stop).
        public var away: Int
        public init(stopId: String, idx: Int, t: Double, kind: Kind, away: Int = 0) {
            self.stopId = stopId; self.idx = idx; self.t = t; self.kind = kind; self.away = away
        }
    }

    /// A time at a station (web stationTimes rows): a live arrival, or a bus's estimate there.
    public struct StationTime: Hashable, Sendable {
        public var rid: String
        public var t: Double
        public var kind: Kind
        /// Vehicle label, if any.
        public var bus: String?
        public var vehicleId: String?
        public var tripId: String?
        /// An estimate's stops before this station (nil on a live row).
        public var away: Int?
        public init(rid: String, t: Double, kind: Kind, bus: String? = nil, vehicleId: String? = nil, tripId: String? = nil, away: Int? = nil) {
            self.rid = rid; self.t = t; self.kind = kind; self.bus = bus; self.vehicleId = vehicleId; self.tripId = tripId; self.away = away
        }
        /// A live arrival as a station row (kind `.live`).
        public init(_ a: Arrival) { self.init(rid: a.rid, t: a.t, kind: .live, bus: a.bus, vehicleId: a.vehicleId, tripId: a.tripId) }
        /// The same row as an `Arrival` (bus numbers, rows that take one).
        public var arrival: Arrival { Arrival(rid: rid, t: t, bus: bus, tripId: tripId, vehicleId: vehicleId) }
    }

    /// Riding minutes between two stops of a route: (route id, from stop id, to stop id) -> minutes, nil = unknown.
    public typealias Ride = (String, String, String) -> Double?

    /// The default ride (web defaultRide): the scheduled minutes on segments.json (`SchedulePredictor`, the source
    /// `TripFollow.stopTimes` uses on the Current trip timeline).
    public static func scheduleRide(_ S: StaticData, when: Double) -> Ride {
        let p = SchedulePredictor(segments: S.segments, routeStops: S.routeStops)
        return { rid, a, b in p.rideMinutes(rid: rid, from: a, to: b, when: when).min }
    }

    /// This bus's trip updates on its route: every one naming its vehicle (Passio splits a bus over its current and
    /// next trip), else the one update of its trip id when that names no vehicle (never another bus's times).
    static func busUpdates(_ trips: [TripUpdate], _ bus: VehiclePosition, _ rid: String) -> [TripUpdate] {
        let vid = bus.vehicle.id, tid = bus.trip.tripId
        func offRoute(_ t: TripUpdate) -> Bool { t.trip.routeId != nil && t.trip.routeId != rid }
        let mine = vid == nil ? [] : trips.filter { $0.vehicle.id != nil && $0.vehicle.id == vid && !offRoute($0) }
        if !mine.isEmpty { return mine }
        let byTrip = tid == nil ? [] : trips.filter { $0.trip.tripId != nil && $0.trip.tripId == tid && !offRoute($0) }
        return byTrip.count == 1 && byTrip[0].vehicle.id == nil ? byTrip : []
    }

    /// Is this bus shown without its times (`Seen`: transitioning to a new line, `Seen.transitionTimes` off)?
    static func timesOff(_ L: LiveState, _ bus: VehiclePosition) -> Bool {
        !Seen.transitionTimes && L.transitioning.contains(bus.vehicle.id ?? "")
    }

    /// busTimes and the live entries it found behind the bus (stationTimes drops their arrival rows).
    struct Info { var out: [BusTime]; var behind: [(stopId: String, t: Double)] }

    /// This bus's next stops in travel order from the stop it is heading to, one lap (a loop wraps; its repeated last
    /// stop is dropped), each with a time (web busTimes): its own live Passio time where it has one, else an estimate
    /// (`TripFollow.stopTimes`: scaled between where the bus is now and its live times, else the ride from the last one;
    /// `estRideScale`, `estEarlyS`). A live time is never: filler; a stop of its current trip it already passed (a stop
    /// sequence below the bus's current one: Passio keeps the trip's first stop with a time while the bus is mid-trip, and
    /// that time was no anchor, 2026-11-20, E33); a stop of its next trip before its current trip's loop end; out of order
    /// (the largest set in both travel and time order is kept, `TripFollow.matchTimes`). Never before now or the stop
    /// before. Estimates past its last live time stop once the route is not scheduled at that time (the bus leaves
    /// service). [] for a bus off its route's stop list or shown without its times (transitioning).
    public static func busTimes(_ S: StaticData, _ L: LiveState, bus: VehiclePosition, now: Double, ride: Ride? = nil) -> [BusTime] {
        info(S, L, bus: bus, now: now, ride: ride ?? scheduleRide(S, when: now)).out
    }

    static func info(_ S: StaticData, _ L: LiveState, bus: VehiclePosition, now: Double, ride ride0: @escaping Ride) -> Info {
        let none = Info(out: [], behind: [])
        guard let rid = bus.trip.routeId, !timesOff(L, bus) else { return none }
        let (order, loop) = Notify.routeOrder(S.routeStops[rid])
        let n = order.count
        guard n > 0 else { return none }
        let scale = lineRideScale(rid)   // the per-line rule (estLineScale)
        func ride(_ a: String?, _ b: String?) -> Double? {
            guard let a, let b, let x = ride0(rid, a, b), x.isFinite else { return nil }
            return x * scale
        }
        let list = busUpdates(L.trips, bus, rid), tid = bus.trip.tripId
        func same(_ x: String?) -> Bool { x != nil && tid != nil && x == tid }
        let hasCur = list.contains { same($0.trip.tripId) }
        struct Up { var id: String; var t: Double; var seq: Int?; var own: Bool; var cur: Bool }
        var all: [Up] = []
        for tu in list {
            let own = same(tu.trip.tripId)
            for u in tu.stopTimeUpdates where !u.filler {
                guard let id = u.stopId else { continue }
                let t = u.time
                if t != 0 && t > now - 30 { all.append(Up(id: id, t: t, seq: u.stopSequence, own: own, cur: !hasCur || own)) }
            }
        }
        var next: String? = bus.stopId.flatMap { order.contains($0) ? $0 : nil }
        if next == nil { next = all.stableSorted { $0.t < $1.t }.first { order.contains($0.id) }?.id }
        guard let nx = next, let i0 = order.firstIndex(of: nx) else { return none }
        // behind the bus on its current trip: a stop sequence below its current one (without one: the trip's first stop
        // while the bus is not heading there)
        let s0 = bus.currentStopSequence.flatMap { $0 > 0 ? $0 : nil }
        func behindBus(_ u: Up) -> Bool {
            guard u.own, let seq = u.seq else { return false }
            if let s0 { return seq < s0 }
            return seq == 1 && u.id != nx
        }
        let behind = all.filter(behindBus), ups = all.filter { !behindBus($0) }
        let idxs = (0..<(loop ? n : n - i0)).map { loop ? (i0 + $0) % n : i0 + $0 }
        let ids = idxs.map { order[$0] }
        // where the bus is between the stop before and its next stop
        let pk = i0 > 0 ? i0 - 1 : loop ? n - 1 : -1
        let prevId: String? = pk >= 0 ? order[pk] : nil
        let here = bus.coord, ns = S.stops[nx], ps = prevId.flatMap { S.stops[$0] }
        var frac = 0.5, at = false
        if here.isValid, let ns, ns.coord.isValid {
            let dn = Geo.hav(here, ns.coord)
            at = dn <= TripFollow.atStopM
            if let ps, ps.coord.isValid {
                let dp = Geo.hav(ps.coord, here)
                if dp + dn > 0 { frac = min(0.9, max(0.1, dp / (dp + dn))) }
            }
        }
        // the timetable's minutes from the bus to each stop: when two of its times disagree, the one closer to it is believed
        var sched: [Double] = []
        var c = at ? 0 : (ride(prevId, nx) ?? .nan) * (1 - frac)
        for k in ids.indices {
            if k > 0 { c += ride(ids[k - 1], ids[k]) ?? .nan }
            sched.append(c)
        }
        // Passio's trips start at the loop's first stop, so the bus's current trip times the stops up to it and its next trip
        // only the stops from there on (else the next lap's time at a stop just ahead would pass for this lap's); heading to
        // that stop itself, either may be current
        let split = loop ? (n - i0) % n : ids.count
        let live = TripFollow.matchTimes(ids, ups.map { TripFollow.Entry(id: $0.id, t: $0.t, cur: $0.cur) },
                                         may: { k, u in split == 0 || (u.cur ? k <= split : k >= split) },
                                         cost: { k, u in sched[k].isFinite ? abs(log((u.t - now + 60) / (sched[k] * 60 + 60))) : 0 })
        var leg = TripFollow.BusStep(rid: rid, boardId: ids[0], boardName: "", alightId: ids[ids.count - 1], alightName: "",
                                     planTripId: nil, source: nil)
        leg.stops = ids.indices.map { TripFollow.StopRow(id: ids[$0], name: "", role: .ride, state: .upcoming, eta: live[$0]) }
        leg.boardIdx = 0
        leg.alightIdx = ids.count - 1
        leg.vehicle = TripFollow.Vehicle(id: bus.vehicle.id, label: bus.vehicle.label ?? bus.vehicle.id ?? "", tripId: bus.trip.tripId,
                                         how: .next, idx: 0, behind: 0, beyond: 0, frac: frac, at: at, pos: 0, nextId: nx, nextName: "",
                                         prevId: prevId, prevName: nil, lat: nil, lon: nil, seen: bus.timestamp, stale: false)
        let times = TripFollow.stopTimes(leg, now: now, ride: { a, b in ride(a, b) })
        let lastLive = live.lastIndex { $0 != nil } ?? -1
        var out: [BusTime] = []
        for k in ids.indices {
            guard k < times.count, let x = times[k], x.t.isFinite else { continue }
            if x.est && k > lastLive && Schedule.isListedNow(S.service, rid, x.t) == false { break }   // the bus leaves service (Passio's listed hours)
            let prev = out.last?.t ?? now
            out.append(BusTime(stopId: ids[k], idx: idxs[k], t: x.est ? max(now, prev, x.t - estEarlyS) : x.t, kind: x.est ? .est : .live, away: k))
        }
        return Info(out: out, behind: behind.map { (stopId: $0.id, t: $0.t) })
    }

    /// `busTimes` of every bus in `L.buses`, in the same order: compute it once per poll / clock tick and hand it to
    /// `stationTimes(laps:)` for every stop of a page (the web memoizes busTimes per bus).
    public struct Laps: Sendable {
        var infos: [Info]
        public var count: Int { infos.count }
        /// The bus at `i` in `L.buses`.
        public subscript(_ i: Int) -> [BusTime] { infos[i].out }
    }

    public static func laps(_ S: StaticData, _ L: LiveState, now: Double, ride: Ride? = nil) -> Laps {
        let r = ride ?? scheduleRide(S, when: now)
        return Laps(infos: L.buses.map { info(S, L, bus: $0, now: now, ride: r) })
    }

    /// Times at a station, sorted by time (web stationTimes): the real live rows (`Arrivals.arrivalsFor`, filler
    /// skipped) plus, for each operating bus of a route serving it, its estimate there (`busTimes`, with `away`) when that
    /// bus has no live row at the stop. A bus's live row at a stop it already passed (behind its current stop sequence)
    /// is dropped; one its own travel order contradicts (earlier than busTimes puts it) gives way to busTimes's time; a
    /// live row up to `sameVisitS` after busTimes's time is the same visit (kept, no estimate added); a later live row of
    /// the same bus (its next lap) stays. A transitioning bus shown without its times gives none.
    /// - Parameters:
    ///   - routeId: only this route (`hidden` is ignored then); `hidden`: route ids to leave out
    ///   - laps: `laps(S, L, now:)` for the same state and time (computed here when nil)
    public static func stationTimes(_ S: StaticData, _ L: LiveState, stopId: String, routeId: String? = nil, hidden: Set<String> = [],
                                    now: Double, ride: Ride? = nil, laps: Laps? = nil) -> [StationTime] {
        let live = Arrivals.arrivalsFor(trips: L.trips, stopId: stopId, routeId: routeId, hidden: Array(hidden), now: now)
        var keep = [Bool](repeating: true, count: live.count)
        var extra: [StationTime] = []
        let r = ride ?? scheduleRide(S, when: now)
        for (bi, b) in L.buses.enumerated() {
            guard let rid = b.trip.routeId else { continue }
            if let routeId { if rid != routeId { continue } } else if hidden.contains(rid) { continue }
            guard (S.routeStops[rid] ?? []).contains(stopId) else { continue }
            let vid = b.vehicle.id, tid = b.trip.tripId
            let mine = live.indices.filter { i in
                let a = live[i]
                guard a.rid == rid else { return false }
                return a.vehicleId != nil ? a.vehicleId == vid : vid == nil && a.tripId != nil && a.tripId == tid
            }
            if timesOff(L, b) { for i in mine { keep[i] = false }; continue }
            let inf = laps.flatMap { bi < $0.infos.count ? $0.infos[bi] : nil } ?? info(S, L, bus: b, now: now, ride: r)
            for i in mine where inf.behind.contains(where: { $0.stopId == stopId && abs($0.t - live[i].t) <= 1 }) { keep[i] = false }   // a stop it passed
            guard let bt = inf.out.first(where: { $0.stopId == stopId }) else { continue }
            var kept = false
            for i in mine {
                if live[i].t < bt.t - 1 { keep[i] = false }   // out of its own travel order
                else if live[i].t - bt.t <= sameVisitS { kept = true }   // the same visit: Passio's own time, no estimate beside it
            }
            if !kept { extra.append(StationTime(rid: rid, t: bt.t, kind: bt.kind, bus: b.vehicle.label, vehicleId: vid, tripId: tid, away: bt.away)) }
        }
        let rows = live.indices.filter { keep[$0] }.map { StationTime(live[$0]) } + extra
        return rows.stableSorted { a, b in
            if a.t != b.t { return a.t < b.t }
            if a.kind != b.kind { return a.kind == .live }
            return a.rid < b.rid
        }
    }

    /// The time a route page shows at one station (web ui/views/route.js stationTime). A picked bus: its own for one lap
    /// (`own` = its `busTimes`: live, else est.), past its lap its own later live time (its next trip), else nil (never
    /// another bus's or the timetable's). Else the route's next (`stationTimes`: a live Passio time, filler never; else the
    /// est. of a bus of the route); none and `sched` (the route is scheduled now): the timetable's next time there (kind
    /// `.sched`; nil without a timetable).
    public static func stationTime(_ S: StaticData, _ L: LiveState, rid: String, stopId: String, now: Double,
                                   picked: VehiclePosition? = nil, own: [BusTime]? = nil, sched: Bool = false,
                                   ride: Ride? = nil, laps: Laps? = nil, instances: [Timetable.Instance]? = nil) -> StationTime? {
        if let picked {
            if let mine = (own ?? busTimes(S, L, bus: picked, now: now, ride: ride)).first(where: { $0.stopId == stopId }) {
                return StationTime(rid: rid, t: mine.t, kind: mine.kind, bus: picked.vehicle.label, vehicleId: picked.vehicle.id,
                                   tripId: picked.trip.tripId, away: mine.away)
            }
            let k = BusNumbers.key(picked)
            return stationTimes(S, L, stopId: stopId, routeId: rid, now: now, ride: ride, laps: laps)
                .first { $0.kind == .live && k != nil && $0.vehicleId == k }
        }
        if let row = stationTimes(S, L, stopId: stopId, routeId: rid, now: now, ride: ride, laps: laps).first { return row }
        guard sched, let t = scheduledAt(S.timetable, rid: rid, stopId: stopId, now: now, instances: instances) else { return nil }
        return StationTime(rid: rid, t: t, kind: .sched)
    }

    /// The route's scheduled trips around now for `scheduledAt` (compute once per route and minute).
    public static func scheduledInstances(_ tt: TimetableData?, rid: String, now: Double) -> [Timetable.Instance] {
        guard let tt, tt.routes[rid] != nil, now.isFinite else { return [] }
        return Timetable.instancesBetween(tt, now - 60, now + Timetable.aheadS, rids: [rid])
    }

    /// The next timetable time at a stop on a route within the next `Timetable.aheadS` (4 h) (web scheduledAt); nil when
    /// the timetable is not loaded or lists none. The screens show it only while the route is scheduled now and no bus
    /// can give a time there (a closed route keeps its own wording). `instances`: `scheduledInstances` for the same
    /// route and time (computed here when nil).
    public static func scheduledAt(_ tt: TimetableData?, rid: String, stopId: String, now: Double,
                                   instances: [Timetable.Instance]? = nil) -> Double? {
        let inst = instances ?? scheduledInstances(tt, rid: rid, now: now)
        var best: Double? = nil
        for i in inst {
            if let t = Timetable.instAt(i, stopId, after: now - 1), t <= now + Timetable.aheadS, best == nil || t < best! { best = t }
        }
        return best
    }

    /// What a station time shows and says (web timeWords).
    public struct Shown: Hashable, Sendable {
        /// "3 min", "Now", "~5 min", "3 stops away", "1:15 PM".
        public var text: String
        /// "" (live), "est.", "Not live", "Scheduled".
        public var tag: String
        /// VoiceOver: "in 3 min", "now", "in about 5 min, estimated", "3 stops away, not live", "scheduled 1:15 PM, not live".
        public var say: String
        /// A live "Now" (the live color).
        public var now: Bool
        /// An estimate without minutes (past `estMaxMin`, or a line without minutes: `estFar`): stops away.
        public var far: Bool = false
    }

    /// live: "3 min" / "Now" (stale feed: "~3 min"), no tag; est: "~5 min" (at least 1) + "est.", more than `estMaxMin`
    /// minutes ahead or on a line without minutes (`rid` not in `estLineScale`, `estFar`) no minutes at all: "3 stops
    /// away" + "Not live" (nil without `away`); sched: "1:15 PM" + "Scheduled".
    public static func words(t: Double, kind: Kind, now: Double, stale: Bool = false, away: Int? = nil, rid: String? = nil,
                             locale: Locale = .current) -> Shown? {
        guard t.isFinite else { return nil }
        switch kind {
        case .sched:
            let c = TimeFmt.clock(t, locale: locale)
            return Shown(text: c, tag: Words.sched, say: "\(Words.sched.lowercased()) \(c), not live", now: false)
        case .est:
            let m = TimeFmt.minsUntil(t, from: now)
            if estFar(kind: kind, t: t, rid: rid, now: now) {
                guard let away else { return nil }
                let w = awayWords(away)
                return Shown(text: w.text, tag: Words.notLive, say: "\(w.say), \(Words.notLiveSay)", now: false, far: true)
            }
            let e = max(1, m)
            return Shown(text: "~\(e) min", tag: Words.est, say: "in about \(e) min, \(Words.estSay)", now: false)
        case .live:
            let m = TimeFmt.minsUntil(t, from: now)
            if m < 1 { return Shown(text: "Now", tag: "", say: "now", now: true) }
            return Shown(text: "\(stale ? "~" : "")\(m) min", tag: "", say: "in \(stale ? "about " : "")\(m) min", now: false)
        }
    }

    /// A station's list of times (web stationList; the stop page, Current trip, My Routes, 2026-11-30): an estimate past
    /// `estMaxMin` ("3 stops away", "Not live") stays only for a route with no sooner time in the list, so a line with
    /// four buses shows its next bus and at most one "stops away" row, never four. Order kept; other rows untouched.
    public static func list(_ rows: [StationTime], now: Double) -> [StationTime] {
        var seen = Set<String>(), out: [StationTime] = []
        for r in rows {
            let far = estFar(kind: r.kind, t: r.t, rid: r.rid, now: now)
            if far && seen.contains(r.rid) { continue }
            seen.insert(r.rid)
            out.append(r)
        }
        return out
    }

    /// Why a line that runs or is scheduled now has no time at a stop (web stop.js STOP_NO_TIME, the same words).
    public enum NoTime {
        public static let running = "Running, no time here yet"
        public static let scheduled = "Scheduled now, no live location"
    }

    /// One row of the stop page: a time, or a line that runs or is scheduled now with no time here and why (`NoTime`).
    public enum StopRow: Hashable, Sendable {
        case time(StationTime)
        case noTime(rid: String, status: String)
        public var rid: String { switch self { case .time(let r): return r.rid; case .noTime(let rid, _): return rid } }
        public var time: StationTime? { if case .time(let r) = self { return r }; return nil }
    }

    /// The stop page's rows (web stop.js stopRows, owner 2026-11-30: "Stations and clicking on them should show the next
    /// arrival time and which bus on the line"). Every visible line serving the stop gets its next time: its first
    /// `stationTimes` row (a live Passio time, never filler; else the est. of a bus of the line, in minutes or the
    /// stops-away words by the per-line rule), else, while the line is scheduled now, the timetable's next time there
    /// (kind `.sched`). Later buses (`list`: an estimate without minutes only for a line with no sooner time) fill the list
    /// by time up to `max`; every line's first row always stays. A line that runs (`running(rid)` > 0) or is scheduled now
    /// with no time here gets a `.noTime` row after the timed ones; a line neither running nor scheduled now is left out.
    public static func stopRows(_ S: StaticData, _ L: LiveState, stopId: String, hidden: Set<String> = [], now: Double,
                                running: (String) -> Int, ride: Ride? = nil, laps: Laps? = nil, max maxN: Int = 10) -> [StopRow] {
        let all = stationTimes(S, L, stopId: stopId, hidden: hidden, now: now, ride: ride, laps: laps)
        var timed: [StationTime] = [], none: [StopRow] = [], seen = Set<String>()
        for rid in S.stopRoutes[stopId] ?? [] where seen.insert(rid).inserted {
            if hidden.contains(rid) { continue }
            if let row = all.first(where: { $0.rid == rid }) { timed.append(row); continue }
            let on = Schedule.isScheduledNow(S.service, rid, now) == true
            if on, let t = scheduledAt(S.timetable, rid: rid, stopId: stopId, now: now) {
                timed.append(StationTime(rid: rid, t: t, kind: .sched))
            } else if running(rid) > 0 {
                none.append(.noTime(rid: rid, status: NoTime.running))
            } else if on {
                none.append(.noTime(rid: rid, status: NoTime.scheduled))
            }
        }
        let more = list(all, now: now).filter { r in !timed.contains(r) && !hidden.contains(r.rid) }   // later buses
        let rows = timed + more.prefix(Swift.max(0, maxN - timed.count - none.count))
        let sorted = rows.enumerated().sorted { a, b in a.element.t != b.element.t ? a.element.t < b.element.t : a.offset < b.offset }.map(\.element)
        return sorted.map { StopRow.time($0) } + none
    }

    /// The kind of a station time in words, for a row's second line (web kindTag): "" (live: the row shows its Live
    /// label), "est.", "Not live" (an estimate past `estMaxMin`), "Scheduled".
    public static func kindTag(_ row: StationTime, now: Double) -> String {
        guard row.kind != .live else { return "" }
        return words(row, now: now)?.tag ?? Words.est
    }

    /// A station time for VoiceOver as an arrival row says it (web stationWhen): "arrives in 4 minutes" / "arriving now"
    /// (live), "arrives in about 5 minutes, estimated", "3 stops away, not live", "a bus is heading here, not live",
    /// "scheduled 6:01 PM, not live".
    public static func when(_ row: StationTime, now: Double, locale: Locale = .current) -> String {
        let w = row.kind == .live ? nil : words(row, now: now, locale: locale)
        if row.kind == .sched, let w { return w.say }
        if row.kind == .est, let w {
            if w.far { return (row.away ?? 0) > 0 ? w.say : "a bus is heading here, \(Words.notLiveSay)" }
            let m = max(1, TimeFmt.minsUntil(row.t, from: now))
            return "arrives in about \(m) minute\(m == 1 ? "" : "s"), \(Words.estSay)"
        }
        let m = TimeFmt.minsUntil(row.t, from: now)
        return m < 1 ? "arriving now" : "arrives in \(m) minute\(m == 1 ? "" : "s")"
    }

    /// A row that shows no minutes (a Scheduled time or an estimate past `estMaxMin`) gets no leave time either (web
    /// nearby-cards noMinutes).
    public static func noMinutes(_ row: StationTime, now: Double) -> Bool {
        row.kind == .sched || (row.kind == .est && words(row, now: now)?.far == true)
    }

    /// `words` for a station row (its kind and, for an estimate, its stops away).
    public static func words(_ row: StationTime, now: Double, stale: Bool = false, locale: Locale = .current) -> Shown? {
        words(t: row.t, kind: row.kind, now: now, stale: stale, away: row.away, rid: row.rid, locale: locale)
    }
}
