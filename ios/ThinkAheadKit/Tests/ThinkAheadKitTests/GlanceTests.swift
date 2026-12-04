import XCTest
@testable import ThinkAheadKit

/// The glance behind the widget and the complication (roadmap #34).
final class GlanceTests: XCTestCase {
    private var cal: Calendar = {
        var c = Calendar(identifier: .gregorian)
        c.timeZone = TimeZone(identifier: "America/Denver")!
        return c
    }()
    private let day = 864e5

    /// dueFrom agrees with Rules.due at every moment: false just before, true from it on (both rules, misses and solves).
    func testDueFromAgreesWithDue() {
        let t = 1795028400000.0                                   // 2026-11-18 12:00 in Denver
        for rec: [Double] in [[1, 0, 0, t], [2, 1, 1, t], [3, 1, 2, t], [5, 1, 4, t], [1, 0, 0, t + 15 * 3600e3]] {
            guard let from = Rules.dueFrom(rec, calendar: cal) else { return XCTFail("no dueFrom for \(rec)") }
            XCTAssertFalse(Rules.due(rec, at: from - 1, calendar: cal), "\(rec) before")
            XCTAssertTrue(Rules.due(rec, at: from, calendar: cal), "\(rec) at")
            XCTAssertTrue(Rules.due(rec, at: from + 40 * day, calendar: cal), "\(rec) long after")
        }
        let miss: [Double] = [0, t], solved: [Double] = [1, t]
        let from = Rules.missDueFrom(miss, calendar: cal)!
        XCTAssertFalse(Rules.missDue(miss, at: from - 1, calendar: cal))
        XCTAssertTrue(Rules.missDue(miss, at: from, calendar: cal))
        XCTAssertNil(Rules.missDueFrom(solved, calendar: cal))
        XCTAssertNil(Rules.dueFrom([1, 0], calendar: cal))
    }

    /// A miss comes due at the next midnight where the watch is, even across the change from summer time (1 Nov 2026).
    func testMissIsDueAtNextMidnight() {
        let t = 1793500200000.0                                   // 2026-10-31 20:30 MDT
        let from = Rules.dueFrom([1, 0, 0, t], calendar: cal)!
        XCTAssertEqual(from, 1793512800000)                       // 2026-11-01 00:00 MDT (06:00 UTC)
        XCTAssertEqual(Rules.dueFrom([1, 0, 0, from + 1], calendar: cal), 1793602800000)   // 2 Nov 00:00 MST: a 25-hour day
    }

    func testWatchGlanceCountsUpOnTime() {
        let now = 1795028400000.0                                 // 18 Nov 12:00
        let tactic: [[Double]] = [[0, now - 3 * day], [1, now - day], [0, now - 3600e3]]   // one due now, one tomorrow, a solve
        let blind: [[Double]] = [[1, 1, 1, now - 2 * day], [1, 0, 0, now - 2 * day], [1, 1, 2, now - 8 * day]]
        let g = Glance.watch(tactic: tactic, blind: blind, rating: 1850, now: now, calendar: cal)
        XCTAssertEqual(g.title, "Tactics 1850")
        XCTAssertEqual(g.points.first, Glance.Point(at: now, n: 3, lines: ["1 to try again", "2 Blind due"], hash: "blind"))
        // tomorrow 00:00 the second miss; 19 Nov 12:00 the 3-day review
        let midnight = 1795071600000.0
        XCTAssertEqual(g.points.map(\.at), [now, midnight, now + day])
        XCTAssertEqual(g.points.map(\.n), [3, 4, 5])
        XCTAssertEqual(g.point(at: now + 2 * 3600e3)?.n, 3)
        XCTAssertEqual(g.point(at: midnight)?.lines, ["2 to try again", "2 Blind due"])
        XCTAssertEqual(g.point(at: now + 30 * day)?.n, 5)         // after the last change, the last point holds
        XCTAssertEqual(g.dates(from: now + 1), [now + 1, midnight, now + day])
    }

    func testNothingWaiting() {
        let now = 1795028400000.0
        let g = Glance.watch(tactic: [[1, now]], blind: [[1, 1, 3, now]], rating: nil, now: now, calendar: cal)
        XCTAssertNil(g.title)
        XCTAssertEqual(g.points.first, Glance.Point(at: now, n: 0, lines: [], hash: "tactics"))
        XCTAssertEqual(g.next(after: now)?.at, now + 21 * day)
        XCTAssertEqual(g.next(after: now)?.lines, ["1 Blind due"])
    }

    func testLimitAndCompact() {
        let now = 1795028400000.0
        let blind = (1...100).map { [1, 1, 1, now - 3 * day + Double($0) * 3600e3] }     // one comes due each hour
        let g = Glance.watch(tactic: [], blind: blind, rating: 1500, now: now, limit: 10, calendar: cal)
        XCTAssertEqual(g.points.count, 10)
        XCTAssertEqual(g.points.map(\.n), Array(0...9))
        let same = Glance.Point(at: 1, n: 1, lines: ["1 drill"], hash: "#drills")
        XCTAssertEqual(Glance.compact([same, Glance.Point(at: 2, n: 1, lines: ["1 drill"], hash: "#drills")]), [same])
    }

    /// A glance made later says the same when nothing changed (no redraw asked for), not when a count did.
    func testSameForecast() {
        let now = 1795028400000.0
        let tactic: [[Double]] = [[0, now - 3600e3]], blind: [[Double]] = [[1, 1, 1, now - 2 * day]]
        let a = Glance.watch(tactic: tactic, blind: blind, rating: 1850, now: now, calendar: cal)
        let b = Glance.watch(tactic: tactic, blind: blind, rating: 1850, now: now + 600e3, calendar: cal)
        XCTAssertTrue(b.sameForecast(a, from: now + 600e3))
        XCTAssertFalse(Glance.watch(tactic: tactic, blind: blind, rating: 1858, now: now + 600e3, calendar: cal).sameForecast(a, from: now + 600e3))
        XCTAssertFalse(Glance.watch(tactic: tactic + [[0, now - 3 * day]], blind: blind, rating: 1850, now: now + 600e3, calendar: cal)
            .sameForecast(a, from: now + 600e3))
    }

    /// The iPhone's glance, as Open's page writes it (shared/native.js glance(), checked there by tests/glance.js):
    /// read, put in order, cleaned.
    func testDecodesThePagesGlance() throws {
        let json = #"""
        {"v":1,"made":1795028400000,"points":[
          {"at":1795114800000,"n":3,"lines":["2 drills","1 Blind tactic"],"hash":"#drills"},
          {"at":1795028400000,"n":2,"lines":["2 drills"],"hash":"#drills"},
          {"at":1795200000000,"n":-1,"lines":[],"hash":null}]}
        """#
        let g = try XCTUnwrap(Glance.decode(Data(json.utf8)))
        XCTAssertNil(g.title)
        XCTAssertEqual(g.points.map(\.at), [1795028400000, 1795114800000, 1795200000000])
        XCTAssertEqual(g.points.last?.n, 0)
        XCTAssertEqual(g.point(at: 1795114800001)?.lines, ["2 drills", "1 Blind tactic"])
        XCTAssertEqual(Glance.decode(g.encoded()), g)
        XCTAssertNil(Glance.decode(Data(#"{"v":2,"made":1,"points":[]}"#.utf8)))
        XCTAssertNil(Glance.decode(Data("not json".utf8)))
        XCTAssertNil(Glance.decode(Data()).flatMap { $0.point(at: 0) })
    }
}

/// The puzzle widget's puzzle (roadmap #479).
final class GlancePuzzleTests: XCTestCase {
    private let fen = "r3k3/ppp1qp2/1b1p3p/4p2r/2B1P1b1/P1PP1P2/1P4PQ/RN3R1K b q - 2 18"   // Lichess 00FF5, before e7h4

    private func glance(_ puzzle: String) -> Glance? {
        let head = ##"{"v":1,"made":1,"points":[{"at":1,"n":2,"lines":["2 drills"],"hash":"#drills"}],"puzzle":"##
        return Glance.decode(Data((head + puzzle + "}").utf8))
    }

    /// The position shown is the one you face: the setup move played, and it is the highlight.
    func testThePuzzleShowsThePositionAfterTheSetupMove() throws {
        let g = try XCTUnwrap(glance(#"{"id":"00FF5","fen":"\#(fen)","pre":"e7h4","title":"Puzzle 1","rating":1919}"#))
        let p = try XCTUnwrap(g.puzzle)
        XCTAssertEqual(p.title, "Puzzle 1"); XCTAssertEqual(p.rating, 1919)
        let pos = try XCTUnwrap(p.position)
        XCTAssertTrue(pos.board.whiteToMove, "White to move after Black's setup move")
        XCTAssertEqual(pos.board.squares[Board.square("h4")!], "q")
        XCTAssertNil(pos.board.squares[Board.square("e7")!])
        XCTAssertEqual(pos.last.map { [$0.0, $0.1] }, [Board.square("e7")!, Board.square("h4")!])
    }

    /// A puzzle the widget can't show or the app can't open is dropped, and the reviews forecast still reads.
    func testABadPuzzleIsDroppedNotTheGlance() {
        for bad in [#"{"id":"../x","fen":"\#(fen)"}"#, #"{"id":"a","fen":"8/8/8 w - - 0 1"}"#,
                    #"{"id":"a","fen":"\#(fen)","pre":"e7h9"}"#, #"{"id":"a","fen":"\#(fen)","pre":"a1a2"}"#,
                    #"{"id":"a","fen":"\#(fen)","rating":"high"}"#, #""no""#, "null"] {
            let g = glance(bad)
            XCTAssertNotNil(g, bad); XCTAssertNil(g?.puzzle, bad); XCTAssertEqual(g?.points.first?.n, 2, bad)
        }
        XCTAssertNotNil(glance(#"{"id":"a","fen":"\#(fen)"}"#)?.puzzle, "no setup move: the position as stored")
    }

    /// A new puzzle is a change the widget must redraw for, even when the counts are the same.
    func testANewPuzzleIsANewForecast() throws {
        let a = try XCTUnwrap(glance(#"{"id":"00FF5","fen":"\#(fen)","pre":"e7h4"}"#))
        var b = a; b.puzzle?.id = "00FF6"
        XCTAssertTrue(a.sameForecast(a, from: 1))
        XCTAssertFalse(a.sameForecast(b, from: 1))
        let back = try XCTUnwrap(Glance.decode(a.encoded()))
        XCTAssertEqual(back.puzzle, a.puzzle, "it round-trips")
    }
}
