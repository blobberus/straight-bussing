import XCTest
@testable import StraightBussingKit

/// The posted schedule on the route page (owner 2026-12-08: "the bus schedules especially 53st are laid out in a
/// confusing way. They are also not following the posted proper schedule on the UChicago bus schedule."): Schedule.postedOf,
/// scheduleRows, untimedWindows, timesRows, untimedText, the source line, and Passio's listed hours for the display rules.
/// Port of web/tests/route-posted.js: the same cases and numbers (plus the decoding of the file, which the web leaves to
/// JSON.parse).
final class PostedScheduleTests: XCTestCase {
    static let day: [String: Any] = ["first": "16:00", "last": "24:00", "trips": 1, "buses": Array(repeating: 1, count: 24),
                                     "spans": [["16:00", "24:00"]]]
    /// service.json with one route "N" (Mondays) carrying `posted` (none when nil), decoded as the app decodes the file.
    func svc(_ posted: Any?, extra: [String: Any] = [:]) -> ServiceData {
        var route: [String: Any] = ["days": ["mon": Self.day], "exceptions": [Any]()]
        if let posted { route["posted"] = posted }
        var root = extra
        root["routes"] = ["N": route]
        let data = try! JSONSerialization.data(withJSONObject: root)
        return try! JSONDecoder().decode(ServiceData.self, from: data)
    }
    static let north: [String: Any] = [
        "days": ["mon", "tue", "wed", "thu", "fri", "sat", "sun"], "hours": [["16:00", "24:00"]], "from": "8579", "last": "23:30",
        "windows": [["from": "16:00", "to": "21:00", "every": [15, 30]] as [String: Any],
                    ["from": "21:00", "to": "24:00", "every": 30, "set": true] as [String: Any]],
        "text": "Every day, 4pm-12am"]
    /// 4:00 PM .. 8:45 PM every 15, then :00 / :30
    static let nightDeps = (0..<20).map { 960 + 15 * $0 } + [1260, 1290, 1320, 1350, 1380, 1410]
    func with(_ base: [String: Any], _ over: [String: Any]) -> [String: Any] { base.merging(over) { $1 } }
    func untimed(_ every: Int, _ max: Int?) -> Schedule.PostedWindow { .init(from: 0, to: 0, every: every, max: max) }

    func testPostedOfReadsTheBlockAsMinutesDropsJunkNilWithoutOne() throws {
        let p = try XCTUnwrap(Schedule.postedOf(svc(Self.north), "N"))
        XCTAssertEqual(p.hours, [[960, 1440]]); XCTAssertEqual(p.last, 1410); XCTAssertEqual(p.from, "8579"); XCTAssertEqual(p.days.count, 7)
        XCTAssertEqual(p.windows, [.init(from: 960, to: 1260, every: 15, max: 30, set: false), .init(from: 1260, to: 1440, every: 30, max: nil, set: true)])
        XCTAssertNil(Schedule.postedOf(svc(nil), "N"), "no posted block")
        XCTAssertNil(Schedule.postedOf(svc(["windows": [["from": "x", "to": "9:00"]]]), "N"), "no usable window")
        let odd = try XCTUnwrap(Schedule.postedOf(svc(with(Self.north, ["last": "late", "windows": [
            ["from": "06:30", "to": "22:00", "every": 25] as [String: Any], ["from": "05:40", "to": "09:40"] as [String: Any],
            ["from": "9:00", "to": "8:00", "every": 5] as [String: Any]]])), "N"))
        XCTAssertEqual(odd.windows.map { [$0.from, $0.every ?? -1, $0.set ? 1 : 0] }, [[340, -1, 0], [390, 25, 0]],
                       "sorted, a backwards window dropped, approximate pace not set")
        XCTAssertNil(odd.last)
        let other = try JSONDecoder().decode(ServiceData.self, from: JSONSerialization.data(withJSONObject: [
            "routes": ["N": ["days": [String: Any](), "posted": Self.north] as [String: Any]]]))
        XCTAssertNil(Schedule.postedOf(other, "M"), "another route")
    }

    func testJunkInThePostedBlockNeverCostsTheRouteAndAnOlderFileStillLoads() throws {
        let junks: [Any] = ["text", 5, ["windows": "x"], ["days": ["mon"]]]
        for junk in junks {
            let s = svc(junk)
            XCTAssertNotNil(s.routes["N"], "\(junk): the route still loads")
            XCTAssertNil(Schedule.postedOf(s, "N"), "\(junk)")
        }
        // bad fields alone are dropped (as the web's postedOf reads them), the rest kept
        let p = try XCTUnwrap(Schedule.postedOf(svc([
            "days": ["mon", 3, "xyz"] as [Any], "hours": [["07:00"], [7, 8], ["07:00", "18:00"]] as [Any], "last": 1800, "from": 8596,
            "text": ["no"],
            "windows": [5, ["from": "07:00", "to": "08:00", "every": "30", "set": "yes"] as [String: Any],
                        ["from": "08:00", "to": "10:30", "every": [15], "set": true] as [String: Any],
                        ["from": "10:30", "to": "18:00", "every": [30, 15]] as [String: Any],
                        ["from": "18:00", "to": "19:00", "every": 2.5] as [String: Any]] as [Any]]), "N"))
        XCTAssertEqual(p.days, ["mon"]); XCTAssertEqual(p.hours, [[420, 1080]]); XCTAssertNil(p.last); XCTAssertEqual(p.from, ""); XCTAssertEqual(p.text, "")
        XCTAssertEqual(p.windows, [.init(from: 420, to: 480), .init(from: 480, to: 630), .init(from: 630, to: 1080), .init(from: 1080, to: 1140)],
                       "no pace from junk: the timetable's")
        // the page's address and check date at the top level; a file from before 2026-12-08 has none
        let top = svc(Self.north, extra: ["posted": ["source": "https://safety-security.uchicago.edu/en/transportation/shuttle-services", "checked": "2026-12-08"]])
        XCTAssertEqual(top.posted, .init(source: "https://safety-security.uchicago.edu/en/transportation/shuttle-services", checked: "2026-12-08"))
        XCTAssertNil(svc(Self.north).posted, "an older service.json")
        XCTAssertEqual(svc(Self.north, extra: ["posted": ["source": 5]]).posted, .init(source: "", checked: ""))
        let old = try JSONDecoder().decode(RouteService.self, from: Data(#"{"days":{"mon":{"first":"07:00","last":"18:00"}},"exceptions":[]}"#.utf8))
        XCTAssertNil(old.posted)
        XCTAssertNil(Schedule.postedOf(ServiceData(routes: ["N": old]), "N"))
    }

    func testScheduleRowsFollowThePostedWindowsTimeRangeFirst() {
        let rows = Schedule.scheduleRows(Schedule.postedOf(svc(Self.north), "N"), Self.nightDeps).map { Schedule.headwayLine($0, clock: Schedule.clockMin) }
        XCTAssertEqual(rows.map { [$0.when, $0.text, $0.say] }, [
            ["4:00 to 9:00 PM", "Every 15 to 30 min", "Every 15 to 30 minutes, 4:00 to 9:00 PM"],
            ["9:00 PM to 12:00 AM", "Every 30 min", "Every 30 minutes, 9:00 PM to 12:00 AM"]])
        let dcc = Schedule.postedOf(svc(["hours": [["06:30", "22:00"]], "windows": [["from": "06:30", "to": "22:00", "every": 25] as [String: Any]]]), "N")
        XCTAssertEqual(Schedule.scheduleRows(dcc, [390, 415, 440]).map { Schedule.headwayLine($0).text }, ["About every 25 min"],
                       "posted 'approximately every 25 minutes'")
        let mm = Schedule.postedOf(svc(["hours": [["05:40", "09:40"], ["15:30", "18:40"]],
                                        "windows": [["from": "05:40", "to": "09:40"], ["from": "15:30", "to": "18:40"]]]), "N")
        let deps = [340, 350, 360, 370, 380, 930, 940, 950, 960, 970]
        XCTAssertEqual(Schedule.scheduleRows(mm, deps).map { Schedule.headwayLine($0).say },
                       ["Every 10 minutes, 5:40 to 6:20 AM", "Every 10 minutes, 3:30 to 4:10 PM"], "no posted pace: the timetable's, window by window")
        XCTAssertEqual(Schedule.scheduleRows(nil, [420, 450, 480, 510]).map(\.kind), [.every], "no posted schedule: the timetable's paces (hourlyHeadways)")
        XCTAssertEqual(Schedule.scheduleRows(Schedule.postedOf(svc(Self.north), "N"), []), [], "no departures that day: nothing to list")
        XCTAssertEqual(Schedule.headwayLine(.init(kind: .range, from: 960, to: 1260, min: 15, max: 30)).text, "Every 15 to 30 min")
    }

    func testTheTimesTableListsSetTimesOnlyAWindowWithAPostedPaceAndNoSetTimesIsOneRow() throws {
        let p = Schedule.postedOf(svc(Self.north), "N")
        XCTAssertEqual(Schedule.untimedWindows(p).map { [$0.from, $0.to] }, [[960, 1260]])
        let rows = Schedule.timesRows(p, Self.nightDeps)
        XCTAssertEqual(rows.map { r -> String in
            if let w = r.noteWindow { return "note \(w.from)-\(w.to)" }
            let h = r.hourRow!
            return "\(h.h): " + h.times.map { String($0) }.joined(separator: ",")
        }, ["note 960-1260", "21: 1260,1290", "22: 1320,1350", "23: 1380,1410"],
           "9:00 PM is the first set time (a departure on a window's edge belongs to the window after it)")
        XCTAssertEqual(Schedule.untimedText(try XCTUnwrap(rows[0].noteWindow)), "Every 15 to 30 min, no set times")
        XCTAssertEqual(Schedule.untimedText(untimed(25, nil)), "About every 25 min, no set times")
        let red = Schedule.postedOf(svc(["hours": [["06:30", "21:00"]], "windows": [["from": "06:30", "to": "21:00", "every": [10, 20]] as [String: Any]]]), "N")
        XCTAssertEqual(Schedule.timesRows(red, [390, 400, 1260]).map { $0.noteWindow != nil }, [true], "the last departure at the end of the only window stays inside it")
        XCTAssertEqual(Schedule.timesRows(nil, [420, 450]).map { $0.hourRow?.h }, [7], "no posted schedule: every departure by hour (hourRows)")
    }
}
