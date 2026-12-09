import XCTest
@testable import StraightBussingKit

/// The route page's station times (web tests/route-eta.js on views-fixtures.js; owner 2026-11-20: "Shouldn't each station
/// have a predicted arrival time when viewing it?"): R1 Main & 1st > Library > Hospital, bus v1 (label 101) heading to Main
/// & 1st; Passio's trip update gives Main & 1st 2 min and Library / Hospital its filler (+2 s, +4 s).
final class RouteStationTimesTests: XCTestCase {
    let NOW = 1_800_000_000.0   // Fri Jan 15 2027 2:00 AM Chicago
    /// The fixture's lines show minutes (the per-line rule: unlisted lines get the stops-away words; web tests `lines`).
    override func setUp() { super.setUp(); StationTimes.lineScaleOverride = ["R1": 1, "R2": 1, "R3": 1] }
    override func tearDown() { StationTimes.lineScaleOverride = nil; super.tearDown() }
    let S = StaticData(routes: ["R1": Route(id: "R1", short: "R1", long: "Red Line")],
                       stops: ["S1": Stop(id: "S1", name: "Main & 1st", lat: 41.79, lon: -87.6),
                               "S2": Stop(id: "S2", name: "Library", lat: 41.792, lon: -87.6),
                               "S3": Stop(id: "S3", name: "Hospital", lat: 41.795, lon: -87.595)],
                       routeStops: ["R1": ["S1", "S2", "S3"]])
    /// Riding minutes: Main & 1st > Library 3, Library > Hospital 4 (data/segments.json stand-in).
    let ride: StationTimes.Ride = { rid, a, b in rid == "R1" ? (["S1>S2": 3, "S2>S3": 4] as [String: Double])["\(a)>\(b)"] : nil }
    var v1: VehiclePosition {
        VehiclePosition(vehicle: .init(id: "v1", label: "101"), latitude: 41.789, longitude: -87.6, trip: .init(tripId: "t1", routeId: "R1"),
                        timestamp: NOW - 5, stopId: "S1", currentStopSequence: 1)
    }
    func filler() -> LiveState {
        var l = LiveState()
        l.buses = [v1]
        l.trips = StationTimes.markFiller([TripUpdate(trip: .init(tripId: "t1", routeId: "R1"), vehicle: .init(id: "v1", label: "101"), stopTimeUpdates: [
            StopTimeUpdate(stopId: "S1", arrival: NOW + 120), StopTimeUpdate(stopId: "S2", arrival: NOW + 122), StopTimeUpdate(stopId: "S3", arrival: NOW + 124)])])
        return l
    }
    func at(_ L: LiveState, _ stop: String, picked: VehiclePosition? = nil, sched: Bool = false, S: StaticData? = nil) -> StationTimes.StationTime? {
        StationTimes.stationTime(S ?? self.S, L, rid: "R1", stopId: stop, now: NOW, picked: picked, sched: sched, ride: ride)
    }
    func text(_ row: StationTimes.StationTime?) -> String {
        guard let row, let w = StationTimes.words(row, now: NOW, locale: Locale(identifier: "en_US")) else { return "" }
        return w.tag.isEmpty ? w.text : "\(w.text) \(w.tag)"
    }

    /// Passio's filler is never a live time: those stations get est. times from the bus (2 + 3, + 4 min).
    func testFillerStationsGetEstimates() {
        let L = filler()
        XCTAssertEqual(["S1", "S2", "S3"].map { text(at(L, $0)) }, ["2 min", "~5 min est.", "~9 min est."])
        XCTAssertEqual(at(L, "S1")?.kind, .live)
        XCTAssertEqual(at(L, "S2")?.kind, .est)
        var none = L
        none.buses = []; none.trips = []
        XCTAssertNil(at(none, "S1"), "nothing reports, not scheduled: nil")
        XCTAssertNil(at(none, "S1", sched: true), "scheduled now but no timetable: nil")
    }

    /// A route scheduled now with no reporting bus shows the timetable's next time (kind .sched); a station a reporting bus
    /// cannot reach gets it too, the bus's stations keep theirs.
    func testScheduledWhereNoBusGivesATime() {
        let mid = NOW - 2 * 3600   // Chicago midnight
        var withTT = S
        withTT.timetable = TimetableData(services: ["S": .init(days: "1111111", start: "2026-01-01", end: "2027-12-31")],
                                         routes: ["R1": [.init(stops: ["S1", "S2", "S3"], t: [0, 120, 300], starts: ["S": [7500, 9300]])]])
        let empty = LiveState()
        XCTAssertEqual(["S1", "S2", "S3"].map { at(empty, $0, sched: true, S: withTT)?.t }, [mid + 7500, mid + 7620, mid + 7800])
        XCTAssertEqual(at(empty, "S1", sched: true, S: withTT)?.kind, .sched)
        XCTAssertNil(at(empty, "S1", sched: false, S: withTT), "not scheduled now: no Scheduled time")
        // a bus of R1 heading to Library: Main & 1st is behind it (a line, not a loop)
        var L = LiveState()
        L.buses = [VehiclePosition(vehicle: .init(id: "v1", label: "101"), latitude: 41.791, longitude: -87.6, trip: .init(tripId: "t1", routeId: "R1"),
                                   timestamp: NOW - 5, stopId: "S2", currentStopSequence: 2)]
        L.trips = [TripUpdate(trip: .init(tripId: "t1", routeId: "R1"), vehicle: .init(id: "v1", label: "101"),
                              stopTimeUpdates: [StopTimeUpdate(stopId: "S2", stopSequence: 2, arrival: NOW + 60)])]
        XCTAssertEqual(["S1", "S2", "S3"].map { at(L, $0, sched: true, S: withTT)?.kind }, [.sched, .live, .est])
        XCTAssertEqual(text(at(L, "S3", sched: true, S: withTT)), "~5 min est.")
        // picked: behind the bus no time (the timetable's would be another bus)
        XCTAssertNil(at(L, "S1", picked: L.buses[0], S: withTT))
    }

    // Owner 2026-12-08 ("laid out in a confusing way"): with no live bus the stations' Scheduled times jump back where the
    // timetable has a bus out (the stations behind it wait for the next trip); the page says where that bus is (web
    // tests/route-eta.js, the same cases).
    func testSchedGhostsFindsWhereTheTimetablePutsABus() {
        func s(_ t: Double) -> StationTimes.StationTime { .init(rid: "R1", t: t, kind: .sched) }
        XCTAssertEqual(RouteText.schedGhosts([s(100), s(200), s(300)], loop: false), [], "times in order: no bus out")
        XCTAssertEqual(RouteText.schedGhosts([s(500), s(220), s(400)], loop: false), [0], "passed the first station, heading to the second")
        XCTAssertEqual(RouteText.schedGhosts([s(100), s(200), s(50)], loop: true), [1], "a loop: between the 2nd and 3rd")
        XCTAssertEqual(RouteText.schedGhosts([s(300), s(100), s(200)], loop: true), [0], "a loop's wrap (last to first) counts too: 200 < 300 is in order")
        XCTAssertEqual(RouteText.schedGhosts([s(300), .init(rid: "R1", t: 100, kind: .live), s(200)], loop: false), [], "only Scheduled times next to each other")
        XCTAssertEqual(RouteText.schedGhosts([s(300), nil, s(200)], loop: false), [], "a station without a time breaks the chain")
        XCTAssertEqual(RouteText.schedGhosts([s(9), s(1)], loop: true), [0], "two stations: no wrap back to the first")
        XCTAssertEqual(RouteText.schedGhosts([], loop: true), [])
        XCTAssertEqual(RouteText.ghostText("Ellis Ave & 57th St", "Levi Hall (W)"), "Scheduled bus between Ellis Ave & 57th St and Levi Hall (W), not live")
        XCTAssertEqual(RouteText.ghostListLabel, "Where the timetable puts the buses")
    }

    /// A trip that left Main & 1st at 1:58 AM: Library 2:00, Hospital 2:03, Main & 1st waits for the next trip, so the
    /// timetable's bus is between Main & 1st and Library (web "a scheduled bus out on the route is listed").
    func testAScheduledBusOutOnTheRouteFromTheStationTimes() {
        let mid = NOW - 2 * 3600   // Chicago midnight
        var withTT = S
        withTT.timetable = TimetableData(services: ["S": .init(days: "1111111", start: "2026-01-01", end: "2027-12-31")],
                                         routes: ["R1": [.init(stops: ["S1", "S2", "S3"], t: [0, 120, 300], starts: ["S": [7100, 7500, 9300]])]])
        let rows = ["S1", "S2", "S3"].map { at(LiveState(), $0, sched: true, S: withTT) }
        XCTAssertEqual(rows.map { $0?.t }, [mid + 7500, mid + 7220, mid + 7400], "Main & 1st waits for the next trip")
        let ghosts = RouteText.schedGhosts(rows, loop: false)
        XCTAssertEqual(ghosts, [0])
        XCTAssertEqual(ghosts.map { RouteText.ghostText(S.stops[["S1", "S2", "S3"][$0]]!.name, S.stops[["S1", "S2", "S3"][$0 + 1]]!.name) },
                       ["Scheduled bus between Main & 1st and Library, not live"])
        XCTAssertEqual(RouteText.schedGhosts(["S1", "S2", "S3"].map { at(filler(), $0, S: withTT) }, loop: false), [], "a live bus on the route: no timetable bus")
    }

    /// A picked bus shows its own times (live, else est.), never another bus's.
    func testPickedBusOwnTimes() {
        let L = filler()
        XCTAssertEqual(["S1", "S2", "S3"].map { text(at(L, $0, picked: v1)) }, ["2 min", "~5 min est.", "~9 min est."])
        XCTAssertEqual(at(L, "S2", picked: v1)?.vehicleId, "v1")
        XCTAssertEqual(at(L, "S3", picked: v1)?.away, 2)
    }

    /// An estimate past estMaxMin says how many stops away the bus is, not live.
    func testFarEstimate() {
        let long: StationTimes.Ride = { rid, a, b in rid == "R1" ? (["S1>S2": 3, "S2>S3": 12] as [String: Double])["\(a)>\(b)"] : nil }
        let row = StationTimes.stationTime(S, filler(), rid: "R1", stopId: "S3", now: NOW, ride: long)
        XCTAssertEqual(text(row), "2 stops away Not live", "Hospital at about 17 min")
        let w = row.flatMap { StationTimes.words($0, now: NOW) }
        XCTAssertEqual(RouteText.stationSay("next bus", row, w), "next bus is 2 stops away, not live")
    }

    /// The stop page's rows (owner 2026-11-30: "Stations and clicking on them should show the next arrival time and which
    /// bus on the line"; web stop.js stopRows): every visible line its next time and bus, later buses by time, a line that
    /// runs or is scheduled now with no time here says why, a closed line left out.
    func testStopRowsEveryLine() {
        let mid = NOW - 2 * 3600
        // R1 (bus v1, filler after Main & 1st) and R2 (Library > Hospital, no bus) both serve Library
        var S2 = StaticData(routes: ["R1": Route(id: "R1", short: "R1", long: "Red Line"), "R2": Route(id: "R2", short: "B", long: "Blue Loop")],
                            stops: S.stops, routeStops: ["R1": ["S1", "S2", "S3"], "R2": ["S2", "S3"]])
        let L = filler()
        func rows(_ S: StaticData, _ L: LiveState, hidden: Set<String> = [], max: Int = 10) -> [String] {
            StationTimes.stopRows(S, L, stopId: "S2", hidden: hidden, now: NOW, running: { rid in L.buses.filter { $0.trip.routeId == rid }.count },
                                  ride: ride, max: max).map { r in
                switch r {
                case .time(let x): return "\(x.rid) \(x.kind.rawValue) \(Int(x.t - NOW))"
                case .noTime(let rid, let status): return "\(rid) \(status)"
                }
            }
        }
        XCTAssertEqual(rows(S2, L), ["R1 est 300"], "R2 neither runs nor is scheduled: left out")
        XCTAssertEqual(rows(S2, L, hidden: ["R1"]), [], "a hidden line is left out")
        // R2 scheduled now: its timetable time; without a timetable: why there is none
        S2.service = ServiceData(routes: ["R2": RouteService(days: Dictionary(uniqueKeysWithValues: Schedule.dayKeys.map { ($0, ServiceDay(first: "00:00", last: "23:59")) }))])
        XCTAssertEqual(rows(S2, L), ["R1 est 300", "R2 \(StationTimes.NoTime.scheduled)"])
        S2.timetable = TimetableData(services: ["S": .init(days: "1111111", start: "2026-01-01", end: "2027-12-31")],
                                     routes: ["R2": [.init(stops: ["S2", "S3"], t: [0, 120], starts: ["S": [7500]])]])
        XCTAssertEqual(rows(S2, L), ["R1 est 300", "R2 sched \(Int(mid + 7500 - NOW))"], "sorted by time")
        // R2 runs (a bus that cannot reach Library: it heads to Hospital on a line) and is not scheduled: why there is none
        var S3 = StaticData(routes: S2.routes, stops: S.stops, routeStops: S2.routeStops)
        var L2 = L
        L2.buses.append(VehiclePosition(vehicle: .init(id: "v9", label: "909"), latitude: 41.795, longitude: -87.595, trip: .init(tripId: "t9", routeId: "R2"),
                                        timestamp: NOW - 5, stopId: "S3"))
        XCTAssertEqual(rows(S3, L2), ["R1 est 300", "R2 \(StationTimes.NoTime.running)"])
        // later buses fill the list up to max; every line's first row stays
        S3 = StaticData(routes: S2.routes, stops: S.stops, routeStops: ["R1": ["S1", "S2", "S3", "S1"], "R2": ["S2", "S3"]])
        var L3 = L
        L3.buses.append(VehiclePosition(vehicle: .init(id: "v2", label: "102"), latitude: 41.7905, longitude: -87.6, trip: .init(tripId: "t2", routeId: "R1"),
                                        timestamp: NOW - 5, stopId: "S2"))
        let two = rows(S3, L3)
        XCTAssertEqual(two.count, 2, "R1's two buses: \(two)")
        XCTAssertEqual(rows(S3, L3, max: 1).count, 1, "max 1: the line's first row")
        XCTAssertEqual(StationTimes.NoTime.running, "Running, no time here yet")
        XCTAssertEqual(StationTimes.NoTime.scheduled, "Scheduled now, no live location")
    }

    /// stationSay: the words a screen reader hears after the stop's name (web route.js stationSay).
    func testStationSay() {
        func row(_ dt: Double, _ k: StationTimes.Kind, away: Int? = nil) -> StationTimes.StationTime { .init(rid: "R1", t: NOW + dt, kind: k, away: away) }
        func say(_ r: StationTimes.StationTime, _ who: String = "next bus") -> String {
            RouteText.stationSay(who, r, StationTimes.words(r, now: NOW, locale: Locale(identifier: "en_US")))
        }
        XCTAssertEqual(say(row(180, .live)), "next bus in 3 min")
        XCTAssertEqual(say(row(20, .live)), "next bus now")
        XCTAssertEqual(say(row(300, .est, away: 1)), "next bus in about 5 min, estimated")
        XCTAssertEqual(say(row(1500, .est, away: 3)), "next bus is 3 stops away, not live")
        XCTAssertEqual(say(row(1500, .est, away: 0)), "a bus is heading here, not live")
        XCTAssertEqual(say(row(1500, .est, away: 0), "Bus 2"), "Bus 2 is heading here, not live")
        let c = TimeFmt.clock(NOW + 900, locale: Locale(identifier: "en_US"))
        XCTAssertEqual(say(row(900, .sched)), "next bus scheduled \(c), not live")
        XCTAssertEqual(RouteText.stationSay("next bus", nil, nil), "no prediction")
        XCTAssertEqual(RouteText.stationSay("Bus 2", nil, nil, pick: "Bus 2"), "no prediction for Bus 2")
    }

    /// The footer explains each mark shown, one sentence each (web route.js stationFoot).
    func testStationFoot() {
        let N = StationTimes.Notes.self
        XCTAssertEqual(RouteText.stationFoot(["live"]), "Times are live predictions. Bus positions are approximate.", "only live times: as before")
        XCTAssertEqual(RouteText.stationFoot([]), "Times are live predictions. Bus positions are approximate.")
        XCTAssertEqual(RouteText.stationFoot(["live", "est"]), "\(N.live) \(N.est)")
        XCTAssertEqual(RouteText.stationFoot(["live", "sched"]), "\(N.live) \(N.sched)")
        XCTAssertEqual(RouteText.stationFoot(["far"]), N.live, "Not live explains itself")
        XCTAssertEqual(RouteText.stationFoot(["est", "sched"]), "\(N.live) \(N.est) \(N.sched)")
        XCTAssertEqual(RouteText.stationFoot(["est"], stale: "Live data delayed."), "Live data delayed. \(N.est)", "a stale feed's note comes first")
    }
}
