import XCTest
@testable import StraightBussingKit

/// Port of the 2026-10-20 cases in web/tests/core-tripprogress.js (split predictions, stopTimes) and trip-view.js
/// (minutes to every upcoming station, counting up along the stops).
final class TripStopTimesTests: XCTestCase {
    let NOW = TripFix.NOW

    func testSplitPredictionsTheBusesNextTripLendsTheLaterStopsTheirLiveTimes() {
        // Passio: bus v101 has 2 stops left on tR1, the rest of your ride is on its next trip tR1b; another bus v999 on tR1b too
        let s = TripFix.Scene(journey: TripFix.journeyR(), live: TripFix.live([TripFix.bus("v101", "101", "R", "tR1", "A0", "A1", 0.5)], [
            TripFix.trip("tR1", "R", "v101", "101", [("A1", 90), ("A2", 200)]),
            TripFix.trip("tR1b", "R", "v101", "101", [("A3", 300), ("A4", 420), ("A5", 520), ("A6", 600), ("A7", 720)]),
            TripFix.trip("tR1b", "R", "v999", "999", [("A5", 30), ("A6", 60), ("A7", 90)]),
        ]), user: nil)
        let b = TripFix.follow(s).busLegs[0]
        XCTAssertEqual(b.stops.map(\.eta), [NOW + 90, NOW + 200, NOW + 300, NOW + 420, NOW + 520, NOW + 600, NOW + 720], "every stop has its live time")
        XCTAssertTrue(b.boardLive); XCTAssertTrue(b.alightLive); XCTAssertEqual(b.alightEta, NOW + 720, "the alighting time is live, not planned")
    }

    /// Web 5bff1b02 (2026-11-20): Passio's filler is no live time on the trip timeline (that stop is left to stopTimes);
    /// the head of the run keeps its time.
    func testFillerIsNoLiveTimeOnTheTripTimeline() throws {
        var s = TripFix.scene("walk")
        let i = try XCTUnwrap(s.live.trips.firstIndex { $0.trip.tripId == "tR1" })
        let ups = s.live.trips[i].stopTimeUpdates
        let t4 = try XCTUnwrap(ups.first { $0.stopId == "A4" }?.arrival), k5 = try XCTUnwrap(ups.firstIndex { $0.stopId == "A5" })
        s.live.trips[i].stopTimeUpdates[k5].arrival = t4 + 2
        s.live.trips[i].stopTimeUpdates[k5].departure = t4 + 2
        s.live.trips[i].stopTimeUpdates[k5].filler = true   // as the feed parser marks it (StationTimes.markFiller)
        let b = TripFix.follow(s).busLegs[0]
        XCTAssertNil(try XCTUnwrap(b.stops.first { $0.id == "A5" }).eta, "no live time at A5")
        XCTAssertEqual(try XCTUnwrap(b.stops.first { $0.id == "A4" }).eta, t4, "the head keeps its live time")
        XCTAssertTrue(b.boardLive); XCTAssertTrue(b.alightLive)
    }

    /// Web core-tripprogress.js matchTimes: the largest set in both stop and time order; ties keep the earliest times.
    func testMatchTimesLargestSetInStopAndTimeOrder() {
        func u(_ id: String, _ t: Double) -> TripFollow.Entry { TripFollow.Entry(id: id, t: t) }
        func m(_ ids: [String], _ ups: [TripFollow.Entry], from: Int = 0, may: ((Int, TripFollow.Entry) -> Bool)? = nil,
               cost: ((Int, TripFollow.Entry) -> Double)? = nil) -> [Double?] {
            TripFollow.matchTimes(ids, ups, from: from, may: may, cost: cost)
        }
        XCTAssertEqual(m(["a", "b", "c"], [u("b", 20), u("a", 10), u("c", 30)]), [10, 20, 30], "sorted by time")
        // 2026-11-20 1 PM, bus 4318: its next lap's time at its very next stop (a) came last in time
        XCTAssertEqual(m(["a", "b", "c", "d"], [u("b", 9), u("c", 36), u("d", 46), u("a", 1835)]), [nil, 9, 36, 46], "three in order beat the one")
        XCTAssertEqual(m(["a", "b", "c"], [u("c", 183), u("b", 457)]), [nil, nil, 183], "a tie: the earlier entry wins")
        XCTAssertEqual(m(["a", "b", "c"], [u("c", 183), u("b", 457)], cost: { _, x in x.id == "c" ? 2 : 0.1 }), [nil, 457, nil], "a tie: the cheaper one wins")
        XCTAssertEqual(m(["a", "b", "c"], [u("b", 9), u("c", 30), u("a", 99)], cost: { _, _ in 5 }), [nil, 9, 30], "cost never beats a larger set")
        XCTAssertEqual(m(["a", "b", "a"], [u("a", 10), u("a", 50)]), [10, nil, 50], "a stop listed twice")
        XCTAssertEqual(m(["a", "b"], [u("a", 10), u("b", 20)], from: 1), [nil, 20], "from")
        XCTAssertEqual(m(["a", "b", "c"], [u("b", 9), u("c", 30)], may: { k, _ in k != 2 }), [nil, 9, nil], "may: an entry kept off a stop")
        XCTAssertEqual(m([], [u("a", 1)]), [])
        XCTAssertEqual(m(["a"], []), [nil])
    }

    func leg(_ etas: [Double?], _ states: [TripFollow.StopState]? = nil, board: Int, alight: Int, vehicle: TripFollow.Vehicle? = nil,
             boardEta: Double? = nil, rideMin: Double? = nil) -> TripFollow.BusStep {
        var l = TripFollow.BusStep(rid: "R", boardId: "b", boardName: "b", alightId: "e", alightName: "e")
        let ids = ["a", "b", "c", "d", "e"]
        l.stops = etas.enumerated().map { i, e in
            TripFollow.StopRow(id: ids[i], name: ids[i], role: .ride, state: states?[i] ?? .upcoming, eta: e)
        }
        l.boardIdx = board; l.alightIdx = alight; l.vehicle = vehicle; l.boardEta = boardEta; l.boardLive = false; l.rideMin = rideMin
        return l
    }
    func veh(_ idx: Int, frac: Double = 0.5, at: Bool = false, behind: Int = 0, nextId: String = "b", prevId: String? = nil) -> TripFollow.Vehicle {
        TripFollow.Vehicle(id: "v", label: "1", tripId: nil, how: .trip, idx: idx, behind: behind, beyond: 0, frac: frac, at: at,
                           pos: idx < 0 ? -1 : Double(idx) - 1 + frac, nextId: nextId, nextName: nextId, prevId: prevId, prevName: nil,
                           lat: nil, lon: nil, seen: NOW, stale: false)
    }
    func rows(_ ids: [String]) -> [TripFollow.StopRow] {
        ids.map { TripFollow.StopRow(id: $0, name: $0, role: .ride, state: .upcoming, eta: nil) }
    }

    func testStopTimesLiveElseScaledOrAddedScheduleRideNeverBackInTime() {
        let ix = ["a": 0, "b": 1, "c": 2, "d": 3, "e": 4]
        let ride: (String, String) -> Double? = { x, y in Double(ix[y]! - ix[x]!) }   // 1 min a stop
        let out = TripFollow.stopTimes(leg([nil, NOW + 60, nil, NOW + 300, nil], [.passed, .next, .upcoming, .upcoming, .upcoming],
                                           board: 1, alight: 4, vehicle: veh(1), rideMin: 8), now: NOW, ride: ride)
        XCTAssertNil(out[0], "passed")
        XCTAssertEqual(out[1], .init(t: NOW + 60, est: false, src: .live))
        XCTAssertEqual(out[2], .init(t: NOW + 180, est: true, src: .schedule), "between two live times: scaled by the scheduled ride")
        XCTAssertEqual(out[3], .init(t: NOW + 300, est: false, src: .live))
        XCTAssertEqual(out[4], .init(t: NOW + 360, est: true, src: .schedule), "after the last live time: plus the ride from there")
        let back = TripFollow.stopTimes(leg([nil, NOW + 300], board: 0, alight: 1), now: NOW, ride: ride)
        XCTAssertEqual(back[0], .init(t: NOW + 240, est: true, src: .schedule), "before the first live time: counted back from it")
        let pos = TripFollow.stopTimes(leg([nil, nil, nil], board: 1, alight: 2, vehicle: veh(1)), now: NOW, ride: ride)
        XCTAssertEqual(pos.map { $0?.t }, [nil, NOW + 30, NOW + 90], "no live time: from where the bus is (half way to its next stop)")
        let plan = TripFollow.stopTimes(leg([nil, nil, nil], board: 0, alight: 2, boardEta: NOW + 120, rideMin: 6), now: NOW)
        XCTAssertEqual(plan.map { $0?.t }, [NOW + 120, NOW + 300, NOW + 480], "no live bus, no schedule: the plan's boarding time plus its minutes per stop")
        XCTAssertEqual(plan[1]?.src, .plan)
        let unknown = TripFollow.stopTimes(leg([nil, nil, nil], board: 0, alight: 2, boardEta: NOW + 120, rideMin: 6), now: NOW, ride: { _, _ in nil })
        XCTAssertEqual(unknown.map { $0?.t }, [NOW + 120, NOW + 300, NOW + 480], "a route without schedule data (ride nil) falls back to the plan, never 0 min")
        let never = TripFollow.stopTimes(leg([NOW - 100, nil], board: 0, alight: 1), now: NOW, ride: { _, _ in 0 })
        XCTAssertEqual(never.map { $0?.t }, [NOW, NOW], "never earlier than now or the stop before")
        XCTAssertEqual(TripFollow.stopTimes(leg([nil, nil], board: 0, alight: 1), now: NOW).map { $0?.t }, [nil, nil], "nothing to go on: nothing shown")
        // 2026-10-20, Central to Vue53: no Passio predictions at all and the bus 2 stops before the first listed stop
        let far = ["x": -2, "y": -1, "a": 0, "b": 1, "c": 2]
        let rideFar: (String, String) -> Double? = { p, q in Double(far[q]! - far[p]!) }
        var b1 = leg([nil, nil, nil], board: 0, alight: 2)
        b1.vehicle = veh(-1, frac: 0.5, at: false, behind: 2, nextId: "y", prevId: "x")
        let behind = TripFollow.stopTimes(b1, now: NOW, ride: rideFar)
        XCTAssertEqual(behind.map { $0?.t }, [NOW + 90, NOW + 150, NOW + 210], "bus before the list: from its next stop along the route")
        XCTAssertTrue(behind.allSatisfy { $0?.est == true }, "estimates")
        var b2 = leg([nil, nil, nil], board: 0, alight: 2, rideMin: 4)
        b2.vehicle = veh(-1, at: true, behind: 2, nextId: "y", prevId: "x")
        XCTAssertEqual(TripFollow.stopTimes(b2, now: NOW, ride: { _, _ in nil }).map { $0?.t }, [NOW + 240, NOW + 360, NOW + 480],
                       "no schedule data: the plan's 2 min a stop from the bus's stop")
        // a loop listed past the bus's own stop: the minutes keep counting round the lap (a direct ride would take the short way)
        let loop = ["p", "q", "r", "s"]
        let rideLoop: (String, String) -> Double? = { x, y in Double((loop.firstIndex(of: y)! - loop.firstIndex(of: x)! + 4) % 4) }
        var lap = TripFollow.BusStep(rid: "L", boardId: "p", boardName: "p", alightId: "r", alightName: "r")
        lap.stops = rows(["r", "s", "p", "q", "r"]); lap.boardIdx = 2; lap.alightIdx = 4
        lap.vehicle = veh(-1, at: true, behind: 1, nextId: "q", prevId: "p")
        XCTAssertEqual(TripFollow.stopTimes(lap, now: NOW, ride: rideLoop).map { $0.map { ($0.t - NOW) / 60 } }, [1, 2, 3, 4, 5], "counts up round the lap")
    }

    /// Web 5bff1b02 (2026-11-20): before the first live time, with the bus placed, a stop is scaled between where the bus is
    /// now and that time by the scheduled ride (counting back from it put the nearer stops all at "now").
    func testStopTimesBeforeTheFirstLiveTimeScaledFromTheBus() {
        let ride: (String, String) -> Double? = { _, _ in 1 }   // 1 min a stop
        let out = TripFollow.stopTimes(leg([nil, nil, nil, NOW + 600], board: 0, alight: 3, vehicle: veh(0, frac: 0.5, prevId: "z")), now: NOW, ride: ride)
        // from the bus: 0.5, 1.5, 2.5, 3.5 scheduled minutes; Passio says 10 min to d: each stop gets its share
        XCTAssertEqual(out.map { $0.map { Int(($0.t - NOW).rounded()) } }, [86, 257, 429, 600], "spread over the 10 min, not counted back from d")
        XCTAssertTrue(out.prefix(3).allSatisfy { $0?.est == true && $0?.src == .schedule })
        XCTAssertEqual(out[3]?.est, false)
        let early = TripFollow.stopTimes(leg([nil, nil, NOW + 20], board: 0, alight: 2, vehicle: veh(0, at: true)), now: NOW, ride: ride)
        XCTAssertEqual(early.map { $0.map { $0.t - NOW } }, [0, 10, 20], "a live time sooner than the schedule: scaled down, never before now")
        let past = TripFollow.stopTimes(leg([nil, NOW - 10], board: 0, alight: 1, vehicle: veh(0, at: true)), now: NOW, ride: ride)
        XCTAssertEqual(past.map { $0?.t }, [NOW, NOW], "a live time just past: counted back and held at now")
        // its next stop gets no estimate when there is no ride time to it at all (web: lead == null and r == 0)
        let none = TripFollow.stopTimes(leg([nil, nil], board: 0, alight: 1, vehicle: veh(0)), now: NOW, ride: { _, _ in nil })
        XCTAssertEqual(none.map { $0?.t }, [nil, nil])
    }

    /// "N min" / "Now" / "~N min" (web trip-view.js /^(Now|~?\d+ min)$/).
    func minutes(_ s: String) -> Int? {
        if s == "Now" { return 0 }
        guard s.hasSuffix(" min") else { return nil }
        return Int(s.dropLast(4).drop { $0 == "~" })
    }

    func testMinutesToEveryUpcomingStationRightOfItsNameCountingUp() {
        for id in ["walk", "waiting", "onbus", "schedule", "stale"] {
            let p = TripFix.follow(TripFix.scene(id))
            let late = p.stale != .fresh
            for leg in p.busLegs where leg.state != .done {
                let shown = TripText.shownStops(leg).stops, tm = TripText.stopTimes(leg, now: NOW)
                XCTAssertEqual(tm.count, shown.count, id)
                for (k, s) in shown.enumerated() {
                    let e = TripText.stopEta(s, tm[k], now: NOW, late: late)
                    if s.state == .passed { XCTAssertEqual(e.text, "Passed", id) }
                    else { XCTAssertNotNil(minutes(e.text), "\(id): \(s.name) shows minutes (\(e.text))") }
                }
            }
        }
        let walk = TripFix.follow(TripFix.scene("walk")).busLegs[0], wt = TripText.stopTimes(walk, now: NOW)
        XCTAssertTrue(zip(walk.stops, wt).allSatisfy { s, t in s.state == .passed || t?.est == false }, "live times carry no est. tag")
        let sc = TripFix.follow(TripFix.scene("schedule")).busLegs[0], st = TripText.stopTimes(sc, now: NOW)
        let m = zip(sc.stops, st).compactMap { s, t -> Int? in
            s.state == .passed ? nil : minutes(TripText.stopEta(s, t, now: NOW, late: false).text)
        }
        XCTAssertTrue(st.allSatisfy { $0?.est != false }, "plan times are estimates")
        XCTAssertTrue(zip(m, m.dropFirst()).allSatisfy { $0 < $1 }, "minutes count up along the stops: \(m)")
        XCTAssertEqual(TripText.estText(NOW + 10, now: NOW), "~1 min", "an estimate never says Now")
    }
}
