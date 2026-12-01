import XCTest
@testable import StraightBussingKit

/// web/tests/eta-fixtures.js: Passio tripUpdates + vehiclePositions of Fri Nov 20 2026 12:37 PM (feed timestamp T0), cut to
/// three lines: 53rd Street Express (4346: trip 681004 = one head + 13 filler entries at +2 s), Apostolic/Drexel (6126: two
/// buses, filler runs between real times, a head listed out of travel order) and Red Line/Arts Block (5699: no trip update
/// at all; its bus as it was seen later that hour). Times are T0 + seconds; current_stop_sequence as Passio sent it.
enum EtaFix {
    static let T0 = 1_795_199_837.0
    static let routeStops: [String: [String]] = [
        "4346": ["8596", "8811", "8628", "8595", "8629", "138837", "8630", "8612", "8589", "8631", "8632", "161844", "8594", "8624", "8599", "8626", "8596"],
        "6126": ["8612", "8613", "8615", "8616", "8617", "8609", "8630", "8611", "8614", "133007", "8612"],
        "5699": ["67598", "67599", "8650", "67600", "67601", "161393", "67602", "69624", "161392", "67603", "138836", "67598"],
    ]
    static let stopList: [(String, String, Double, Double)] = [
        ("8589", "Logan Center", 41.78585, -87.60376), ("8594", "Press Building", 41.78604, -87.59018),
        ("8595", "Ellis & 53rd St.", 41.79912, -87.60138), ("8596", "Harper Court (NE Corner)", 41.79965, -87.588),
        ("8599", "57th St. & Metra (NB)", 41.79139, -87.58659), ("8609", "57th Street & Drexel (NB)", 41.79131, -87.60367),
        ("8611", "Drexel Garage", 41.78443, -87.60444), ("8612", "Goldblatt Pavilion", 41.78774, -87.60361),
        ("8613", "Wyler Pavilion", 41.7888, -87.60487), ("8614", "Apostolic Lot", 41.77961, -87.59301),
        ("8615", "Bernard Mitchell Hospital", 41.78943, -87.60487), ("8616", "58th Street & Drexel", 41.78951, -87.60392),
        ("8617", "Comer Children's Hospital", 41.79051, -87.60365), ("8624", "Stony Island Parking Lot", 41.78633, -87.58739),
        ("8626", "Lake Park & 55th St. (SE Corner)", 41.79506, -87.58745), ("8628", "Kimbark Plaza (NE Corner)", 41.79953, -87.5965),
        ("8629", "Ellis Garage & Ratner Athletic (West)", 41.79463, -87.60148), ("8630", "Levi Hall (W)", 41.78966, -87.6013),
        ("8631", "60th St. & Ellis (SE Corner)", 41.78583, -87.60109), ("8632", "60th St. & Woodlawn Ave (SE Corner)", 41.78594, -87.59653),
        ("8650", "Ellis/57th", 41.79129, -87.60125), ("8811", "53rd St & Kenwood", 41.79955, -87.59251),
        ("67598", "Logan Center for Arts", 41.78586, -87.6038), ("67599", "Institute for Study of Ancient Cultures", 41.78956, -87.60124),
        ("67600", "Smart Museum of Arts", 41.79412, -87.60125), ("67601", "Garfield Green Line Station", 41.79494, -87.61833),
        ("67602", "Garfield Red Line Station (WB)", 41.79467, -87.63111), ("67603", "Washington Park Arts Incubator", 41.79439, -87.6182),
        ("69624", "Garfield Red Line Station (EB)", 41.79416, -87.63123), ("133007", "Kenwood & 63rd", 41.78087, -87.5929),
        ("138836", "Midway Plaisance & Cottage Grove", 41.78635, -87.60624), ("138837", "Ellis Ave & 57th St", 41.79145, -87.60134),
        ("161392", "Garfield & Wabash (EB)", 41.79424, -87.62365), ("161393", "Garfield & Wabash (WB)", 41.79478, -87.62367),
        ("161844", "Keller Center EB", 41.78598, -87.59403),
    ]
    static let segments = SegmentsData(routes: [
        "4346": .init(seg: [60, 60, 120, 120, 60, 60, 120, 120, 60, 60, 60, 60, 60, 120, 120, 240], dwell: 0, hw: 30),
        "6126": .init(seg: [63, 20, 27, 35, 29, 109, 239, 475, 40, 463], hw: 10),
        "5699": .init(seg: [79, 24, 40, 208, 56, 78, 43, 80, 57, 202, 33], dwell: 0, hw: 10),
    ])
    static func data(service: ServiceData = ServiceData()) -> StaticData {
        StaticData(stops: Dictionary(uniqueKeysWithValues: stopList.map { ($0.0, Stop(id: $0.0, name: $0.1, lat: $0.2, lon: $0.3)) }),
                   routeStops: routeStops, service: service, segments: segments)
    }
    /// Scheduled riding minutes between two stops of a route (SchedulePredictor on the segments above), or nil.
    static let ride: StationTimes.Ride = { rid, a, b in
        SchedulePredictor(segments: EtaFix.segments, routeStops: EtaFix.routeStops).rideMinutes(rid: rid, from: a, to: b, when: EtaFix.T0).min
    }
    /// A stop time `dt` s after `base` (arrival and, as Passio sends it, the same departure).
    static func u(_ seq: Int, _ id: String, _ dt: Double, base: Double = EtaFix.T0, departure: Bool = true) -> StopTimeUpdate {
        StopTimeUpdate(stopId: id, stopSequence: seq, arrival: base + dt, departure: departure ? base + dt : nil)
    }
    static func tu(_ trip: String, _ rid: String, _ vid: String, _ label: String, _ ups: [StopTimeUpdate]) -> TripUpdate {
        TripUpdate(trip: .init(tripId: trip, routeId: rid), vehicle: .init(id: vid, label: label), stopTimeUpdates: ups)
    }
    /// The trip updates of the three lines, as Passio sent them (listed order kept; nothing marked).
    static func tripUpdates() -> [TripUpdate] {
        [tu("675900", "6126", "4317", "1651", [u(13, "8612", -38)]),
         tu("675901", "6126", "4317", "1651", [u(1, "8612", 24), u(2, "8613", 26), u(3, "8615", 636), u(4, "8616", 638), u(5, "8617", 668),
                                               u(6, "8609", 704), u(7, "8630", 778), u(8, "8611", 909), u(10, "8614", 1044), u(11, "133007", 1324),
                                               u(12, "225833", 1326)]),
         tu("501469", "6126", "4318", "1652", [u(1, "8612", 183), u(2, "8613", 185), u(3, "8615", 187), u(4, "8616", 189), u(5, "8617", 191),
                                               u(6, "8609", 193), u(7, "8630", 195), u(8, "8611", 197), u(10, "8614", 199), u(11, "133007", 457),
                                               u(12, "225833", 459), u(13, "8612", 461)]),
         tu("681004", "4346", "4326", "134", [u(1, "8596", 752), u(2, "8811", 754), u(3, "8628", 756), u(7, "8630", 758), u(8, "8612", 760),
                                              u(9, "8589", 762), u(10, "8631", 764), u(11, "8632", 766), u(12, "161844", 768), u(13, "8594", 770),
                                              u(14, "8624", 772), u(15, "8599", 774), u(16, "8626", 776), u(17, "8596", 778)]),
         tu("681005", "4346", "4326", "134", [u(4, "8595", 1586)])]
    }
    static func vp(_ trip: String, _ rid: String, _ vid: String, _ label: String, seq: Int?, stop: String, dt: Double,
                   _ lat: Double, _ lon: Double) -> VehiclePosition {
        VehiclePosition(vehicle: .init(id: vid, label: label), latitude: lat, longitude: lon, trip: .init(tripId: trip, routeId: rid),
                        timestamp: T0 + dt, stopId: stop, currentStopSequence: seq)
    }
    /// The vehicles of the three lines.
    static func vehicles() -> [VehiclePosition] {
        [vp("681004", "4346", "4326", "134", seq: 5, stop: "8629", dt: 0, 41.795507333, -87.601243),
         vp("675900", "6126", "4317", "1651", seq: 13, stop: "8612", dt: -3, 41.7876971, -87.6022988),
         vp("501469", "6126", "4318", "1652", seq: 8, stop: "8611", dt: -4, 41.7865916, -87.6012145),
         vp("504011", "5699", "4325", "1659", seq: 1, stop: "67598", dt: -2, 41.7864, -87.6053)]
    }
    /// The web's real(): the trip updates marked as the feed parser marks them, the four buses.
    static func live(trips: [TripUpdate]? = nil, buses: [VehiclePosition]? = nil, transitioning: [String] = []) -> LiveState {
        var l = LiveState()
        l.trips = trips ?? StationTimes.markFiller(tripUpdates())
        l.buses = buses ?? vehicles()
        l.transitioning = transitioning
        return l
    }
}

/// Port of web/tests/core-eta.js (station times, owner 2026-11-20) on EtaFix: the same inputs give the same rows.
final class StationTimesWebTests: XCTestCase {
    let T0 = EtaFix.T0
    var NOW: Double { T0 + 5 }
    let S = EtaFix.data()
    func bus(_ L: LiveState, _ vid: String) -> VehiclePosition { L.buses.first { $0.vehicle.id == vid }! }
    func lap(_ L: LiveState, _ vid: String, S: StaticData? = nil, now: Double? = nil, ride: StationTimes.Ride? = nil) -> [StationTimes.BusTime] {
        StationTimes.busTimes(S ?? self.S, L, bus: bus(L, vid), now: now ?? NOW, ride: ride ?? EtaFix.ride)
    }
    func at(_ L: LiveState, _ stop: String, routeId: String? = nil, hidden: Set<String> = [], S: StaticData? = nil) -> [StationTimes.StationTime] {
        StationTimes.stationTimes(S ?? self.S, L, stopId: stop, routeId: routeId, hidden: hidden, now: NOW, ride: EtaFix.ride)
    }
    func fl(_ tu: TripUpdate) -> [Bool] { tu.stopTimeUpdates.map(\.filler) }
    func uniq(_ ids: [String]) -> [String] { ids.reduce(into: [String]()) { if !$0.contains($1) { $0.append($1) } } }
    func liveRows(_ x: [StationTimes.BusTime]) -> [String] { x.filter { $0.kind == .live }.map { "\($0.stopId) \(Int($0.t - T0))" } }

    func testMarkFiller() {
        XCTAssertEqual(StationTimes.fillerS, 3)
        let T = 1_800_000_000.0
        func a(_ id: String, _ t: Double) -> StopTimeUpdate { StopTimeUpdate(stopId: id, arrival: t) }
        let tu = TripUpdate(trip: .init(), stopTimeUpdates: [a("a", T + 100), a("b", T + 102), a("c", T + 105), a("d", T + 109), StopTimeUpdate(stopId: "e"),
                                                             StopTimeUpdate(stopId: "f", departure: T + 109), a("g", T + 90), a("h", T + 92), a("i", T + 300)])
        XCTAssertEqual(fl(StationTimes.markFiller(tu)), [false, true, true, false, false, true, false, true, false],
                       "+2 and +3 s filler; +4 s, earlier, untimed and later entries not; an untimed entry does not break the run")
        XCTAssertEqual(StationTimes.markFiller(StationTimes.markFiller(tu)), StationTimes.markFiller(tu), "idempotent")
        var stale = TripUpdate(trip: .init(), stopTimeUpdates: [a("x", T), a("y", T + 60)])
        stale.stopTimeUpdates[0].filler = true
        XCTAssertEqual(fl(StationTimes.markFiller(stale)), [false, false], "a stale mark on a real time is cleared")
    }

    /// 53rd Street Express trip 681004 is one head and 13 filler entries.
    func testMarkFillerOnTheRealFeed() {
        let t = StationTimes.markFiller(EtaFix.tripUpdates())
        XCTAssertEqual(fl(t[3]), [false] + Array(repeating: true, count: 13))
        XCTAssertEqual(fl(t[4]), [false], "a one-entry trip update is its own head")
        XCTAssertEqual(fl(t[1]), [false, true, false, true, false, false, false, false, false, false, true], "Apostolic/Drexel: real times with filler between")
        XCTAssertEqual(fl(t[2]), [false, true, true, true, true, true, true, true, true, false, true, true], "two heads, the rest filler")
        XCTAssertEqual(fl(t[0]), [false])
    }

    /// One lap from the stop the bus heads to; the trip's first stop behind it is no anchor.
    func testBusTimes53rdStreetExpress() {
        let L = EtaFix.live(), out = lap(L, "4326")
        XCTAssertEqual(out.map(\.stopId), ["8629", "138837", "8630", "8612", "8589", "8631", "8632", "161844", "8594", "8624", "8599", "8626", "8596", "8811", "8628", "8595"],
                       "from Ellis Garage (its next stop) round the loop, each stop once")
        XCTAssertEqual(out.map(\.idx), [4, 5, 6, 7, 8, 9, 10, 11, 12, 13, 14, 15, 0, 1, 2, 3], "index in the route's stop order")
        // Harper Court's +12.5 min is listed at stop sequence 1, the trip's first stop, which the bus (at sequence 5) has left
        XCTAssertEqual(liveRows(out), ["8595 1586"], "only its next trip's head is live")
        XCTAssertEqual(out.map(\.away), Array(0..<16), "away = stops before it")
        XCTAssertTrue(out.indices.allSatisfy { k in out[k].t >= NOW && (k == 0 || out[k].t >= out[k - 1].t) }, "never before now or the stop before")
        // the first live time is 15 stops ahead: the stops before it are scaled between the bus (now) and it, not all "now"
        let mins = out.prefix(15).map { Int(floor(($0.t - NOW) / 60)) }
        XCTAssertGreaterThanOrEqual(Set(mins).count, 12, "the 15 stops before Ellis & 53rd get different minutes: \(mins)")
        XCTAssertLessThan(out[0].t - NOW, 60, "Ellis Garage (about 100 m ahead) in under a minute")
        near((out[11].t - NOW) / (1586 - 5), (0.4 + 15) / 23.4, 0.03, "Lake Park & 55th: scaled by the scheduled ride to Ellis & 53rd's live time")
        XCTAssertEqual(lap(L, "4326"), out, "same inputs: the same answer")
    }

    /// A time listed out of travel order is not used (Apostolic/Drexel bus 4318).
    func testBusTimesOutOfTravelOrder() throws {
        let out = lap(EtaFix.live(), "4318")
        XCTAssertEqual(out.map(\.stopId), ["8611", "8614", "133007", "8612", "8613", "8615", "8616", "8617", "8609", "8630"])
        XCTAssertEqual(liveRows(out), ["133007 457"], "Kenwood & 63rd is live")
        let g = try XCTUnwrap(out.first { $0.stopId == "8612" })
        XCTAssertEqual(g.kind, .est, "Goldblatt's +3 min (stop sequence 1, the trip's first stop; the bus is at 8) is not this lap's time")
        XCTAssertGreaterThan(g.t, T0 + 457, "after Kenwood & 63rd")
        near(g.t - T0, 457 + 463, 2, "Kenwood & 63rd's live time + the scheduled ride")
        XCTAssertTrue(zip(out, out.dropFirst()).allSatisfy { $0.t <= $1.t }, "in order")
    }

    /// Bus 4317, its current and next trip merged; filler stops estimated between real times.
    func testBusTimesMergedTripsFillerEstimatedBetween() throws {
        let out = lap(EtaFix.live(), "4317")
        let by = Dictionary(out.map { ($0.stopId, $0) }, uniquingKeysWith: { a, _ in a })
        XCTAssertEqual(liveRows(out), ["8612 24", "8615 636", "8617 668", "8609 704", "8630 778", "8611 909", "8614 1044", "133007 1324"])
        let w = try XCTUnwrap(by["8613"]), d = try XCTUnwrap(by["8616"])
        XCTAssertEqual([w.kind, d.kind], [.est, .est])
        XCTAssertTrue(w.t > T0 + 24 && w.t < T0 + 636, "Wyler between Goldblatt and Bernard Mitchell")
        XCTAssertTrue(d.t > T0 + 636 && d.t < T0 + 668)
        XCTAssertNotEqual(w.t - T0, 26, "never the filler +2 s")
    }

    /// A line with no trip update at all (Red Line/Arts Block) gets estimates from where the bus is.
    func testBusTimesNoTripUpdate() throws {
        let L = EtaFix.live(), out = lap(L, "4325")
        XCTAssertEqual(out.count, 11, "every stop of the loop once")
        XCTAssertEqual(out.first?.stopId, "67598")
        XCTAssertTrue(out.allSatisfy { $0.kind == .est }, "all estimates")
        XCTAssertTrue(zip(out, out.dropFirst()).allSatisfy { $0.t < $1.t }, "increasing")
        near(try XCTUnwrap(out.last).t - out[0].t, 900 - 33, 10, "a lap minus the last segment, by the scheduled segments")
        XCTAssertEqual(lap(L, "4325", ride: { _, _, _ in nil }), [], "no ride data: nothing invented")
    }

    /// A line route lists only the stops ahead; off-list, transitioning and bad buses give [].
    func testBusTimesLineRouteAndNoTimes() {
        let S = StaticData(routeStops: ["L": ["a", "b", "c", "d"]])
        let b = VehiclePosition(vehicle: .init(id: "v"), latitude: .nan, longitude: .nan, trip: .init(tripId: "t", routeId: "L"), stopId: "c")
        let ix = ["a": 0, "b": 1, "c": 2, "d": 3]
        let r1: StationTimes.Ride = { _, x, y in Double(ix[y]! - ix[x]!) }
        XCTAssertEqual(StationTimes.busTimes(S, LiveState(), bus: b, now: NOW, ride: r1).map { "\($0.stopId)\($0.idx)" }, ["c2", "d3"])
        var off = b
        off.stopId = "zz"
        XCTAssertEqual(StationTimes.busTimes(S, LiveState(), bus: off, now: NOW, ride: r1), [], "heading to a stop not on its route, no trip update")
        XCTAssertEqual(StationTimes.busTimes(StaticData(), LiveState(), bus: b, now: NOW, ride: r1), [])
        let R = EtaFix.live(transitioning: ["4326"])
        XCTAssertEqual(lap(R, "4326"), [], "transitioning to a new line: shown without its times")
    }

    /// Estimates past the last live time stop once the route is not scheduled then.
    func testBusTimesStopWhenTheRouteIsNotScheduled() throws {
        // Fri Nov 20 12:37 PM; Apostolic/Drexel listed until 12:44 PM only
        let svc = ServiceData(routes: ["6126": RouteService(days: ["fri": ServiceDay(first: "10:00", last: "12:44")])])
        let out = lap(EtaFix.live(), "4318", S: EtaFix.data(service: svc))
        XCTAssertEqual(out.map(\.stopId), ["8611", "8614", "133007"], "the tail after Kenwood & 63rd's live time (12:44 PM) is left out")
        XCTAssertEqual(try XCTUnwrap(out.first { $0.stopId == "133007" }).kind, .live, "the live time stays")
    }

    /// A time at a stop the bus already passed is no anchor (AP/DX bus 4538, Nov 17 1:03 PM): mid-trip at sequence 10
    /// (Apostolic Lot), Passio still lists the trip's first stop, Goldblatt, at +7.0 min (the bus came at +16.6) and
    /// Kenwood & 63rd at +11.9 (it came at +10.3).
    func testBusTimesNoAnchorBehindTheBus() throws {
        let T = NOW
        var b = VehiclePosition(vehicle: .init(id: "4538", label: "1700"), latitude: .nan, longitude: .nan,
                                trip: .init(tripId: "t", routeId: "6126"), stopId: "8614", currentStopSequence: 10)
        let trips = [EtaFix.tu("t", "6126", "4538", "1700", [EtaFix.u(1, "8612", 420, base: T, departure: false), EtaFix.u(11, "133007", 714, base: T, departure: false)])]
        let L = EtaFix.live(trips: trips, buses: [b])
        let out = StationTimes.busTimes(S, L, bus: b, now: T, ride: EtaFix.ride)
        let k = try XCTUnwrap(out.first { $0.stopId == "133007" }), g = try XCTUnwrap(out.first { $0.stopId == "8612" })
        XCTAssertEqual(k.kind, .live); XCTAssertEqual(k.t - T, 714, "the real head is the anchor")
        XCTAssertEqual(g.kind, .est)
        XCTAssertGreaterThan(g.t, T + 714, "Goldblatt after Kenwood & 63rd, not at +7 min")
        XCTAssertEqual(at(L, "8612", routeId: "6126").map(\.kind), [.est], "the stop's live row at +7 is dropped too")
        // without a current stop sequence: the trip's first stop is behind while the bus is not heading there
        b.currentStopSequence = nil
        XCTAssertEqual(StationTimes.busTimes(S, EtaFix.live(trips: trips, buses: [b]), bus: b, now: T, ride: EtaFix.ride).first { $0.stopId == "8612" }?.kind, .est)
        b.stopId = "8612"; b.currentStopSequence = 1
        XCTAssertEqual(StationTimes.busTimes(S, EtaFix.live(trips: trips, buses: [b]), bus: b, now: T, ride: EtaFix.ride).first,
                       StationTimes.BusTime(stopId: "8612", idx: 0, t: T + 420, kind: .live, away: 0), "heading to it: its time")
    }

    /// Live rows, an est. row for each bus without one; a time out of travel order gives way.
    func testStationTimes() {
        let L = EtaFix.live()
        let g = at(L, "8612", routeId: "6126")
        XCTAssertEqual(g.map { "\($0.vehicleId ?? "") \($0.kind.rawValue)" }, ["4317 live", "4318 est"],
                       "Goldblatt: Bus 4317 live, 4318 estimated (its +3 min was out of order)")
        XCTAssertEqual(g.first?.t, T0 + 24)
        XCTAssertNil(g.first?.away, "a live row carries no stop count")
        let w = at(L, "8613", routeId: "6126")
        XCTAssertEqual(w.map(\.kind), [.est, .est], "Wyler had only filler times: two estimates")
        XCTAssertTrue(w.count == 2 && w[0].t < w[1].t && w[0].vehicleId == "4317")
        XCTAssertEqual(at(L, "8596", routeId: "4346").map(\.kind), [.est], "Harper Court: its time at the trip's first stop (passed) gives way to an estimate")
        XCTAssertEqual(at(L, "8811", routeId: "4346").map(\.kind), [.est], "53rd & Kenwood: filler before, an estimate now")
        XCTAssertEqual(at(L, "8612", hidden: ["6126"]).map(\.rid), ["4346"], "hidden routes left out")
        XCTAssertEqual(at(L, "8612").map(\.rid).sorted(), ["4346", "6126", "6126"], "every route at the stop")
        XCTAssertEqual(at(L, "nope"), [])
        XCTAssertEqual(StationTimes.stationTimes(StaticData(), LiveState(), stopId: "8612", now: NOW), [])
    }

    /// The next trip's time at a stop just ahead is its next lap, not this one (loop a > b > c > a; the bus is on trip t1
    /// heading to b; its next trip t2, from a, lists c in 30 min).
    func testNextTripsTimeIsItsNextLap() {
        let T = NOW
        let S = StaticData(routeStops: ["R": ["a", "b", "c", "a"]])
        let r1: StationTimes.Ride = { _, _, _ in 1 }
        let b = VehiclePosition(vehicle: .init(id: "v", label: "7"), latitude: .nan, longitude: .nan, trip: .init(tripId: "t1", routeId: "R"), stopId: "b")
        func t(_ trip: String, _ ups: [(String, Double)]) -> TripUpdate {
            TripUpdate(trip: .init(tripId: trip, routeId: "R"), vehicle: .init(id: "v", label: "7"), stopTimeUpdates: ups.map { StopTimeUpdate(stopId: $0.0, arrival: T + $0.1) })
        }
        func rows(_ trips: [TripUpdate]) -> [String] {
            var L = LiveState(); L.buses = [b]; L.trips = trips
            return StationTimes.busTimes(S, L, bus: b, now: T, ride: r1).map { "\($0.stopId) \($0.kind.rawValue) \(Int($0.t - T)) \($0.away)" }
        }
        var trips = [t("t1", [("b", 60)]), t("t2", [("c", 1800)])]
        XCTAssertEqual(rows(trips), ["b live 60 0", "c est 120 1", "a est 180 2"], "c this lap is an estimate after b")
        var L = LiveState(); L.buses = [b]; L.trips = trips
        XCTAssertEqual(StationTimes.stationTimes(S, L, stopId: "c", now: T, ride: r1).map { "\($0.kind.rawValue) \(Int($0.t - T))" }, ["est 120", "live 1800"],
                       "the next lap's live row stays after it")
        // the next trip's own first stops are this lap's
        trips[1].stopTimeUpdates.insert(StopTimeUpdate(stopId: "a", arrival: T + 300), at: 0)
        XCTAssertEqual(rows(trips), ["b live 60 0", "c est 180 1", "a live 300 2"])
        // no update of its current trip: every entry may be this lap's
        trips = [t("t2", [("c", 240)])]
        XCTAssertEqual(rows(trips).first { $0.hasPrefix("c ") }, "c live 240 1")
    }

    /// The real 4318 pattern of 1 PM: a next-lap time at its very next stop does not hide its six real times.
    func testNextLapTimeAtTheNextStopHidesNothing() throws {
        let T = NOW
        var b = bus(EtaFix.live(), "4318")
        b.stopId = "8613"; b.currentStopSequence = 2; b.trip = .init(tripId: "501470", routeId: "6126")
        func u(_ seq: Int, _ id: String, _ dt: Double) -> StopTimeUpdate { EtaFix.u(seq, id, dt, base: T, departure: false) }
        let trips = StationTimes.markFiller([
            EtaFix.tu("501470", "6126", "4318", "1652", [u(3, "8615", 9), u(4, "8616", 36), u(5, "8617", 46), u(7, "8630", 148), u(8, "8611", 297), u(11, "133007", 601)]),
            EtaFix.tu("501471", "6126", "4318", "1652", [u(2, "8613", 1835)]),
        ])
        let out = StationTimes.busTimes(S, EtaFix.live(trips: trips, buses: [b]), bus: b, now: T, ride: EtaFix.ride)
        XCTAssertEqual(out.filter { $0.kind == .live }.map(\.stopId), ["8615", "8616", "8617", "8630", "8611", "133007"])
        let first = try XCTUnwrap(out.first)
        XCTAssertEqual(first.stopId, "8613"); XCTAssertEqual(first.kind, .est)
        XCTAssertLessThanOrEqual(first.t, T + 9, "Wyler before Bernard Mitchell")
    }

    func testTransitioningBusHasNoTime() {
        XCTAssertEqual(at(EtaFix.live(transitioning: ["4317"]), "8612", routeId: "6126").map(\.vehicleId), ["4318"])
    }

    /// The next timetable time at the stop, nil without a timetable.
    func testScheduledAt() {
        let mid = T0 - (12 * 3600 + 37 * 60 + 17)   // Chicago midnight of Fri Nov 20
        let tt = TimetableData(feedStart: "2026-11-08", feedEnd: "2026-12-09",
                               services: ["S": .init(days: "1111111", start: "2026-01-01", end: "2027-12-31")],
                               routes: ["5699": [.init(stops: EtaFix.routeStops["5699"]!, t: [0, 79, 103, 143, 351, 407, 485, 528, 608, 665, 867, 900],
                                                       starts: ["S": [45000, 46800]])]])
        XCTAssertEqual(StationTimes.scheduledAt(tt, rid: "5699", stopId: "138836", now: T0), mid + 45000 + 867, "the 12:30 trip at Midway Plaisance, 12:44 PM")
        XCTAssertEqual(StationTimes.scheduledAt(tt, rid: "5699", stopId: "67600", now: T0), mid + 46800 + 143, "the 12:30 trip passed it: the 1:00 trip")
        XCTAssertEqual(StationTimes.scheduledAt(tt, rid: "5699", stopId: "67598", now: T0), mid + 45000 + 900, "the loop's end stop: the 12:30 trip arriving back")
        XCTAssertNil(StationTimes.scheduledAt(nil, rid: "5699", stopId: "67600", now: T0), "not loaded")
        XCTAssertNil(StationTimes.scheduledAt(tt, rid: "1075", stopId: "67600", now: T0), "route not in it")
        XCTAssertNil(StationTimes.scheduledAt(tt, rid: "5699", stopId: "zzz", now: T0), "stop not on it")
        XCTAssertNil(StationTimes.scheduledAt(tt, rid: "5699", stopId: "67600", now: mid + 86400 * 400), "nothing in the next 4 hours past the timetable's services")
    }

    /// Live, est. and Scheduled words, the VoiceOver sentence and one place for the words (web timeWords).
    func testWords() {
        XCTAssertEqual([StationTimes.Words.est, StationTimes.Words.sched, StationTimes.Words.estSay, StationTimes.Words.schedSay,
                        StationTimes.Words.notLive, StationTimes.Words.notLiveSay],
                       ["est.", "Scheduled", "estimated", "scheduled, not live", "Not live", "not live"])
        let notes = [StationTimes.Notes.live, StationTimes.Notes.est, StationTimes.Notes.sched]
        XCTAssertTrue(StationTimes.Notes.est.hasPrefix("est. = ") && StationTimes.Notes.sched.hasPrefix("Scheduled = "))
        XCTAssertTrue(notes.allSatisfy { $0.range(of: "[\u{2013}\u{2014}]|\u{00B7}.*\u{00B7}", options: .regularExpression) == nil }, "no dash characters, no stacked dots")
        let T = 1_800_000_000.0, en = Locale(identifier: "en_US")
        func w(_ dt: Double, _ k: StationTimes.Kind, away: Int? = nil, stale: Bool = false) -> StationTimes.Shown? {
            StationTimes.words(t: T + dt, kind: k, now: T, stale: stale, away: away, locale: en)
        }
        typealias Sh = StationTimes.Shown
        XCTAssertEqual(w(190, .live), Sh(text: "3 min", tag: "", say: "in 3 min", now: false, far: false))
        XCTAssertEqual(w(20, .live), Sh(text: "Now", tag: "", say: "now", now: true, far: false))
        XCTAssertEqual(w(190, .live, stale: true), Sh(text: "~3 min", tag: "", say: "in about 3 min", now: false, far: false))
        XCTAssertEqual(w(1800, .live)?.text, "30 min", "a live time far ahead stays a time")
        XCTAssertEqual(w(310, .est, away: 3), Sh(text: "~5 min", tag: "est.", say: "in about 5 min, estimated", now: false, far: false))
        XCTAssertEqual(w(10, .est)?.text, "~1 min", "an estimate never says Now")
        XCTAssertEqual(w(Double(StationTimes.estMaxMin * 60 + 59), .est, away: 4)?.text, "~\(StationTimes.estMaxMin) min", "up to estMaxMin: minutes")
        XCTAssertEqual(w(Double(StationTimes.estMaxMin * 60 + 60), .est, away: 4),
                       Sh(text: "4 stops away", tag: "Not live", say: "4 stops away, not live", now: false, far: true), "past it: stops away, not live")
        XCTAssertNil(w(1800, .est), "past it without a stop count: nothing")
        let a0 = StationTimes.awayWords(0)
        XCTAssertEqual([a0.text, a0.say, StationTimes.awayWords(1).text, StationTimes.awayWords(7).text],
                       ["Heading here", "a bus is heading here", "1 stop away", "7 stops away"])
        XCTAssertEqual([Double(StationTimes.estMaxMin), StationTimes.estRideScale, StationTimes.estEarlyS], [10, 1, 0], "interim tuning (lead 2026-11-20) until E33's values")
        let c = TimeFmt.clock(T + 3600, locale: en)
        XCTAssertEqual(w(3600, .sched), Sh(text: c, tag: "Scheduled", say: "scheduled \(c), not live", now: false, far: false))
        XCTAssertNil(StationTimes.words(t: .nan, kind: .live, now: T))
        // a station row's words take its stop count
        let row = StationTimes.StationTime(rid: "R", t: T + 1800, kind: .est, away: 6)
        XCTAssertEqual(StationTimes.words(row, now: T, locale: en)?.text, "6 stops away")
    }

    /// A bus's own live time just after its estimate is the same visit: one row, Passio's time (web core-eta.js, 2026-11-30).
    func testSameVisitOneRow() {
        let T = 1_800_000_000.0
        let raw: [(String, Double)] = [("a", 41.78), ("b", 41.79), ("c", 41.8)]
        let S = StaticData(stops: Dictionary(uniqueKeysWithValues: raw.map { ($0.0, Stop(id: $0.0, name: $0.0, lat: $0.1, lon: -87.6)) }),
                           routeStops: ["5703": ["a", "b", "c"]])
        var L = LiveState()
        L.buses = [VehiclePosition(vehicle: .init(id: "v1", label: "1"), latitude: 41.785, longitude: -87.6, trip: .init(tripId: "cur", routeId: "5703"),
                                   timestamp: T, stopId: "b")]
        // Passio files the bus's time at its next stop under its NEXT trip (seq 1), so busTimes estimates that stop
        L.trips = [TripUpdate(trip: .init(tripId: "cur", routeId: "5703"), vehicle: .init(id: "v1"),
                              stopTimeUpdates: [StopTimeUpdate(stopId: "a", stopSequence: 1, arrival: T - 10)]),
                   TripUpdate(trip: .init(tripId: "next", routeId: "5703"), vehicle: .init(id: "v1"),
                              stopTimeUpdates: [StopTimeUpdate(stopId: "b", stopSequence: 2, arrival: T + 50), StopTimeUpdate(stopId: "c", stopSequence: 3, arrival: T + 700)])]
        let rows = StationTimes.stationTimes(S, L, stopId: "b", now: T, ride: { _, _, _ in 1 })
        XCTAssertEqual(rows.map { "\($0.kind.rawValue) \($0.vehicleId ?? "") \(Int($0.t - T))" }, ["live v1 50"], "one row for the bus: its live time")
        XCTAssertEqual(StationTimes.sameVisitS, 180)
    }

    // MARK: - the per-line rule (lead decision 2026-11-30, RouteKnower E34b; web core-eta.js, the same cases)

    func testPerLineTable() {
        XCTAssertEqual(StationTimes.estLineScale, ["4346": 1, "1078": 1, "5703": 1, "5704": 0.7],
                       "53rd Street Express, Central, Midway Metra at 1; Downtown Campus Connector at 0.7")
        XCTAssertEqual(["4346", "1078", "5703", "5704"].map { StationTimes.estMinutes($0) }, [true, true, true, true])
        let others: [String?] = ["1075", "1076", "1077", "5699", "6126", "5700", "5701", "5702", "5715", "5716", "9536", "12345", nil, ""]
        XCTAssertEqual(others.map { StationTimes.estMinutes($0) }, Array(repeating: false, count: others.count), "every other line, and any line not listed: no minutes")
        XCTAssertEqual([StationTimes.lineRideScale("5704"), StationTimes.lineRideScale("4346"), StationTimes.lineRideScale("1075"), StationTimes.lineRideScale("nope")],
                       [0.7, 1, StationTimes.estRideScale, StationTimes.estRideScale])
    }

    func testPerLineWords() {
        let T = 1_800_000_000.0
        func w(_ rid: String?, _ min: Double, _ away: Int?, _ k: StationTimes.Kind = .est) -> [String] {
            guard let x = StationTimes.words(t: T + min * 60, kind: k, now: T, away: away, rid: rid) else { return ["nil"] }
            return [x.text, x.tag, x.far ? "far" : ""]
        }
        XCTAssertEqual(w("1075", 2, 1), ["1 stop away", "Not live", "far"], "North at 2 min: no minutes")
        XCTAssertEqual(w("6126", 1, 0), ["Heading here", "Not live", "far"], "Apostolic/Drexel, its next stop")
        XCTAssertEqual(w("9536", 3, 2), ["2 stops away", "Not live", "far"], "a line not in the table")
        XCTAssertEqual(w("4346", 5, 2), ["~5 min", "est.", ""], "53rd Street Express keeps minutes")
        XCTAssertEqual(w("5704", 4, 1), ["~4 min", "est.", ""], "the Downtown Campus Connector keeps minutes")
        XCTAssertEqual(w("4346", Double(StationTimes.estMaxMin + 3), 6), ["6 stops away", "Not live", "far"], "past estMaxMin: words on a listed line too")
        XCTAssertEqual(w("1075", 2, nil, .live), ["2 min", "", ""], "Passio's real (non-filler) times are unchanged")
        XCTAssertEqual(w("1075", 2, nil), ["nil"], "no minutes and no stop count: nothing")
        XCTAssertEqual([StationTimes.estFar(kind: .est, t: T + 120, rid: "1075", now: T), StationTimes.estFar(kind: .est, t: T + 120, rid: "4346", now: T),
                        StationTimes.estFar(kind: .est, t: T + 120, rid: nil, now: T)], [true, false, false], "a row without a line goes by estMaxMin alone")
        func est(_ rid: String, _ min: Double, _ away: Int) -> StationTimes.StationTime { .init(rid: rid, t: T + min * 60, kind: .est, away: away) }
        XCTAssertEqual(StationTimes.list([est("1075", 2, 1), est("1075", 5, 3), est("4346", 4, 2), est("4346", 6, 3)], now: T).map { "\($0.rid) \(Int(($0.t - T) / 60))" },
                       ["1075 2", "4346 4", "4346 6"], "a no-minutes line: one stops-away row in a list")
    }

    /// The Downtown Campus Connector's ride scale 0.7 shortens its estimates; the table is the one place.
    func testPerLineRideScale() {
        let T = 1_800_000_000.0
        let raw: [(String, Double)] = [("a", 41.78), ("b", 41.79), ("c", 41.8), ("d", 41.81)]
        let S = StaticData(stops: Dictionary(uniqueKeysWithValues: raw.map { ($0.0, Stop(id: $0.0, name: $0.0, lat: $0.1, lon: -87.6)) }),
                           routeStops: ["5704": ["a", "b", "c", "d"], "4346": ["a", "b", "c", "d"]])
        func bus(_ rid: String) -> VehiclePosition {
            VehiclePosition(vehicle: .init(id: "v" + rid, label: "1"), latitude: 41.79, longitude: -87.6, trip: .init(tripId: "t" + rid, routeId: rid), timestamp: T, stopId: "b")
        }
        let ten: StationTimes.Ride = { _, _, _ in 10 }   // the timetable: 10 min between stops
        func mins(_ rid: String) -> [String] { StationTimes.busTimes(S, LiveState(), bus: bus(rid), now: T, ride: ten).map { "\($0.stopId) \(Int((($0.t - T) / 60).rounded()))" } }
        XCTAssertEqual(mins("4346"), ["b 0", "c 10", "d 20"], "scale 1: the timetable's minutes")
        XCTAssertEqual(mins("5704"), ["b 0", "c 7", "d 14"], "scale 0.7")
        StationTimes.lineScaleOverride = ["5704": 1]
        defer { StationTimes.lineScaleOverride = nil }
        XCTAssertEqual(mins("5704"), ["b 0", "c 10", "d 20"], "the table is the one place: at 1 the same as the 53rd")
    }

    /// Every station of the three lines gets a time; 53rd Street Express no longer shows one minute at many stops.
    func testEveryStationATime() {
        let L = EtaFix.live()
        for rid in ["4346", "6126", "5699"] {
            let ids = uniq(EtaFix.routeStops[rid]!)
            XCTAssertTrue(ids.allSatisfy { !at(L, $0, routeId: rid).isEmpty }, "\(rid): a time at every station")
        }
        let ids = uniq(EtaFix.routeStops["4346"]!)
        let mins = ids.map { id in Int(floor((at(L, id, routeId: "4346")[0].t - NOW) / 60)) }
        let most = Dictionary(grouping: mins, by: { $0 }).values.map(\.count).max() ?? 0
        XCTAssertLessThanOrEqual(most, 2, "at most two stations share a minute (was 14 at one): \(mins)")
    }
}
