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
        XCTAssertEqual(Schedule.timesRows(red, [390, 400, 1268]).map { $0.noteWindow != nil }, [true],
                       "a departure after the posted end (the Red Line's 9:08 PM at its stop) is the last window's tail, not a set time")
        XCTAssertEqual(Schedule.timesRows(red, [385, 400]).map { $0.noteWindow != nil }, [true], "one before the posted start belongs to the first window")
        XCTAssertEqual(Schedule.timesRows(p, Self.nightDeps + [1445]).last?.hourRow, Schedule.HourRow(h: 24, times: [1445]),
                       "after the end of a window with set times it is still listed (a set-time trip reaching the stop late)")
        XCTAssertEqual(Schedule.timesRows(nil, [420, 450]).map { $0.hourRow?.h }, [7], "no posted schedule: every departure by hour (hourRows)")
    }

    /// The app's table for those rows (web route.js timesTable): the window is one row, "Now: ..." inside it.
    func testRouteTextTimesTableShowsTheUntimedWindowAsOneRowAndSaysNowInsideIt() throws {
        let p = Schedule.postedOf(svc(Self.north), "N")
        var tab = Schedule.DayTab(id: "mon-sun", label: "Every day", keys: Schedule.dayKeys,
                                  day: ServiceDay(first: "16:00", last: "24:00", spans: [["16:00", "24:00"]]),
                                  today: true, yesterday: false, note: "", next: nil)
        let six = RouteText.timesTable(tab, deps: Self.nightDeps, posted: p, now: TS.utc("2026-10-12T23:00:00Z"), h24: false, clock: Schedule.clockMin)   // Mon 6 PM
        XCTAssertEqual(six.line, "Now: Every 15 to 30 min, no set times")
        XCTAssertTrue(six.rows.allSatisfy { $0.next == nil }, "inside the window with no set times 9:00 PM is not marked Next either")
        XCTAssertEqual(six.rows.map(\.hour), ["4:00 to 9:00 PM", "9 PM", "10 PM", "11 PM"])
        XCTAssertEqual([six.rows[0].untimed, six.rows[1].untimed], ["Every 15 to 30 min, no set times", nil])
        XCTAssertEqual(six.rows[0].minutes, [], "never Passio's minutes"); XCTAssertTrue(six.rows[0].now)
        XCTAssertEqual(six.rows[0].say, "4:00 to 9:00 PM, now. Every 15 to 30 minutes, no set times")
        XCTAssertEqual(six.rows[1].minutes, [":00", ":30"])
        XCTAssertEqual(Set(six.rows.map(\.id)).count, 4, "unique row ids")
        let early = RouteText.timesTable(tab, deps: Self.nightDeps, posted: p, now: TS.utc("2026-10-12T19:00:00Z"), h24: false, clock: Schedule.clockMin)   // Mon 2 PM
        XCTAssertEqual(early.line, "Buses from 4:00 PM, every 15 to 30 min, no set times", "before 4 PM the next bus is in the window with no set times, not at 9:00 PM")
        XCTAssertTrue(early.rows.allSatisfy { $0.next == nil }, "9:00 PM is not marked Next while buses come from 4 PM")
        let late = RouteText.timesTable(tab, deps: Self.nightDeps, posted: p, now: TS.utc("2026-10-13T02:15:00Z"), h24: false, clock: Schedule.clockMin)   // 9:15 PM
        XCTAssertEqual(late.line, "Next scheduled bus 9:30 PM")
        XCTAssertEqual(late.rows.first { $0.now }?.hour, "9 PM"); XCTAssertFalse(late.rows[0].now); XCTAssertEqual(late.rows[1].next, 1)
        tab.today = false
        let other = RouteText.timesTable(tab, deps: Self.nightDeps, posted: p, now: TS.utc("2026-10-12T23:00:00Z"), h24: false, clock: Schedule.clockMin)
        XCTAssertEqual(other.line, ""); XCTAssertTrue(other.rows.allSatisfy { !$0.now && $0.next == nil }, "no marks on another day")
    }

    func testTheSourceLineAndTheDisclaimerSayWhereTheScheduleComesFromOnlyTheUniversitysPageIsLinked() {
        let p = Schedule.postedOf(svc(Self.north), "N")
        let page = "https://safety-security.uchicago.edu/en/transportation/shuttle-services"
        let good = RouteText.sourceFoot(ServiceData(posted: .init(source: page, checked: "2026-12-08")), posted: p)
        XCTAssertEqual(good.url?.absoluteString, page)
        XCTAssertEqual(good.linkText, "posted schedule"); XCTAssertTrue(good.text.contains(good.linkText))
        XCTAssertEqual(good.text, "Hours and how often: the University's posted schedule (checked Dec 8, 2026). Bus counts and exact times: Passio's timetable within those hours. Live service may differ.")
        XCTAssertTrue(good.text.hasPrefix("Hours and how often: the University's ") && good.text.contains("Passio's timetable"))
        let bad = RouteText.sourceFoot(ServiceData(posted: .init(source: "https://evil.example/x", checked: "soon")), posted: p)
        XCTAssertNil(bad.url); XCTAssertFalse(bad.text.contains("checked"), "any other address: no link; a bad date: none shown")
        XCTAssertNil(RouteText.sourceFoot(ServiceData(posted: .init(source: "https://safety-security.uchicago.edu/\"><img>", checked: "")), posted: p).url,
                     "no markup through the address")
        for s in ["https://safety-security.uchicago.edu.evil.example/x", "http://safety-security.uchicago.edu/x",
                  "https://safety-security.uchicago.edu/x\n", "https://safety-security.uchicago.edu/x?y=1", "https://safety-security.uchicago.edu/\u{00E9}"] {
            XCTAssertNil(RouteText.postedPage(s), s)
        }
        XCTAssertEqual(RouteText.sourceFoot(ServiceData(), posted: nil).text, "Hours and bus counts come from the official published schedule. Live service may differ.")
        XCTAssertNil(RouteText.sourceFoot(ServiceData(), posted: nil).url)
        XCTAssertEqual(RouteText.headwayNote("Harper Court", posted: true),
                       "Posted schedule, times at Harper Court. Buses often don't keep to this schedule, so go by the live times when buses are running.")
        XCTAssertEqual([RouteText.isoText("2026-12-08"), RouteText.isoText("2026-13-08"), RouteText.isoText("soon"), RouteText.isoText("2026-1-8"), RouteText.isoText("2026-12-00")], ["Dec 8, 2026", "", "", "", ""])
        XCTAssertFalse((good.text + bad.text).contains { "\u{2013}\u{2014}".contains($0) }, "no dash characters")
    }

    func testRealServiceJsonCarriesThePostedSchedule() throws {
        let svc = TS.real.data.service
        let src = try XCTUnwrap(svc.posted)
        XCTAssertNotNil(RouteText.postedPage(src.source), src.source)
        XCTAssertFalse(RouteText.isoText(src.checked).isEmpty, src.checked)
        let x = try XCTUnwrap(Schedule.postedOf(svc, "4346"))   // 53rd Street Express
        XCTAssertEqual(x.days, ["mon", "tue", "wed", "thu", "fri"])
        XCTAssertEqual(x.windows.map { [$0.from, $0.to, $0.every ?? 0, $0.set ? 1 : 0] }, [[420, 480, 30, 1], [480, 630, 15, 1], [630, 1080, 30, 1]])
        XCTAssertEqual(x.last, 1080)
        XCTAssertEqual(TS.real.data.stops[x.from]?.name, "Harper Court (NE Corner)")
        var n = 0
        for rid in svc.routes.keys.sorted() where svc.routes[rid]?.posted != nil {
            XCTAssertNotNil(Schedule.postedOf(svc, rid), rid)
            n += 1
        }
        XCTAssertGreaterThan(n, 10, "most routes carry the posted schedule")
        XCTAssertEqual(StaticValidator.problems(TS.real), [], "the files still validate")
    }
}
