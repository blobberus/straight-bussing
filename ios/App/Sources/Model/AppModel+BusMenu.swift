import Foundation
import StraightBussingKit

/// The bus menu and station times (owner 2026-11-20; web ui/views/bus.js, core/eta.js). Pure rules: Kit `BusMenu`,
/// `StationTimes`. This file only feeds them the observed live slices, so a view that calls them redraws when they change.
extension AppModel {
    /// The live slices the station times read: the operating buses and their trip updates, plus which buses are
    /// transitioning (shown without their times) and which are away from their route.
    var stationLive: LiveState {
        var s = live
        s.transitioning = transitioning
        s.awayBuses = away
        return s
    }

    /// Scheduled riding minutes between two stops of a route (segments.json through `SchedulePredictor`), the source the
    /// trip timeline's estimates use.
    var stationRide: StationTimes.Ride {
        let p = predictor, t = now
        return { rid, a, b in p?.rideMinutes(rid: rid, from: a, to: b, when: t).min }
    }

    /// `stationSnapshot`'s cache: the key it was made for, the live slices and every bus's busTimes.
    struct StationMemo {
        var key: [Double]
        var live: LiveState
        var laps: StationTimes.Laps
    }

    /// The live slices the station times read plus every live bus's busTimes, made once per clock tick and poll and
    /// shared by every station on screen (Kit `StationTimes.laps`).
    var stationSnapshot: (live: LiveState, laps: StationTimes.Laps) {
        let L = stationLive
        let key: [Double] = [now, L.feedTs, L.lastOk, Double(L.buses.count), Double(L.trips.count), Double(L.transitioning.count),
                             Double(L.awayBuses.count), Double(staticVersion)]
        if let m = stationMemo, m.key == key { return (m.live, m.laps) }
        let laps = StationTimes.laps(staticData, L, now: now, ride: stationRide)
        stationMemo = StationMemo(key: key, live: L, laps: laps)
        return (L, laps)
    }

    /// The times at a stop on Current trip and My Routes (web nearby-cards.js nearbyRows): the live and est. rows of the
    /// visible routes (Passio's filler never live; an est. for each bus with no live time here), an estimate past 10 min
    /// only for a route with no sooner time (`StationTimes.list`). No Scheduled times here (the stop page has them).
    func nearbyRows(at stopId: String) -> [StationTimes.StationTime] {
        let s = stationSnapshot
        return StationTimes.list(StationTimes.stationTimes(staticData, s.live, stopId: stopId, hidden: Set(hidden), now: now,
                                                           ride: stationRide, laps: s.laps), now: now)
    }

    /// The stop page's times, soonest first (web stop.js stopRows): `nearbyRows`' rows plus, for each visible route
    /// scheduled now that no bus gives a time here, the timetable's next time there (Scheduled).
    func stopRows(at stopId: String) -> [StationTimes.StationTime] {
        let s = stationSnapshot, hid = Set(hidden)
        var rows = StationTimes.stationTimes(staticData, s.live, stopId: stopId, hidden: hid, now: now, ride: stationRide, laps: s.laps)
        let have = Set(rows.map(\.rid))
        var seen = Set<String>()
        for rid in staticData.stopRoutes[stopId] ?? [] where seen.insert(rid).inserted {
            guard !hid.contains(rid), !have.contains(rid), Schedule.isScheduledNow(staticData.service, rid, now) == true,
                  let t = StationTimes.scheduledAt(staticData.timetable, rid: rid, stopId: stopId, now: now) else { continue }
            rows.append(StationTimes.StationTime(rid: rid, t: t, kind: .sched))
        }
        let sorted = rows.enumerated().sorted { a, b in a.element.t != b.element.t ? a.element.t < b.element.t : a.offset < b.offset }.map(\.element)
        return StationTimes.list(sorted, now: now)
    }

    /// One route's next time at a stop (live, else est.; none past 10 min), for a saved route's nearest stop (web
    /// myroutes.js).
    func routeRow(at stopId: String, routeId: String) -> StationTimes.StationTime? {
        let s = stationSnapshot
        guard let a = StationTimes.stationTimes(staticData, s.live, stopId: stopId, routeId: routeId, now: now, ride: stationRide, laps: s.laps).first,
              !StationTimes.noMinutes(a, now: now) else { return nil }
        return a
    }

    /// The app's version for the bus report (About shows the same).
    var appVersion: String { Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? "" }

    /// The bus menu's model for the bus with `key` on line `rid`, now (Kit `BusMenu.model`, with its 45 s hold).
    func busMenuModel(rid: String, key: String) -> BusMenu.Model {
        let L = stationLive
        let h = BusMenu.held(busMenuMemory, L, key: key, now: now)
        busMenuMemory = h.memory
        return BusMenu.model(staticData, L, key: key, held: h, rid: rid, now: now, numbers: busNumbers, ride: stationRide)
    }

    /// The sheet title of a bus menu: the line the bus is on now (web busTitle).
    func busMenuTitle(rid: String, key: String) -> String {
        let r = BusMenu.bus(live, key: key)?.trip.routeId.flatMap { staticData.routes[$0] } ?? staticData.routes[rid]
        guard let r else { return "Bus" }
        return !r.long.isEmpty ? r.long : !r.short.isEmpty ? r.short : "Bus"
    }

    /// See the whole route (web bus:route): the route page, the map framed on the line, with this bus picked while it is
    /// still in the feed (each station then shows its own time). Back returns to the bus menu.
    func openWholeRoute(_ m: BusMenu.Model) {
        guard staticData.routes[m.rid] != nil else { return }
        push(.route(m.rid))
        if (m.status == .ok || m.status == .transitioning), let key = m.key { selectedBus = SelectedBus(rid: m.rid, vehicleId: key) }
    }

    /// The report form with only the five details filled in, or nil while no form is set (the button stays grayed out).
    func busReportURL(_ m: BusMenu.Model) -> URL? {
        BusMenu.reportLink(BusMenu.reportInfo(m, now: now, version: appVersion), url: SiteLinks.busReport, entries: SiteLinks.busReportEntries)
    }
}
