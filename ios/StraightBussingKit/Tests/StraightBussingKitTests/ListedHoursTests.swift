import XCTest
@testable import StraightBussingKit

/// Posted hours for riders, Passio's listed hours for the display rules tuned on them (2026-12-08; web core/schedule.js
/// isListedNow and hoursKey, the callers core/operating.js, offroute.js, idle.js, eta.js, planner.js). Port of the last
/// test in web/tests/route-posted.js, the same cases.
final class ListedHoursTests: XCTestCase {
    // Posted hours for riders, Passio's listed hours for the display rules tuned on them (2026-12-08): the 53rd's posted
    // 7 AM to 6 PM, Passio's 7:00 AM to 7:25 PM kept as "listed" (tools/build_gtfs.py posted_service).
    static let wd = ServiceDay(first: "07:00", last: "18:00", trips: 28, buses: Array(repeating: 1, count: 24), spans: [["07:00", "18:00"]],
                               listed: [["07:00", "19:25"]])
    static let express = ServiceData(routes: ["E": RouteService(days: ["mon": wd, "tue": wd, "wed": wd, "thu": wd, "fri": wd])])
    /// Wed 2026-10-14 at h:m in Chicago (CDT).
    func wed(_ h: Int, _ m: Int) -> Double { TS.utc("2026-10-14T05:00:00Z") + Double(h * 3600 + m * 60) }

    func testRidersReadThePostedHoursTheDisplayRulesReadPassiosListedHours() throws {
        let E = Self.express
        XCTAssertEqual([Schedule.isScheduledNow(E, "E", wed(17, 50)), Schedule.isScheduledNow(E, "E", wed(18, 5))], [true, false], "posted: until 6:00 PM")
        XCTAssertEqual(Schedule.scheduledUntil(E, "E", wed(17, 50)), "18:00")
        XCTAssertEqual([Schedule.isListedNow(E, "E", wed(18, 5)), Schedule.isListedNow(E, "E", wed(19, 30))], [true, false], "listed: until 7:25 PM")
        XCTAssertEqual(Idle.hoursKey(E, "E", iso: "2026-10-14", day: "wed"), "07:00-19:25", "the learned files (idle.json, service_seen.json) keep their key")
        XCTAssertEqual(OffRoute.inListedHours(E, "E", wed(18, 5)), true, "an operator detour alert still counts after the posted end")
        let routes = ["E": Route(id: "E")]
        let bus = VehiclePosition.on("E", id: "v", trip: "t", ts: wed(18, 5), lat: 41.8, lon: -87.6)
        XCTAssertTrue(Operating.isOperating(bus, .init(routes: routes, service: E, trips: [], feedTs: wed(18, 5), now: wed(18, 5), staticLoaded: true)),
                      "a bus finishing the 6:00 PM trip stays shown with no Passio prediction")
        let late = VehiclePosition.on("E", id: "v", trip: "t", ts: wed(19, 40), lat: 41.8, lon: -87.6)
        XCTAssertFalse(Operating.isOperating(late, .init(routes: routes, service: E, trips: [], feedTs: wed(19, 40), now: wed(19, 40), staticLoaded: true)),
                       "past Passio's listed hours with no prediction: not in service, as before")
        let plain = ServiceData(routes: ["E": RouteService(days: ["wed": ServiceDay(first: "07:00", last: "18:00", spans: [["07:00", "18:00"]])])])
        XCTAssertEqual(Schedule.isListedNow(plain, "E", wed(18, 5)), false)
        XCTAssertEqual(Idle.hoursKey(plain, "E", iso: "2026-10-14", day: "wed"), "07:00-18:00", "no listed hours: the day's own")
        XCTAssertNil(Schedule.isListedNow(ServiceData(), "E", wed(12, 0)), "no schedule data")
        // service.json's "listed" decodes; junk there never costs the day its hours
        let d = try JSONDecoder().decode(ServiceDay.self, from: Data(#"{"first":"07:00","last":"18:00","spans":[["07:00","18:00"]],"listed":[["07:00","19:25"]]}"#.utf8))
        XCTAssertEqual(d.listed, [["07:00", "19:25"]])
        let junk = try JSONDecoder().decode(ServiceDay.self, from: Data(#"{"first":"07:00","last":"18:00","listed":"x"}"#.utf8))
        XCTAssertNil(junk.listed); XCTAssertEqual(junk.last, "18:00")
        // the real 53rd Street Express: posted to 6:00 PM, Passio's listed hours to 7:25 PM
        let real = TS.real.data.service
        XCTAssertEqual(real.routes["4346"]?.days["wed"]?.listed, [["07:00", "19:25"]])
        XCTAssertEqual([Schedule.isScheduledNow(real, "4346", wed(18, 5)), Schedule.isListedNow(real, "4346", wed(18, 5))], [false, true])
    }
}
