import XCTest
@testable import StraightBussingKit

/// The stop page / Current trip / My Routes row parts (web core/eta.js stationList, ui/components.js kindTag / stationWhen,
/// nearby-cards.js subText / whenSay; tests core-eta.js and views-eta.js, 2026-11-30).
final class StationRowsTests: XCTestCase {
    let T = 1_800_000_000.0
    /// The fixture's lines show minutes (the per-line rule: unlisted lines get the stops-away words; web tests `lines`).
    override func setUp() { super.setUp(); StationTimes.lineScaleOverride = ["A": 1, "B": 1, "C": 1, "R": 1] }
    override func tearDown() { StationTimes.lineScaleOverride = nil; super.tearDown() }
    func row(_ rid: String, _ min: Double, _ k: StationTimes.Kind, away: Int? = nil) -> StationTimes.StationTime {
        StationTimes.StationTime(rid: rid, t: T + min * 60, kind: k, away: away)
    }

    /// An estimate past estMaxMin only for a route with no sooner time in the list; live rows all stay.
    func testStationList() {
        let rows = [row("A", 1, .live), row("B", 2, .est, away: 1), row("A", 14, .est, away: 6), row("C", 15, .est, away: 7),
                    row("C", 18, .est, away: 9), row("B", 20, .est, away: 9), row("A", 25, .live)]
        XCTAssertEqual(StationTimes.list(rows, now: T).map { "\($0.rid) \(Int(($0.t - T) / 60))" }, ["A 1", "B 2", "C 15", "A 25"],
                       "A and B have sooner times; C keeps its first far row; live rows all stay")
        XCTAssertEqual(StationTimes.list([], now: T), [])
        XCTAssertEqual(StationTimes.list([row("S", 30, .sched)], now: T).count, 1, "a Scheduled row is no estimate")
    }

    /// The kind in words and the VoiceOver sentence of a row (web kindTag / stationWhen).
    func testKindTagAndWhen() {
        let en = Locale(identifier: "en_US")
        XCTAssertEqual([StationTimes.kindTag(row("R", 5, .est, away: 1), now: T), StationTimes.kindTag(row("R", 25, .est, away: 3), now: T),
                        StationTimes.kindTag(row("R", 5, .sched), now: T), StationTimes.kindTag(row("R", 5, .live), now: T)],
                       ["est.", "Not live", "Scheduled", ""])
        XCTAssertEqual(StationTimes.when(StationTimes.StationTime(rid: "R", t: T + 60, kind: .est, away: 0), now: T), "arrives in about 1 minute, estimated")
        XCTAssertEqual(StationTimes.when(StationTimes.StationTime(rid: "R", t: T + 10, kind: .est, away: 0), now: T), "arrives in about 1 minute, estimated", "never now")
        XCTAssertEqual(StationTimes.when(row("R", 5, .est, away: 1), now: T), "arrives in about 5 minutes, estimated")
        XCTAssertEqual(StationTimes.when(row("R", 25, .est, away: 2), now: T), "2 stops away, not live")
        XCTAssertEqual(StationTimes.when(row("R", 25, .est, away: 0), now: T), "a bus is heading here, not live")
        XCTAssertEqual(StationTimes.when(StationTimes.StationTime(rid: "R", t: T + 10, kind: .live), now: T), "arriving now")
        XCTAssertEqual(StationTimes.when(row("R", 4, .live), now: T), "arrives in 4 minutes")
        XCTAssertEqual(StationTimes.when(row("R", 1, .live), now: T), "arrives in 1 minute")
        let c = TimeFmt.clock(T + 900, locale: en)
        XCTAssertEqual(StationTimes.when(row("R", 15, .sched), now: T, locale: en), "scheduled \(c), not live")
        XCTAssertTrue(StationTimes.noMinutes(row("R", 25, .est, away: 3), now: T))
        XCTAssertTrue(StationTimes.noMinutes(row("R", 5, .sched), now: T))
        XCTAssertFalse(StationTimes.noMinutes(row("R", 5, .est, away: 1), now: T))
        XCTAssertFalse(StationTimes.noMinutes(row("R", 25, .live), now: T), "a live time far ahead stays a time")
        // a live arrival as a row
        let a = Arrival(rid: "R", t: T + 60, bus: "7", tripId: "t", vehicleId: "v")
        XCTAssertEqual(StationTimes.StationTime(a).kind, .live)
        XCTAssertEqual(StationTimes.StationTime(a).arrival, a)
    }

    /// The compact rows' second line and VoiceOver time (web nearby-cards.js subText / whenSay).
    func testRowText() {
        XCTAssertEqual(RowText.subText(long: "Red Line", tag: "", num: "Bus 2"), "Red Line \u{00B7} Bus 2")
        XCTAssertEqual(RowText.subText(long: "Red Line", tag: "est.", num: "Bus 2"), "est. \u{00B7} Red Line, Bus 2", "one middle dot at most")
        XCTAssertEqual(RowText.subText(long: "Red Line", tag: "est.", num: ""), "est. \u{00B7} Red Line")
        XCTAssertEqual(RowText.subText(long: "Red Line", tag: "", num: ""), "Red Line")
        XCTAssertEqual(RowText.whenSay(row("R", 4, .live), now: T, stale: false), "in 4 minutes")
        XCTAssertEqual(RowText.whenSay(row("R", 4, .live), now: T, stale: true), "in 4 minutes, estimate")
        XCTAssertEqual(RowText.whenSay(row("R", 1, .live), now: T, stale: false), "in 1 minute")
        XCTAssertEqual(RowText.whenSay(StationTimes.StationTime(rid: "R", t: T + 20, kind: .live), now: T, stale: false), "arriving now")
        XCTAssertEqual(RowText.whenSay(row("R", 5, .est, away: 1), now: T, stale: false), "arrives in about 5 minutes, estimated")
        XCTAssertEqual(RowText.whenSay(row("R", 25, .est, away: 3), now: T, stale: false), "3 stops away, not live")
    }
}
