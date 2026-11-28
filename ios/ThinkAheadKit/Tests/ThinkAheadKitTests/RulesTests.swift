import XCTest
@testable import ThinkAheadKit

/// Every expected value here was produced by Open's own JavaScript (shared/blind.js BlindTactics.record,
/// shared/native.js Due.spaced, js/calc.js submit), run in Node on the pinned build, not by this code.
final class RulesTests: XCTestCase {
    func testBlindRecordMatchesOpen() {
        // record(p1 ok @1000), (p1 miss @3000), (p1 ok @2000: older, only counted), (p2 miss @4000), (p2 ok @5000)
        var p = WatchProgress(sets: "s")
        p.record(.blind(id: "p1", ok: true, plies: 4, peek: false, gaveUp: false, at: 1000, sets: "s"))
        p.record(.blind(id: "p1", ok: false, plies: 4, peek: false, gaveUp: false, at: 3000, sets: "s"))
        p.record(.blind(id: "p2", ok: false, plies: 4, peek: false, gaveUp: false, at: 4000, sets: "s"))
        p.record(.blind(id: "p2", ok: true, plies: 4, peek: false, gaveUp: false, at: 5000, sets: "s"))
        // the third p1 result arrives late (an older `at`): replay is by time, so feed it as Open saw it, in order
        var s = Shown(tac: Rating(), blind: Rating(), recs: Records())
        let r = { (t: String, id: String) -> Int? in ["p1": 1800, "p2": 1300][id] }
        for x in [p.log[0], p.log[1], WatchResult.blind(id: "p1", ok: true, plies: 4, peek: false, gaveUp: false, at: 2000, sets: "s"), p.log[2], p.log[3]] {
            WatchProgress.replay(x, into: &s, rating: r)
        }
        XCTAssertEqual(s.recs.blind["p1"], [3, 0, 0, 3000])        // Open: {n:3, ok:false, okN:0, t:3000}
        XCTAssertEqual(s.recs.blind["p2"], [2, 1, 1, 5000])        // Open: {n:2, ok:true, okN:1, t:5000}
        XCTAssertEqual(s.blind, Rating(r: 1502, n: 2))              // Open: blind-rating {r:1502, n:2}
    }

    func testPeekAndGiveUpCountAsMisses() {
        var s = Shown(tac: Rating(), blind: Rating(), recs: Records())
        WatchProgress.replay(.blind(id: "a", ok: true, plies: 4, peek: true, gaveUp: false, at: 1, sets: "s"), into: &s, rating: { _, _ in 1500 })
        WatchProgress.replay(.blind(id: "b", ok: true, plies: 4, peek: false, gaveUp: true, at: 2, sets: "s"), into: &s, rating: { _, _ in 1500 })
        XCTAssertEqual(s.recs.blind["a"]?[1], 0); XCTAssertEqual(s.recs.blind["b"]?[1], 0)
        XCTAssertEqual(s.blind.n, 2); XCTAssertLessThan(s.blind.r, 1500)
    }

    func testDueMatchesOpen() {
        var cal = Calendar(identifier: .gregorian)
        cal.timeZone = TimeZone(identifier: "America/Denver")!       // the zone the JavaScript ran in
        // [ok, okN, t, at, due] from Due.spaced
        let cases: [(Double, Double, Double, Double, Bool)] = [
            (1, 1, 1795028400000, 1795287599999, false), (1, 1, 1795028400000, 1795287600000, true),
            (1, 2, 1795028400000, 1795546800000, false), (1, 2, 1795028400000, 1795633200000, true),
            (1, 5, 1795028400000, 1796756400000, false), (1, 5, 1795028400000, 1796842800000, true),
            (0, 0, 1795028400000, 1795068000000, false), (0, 0, 1795028400000, 1795075200000, true)]
        for (ok, okN, t, at, want) in cases {
            XCTAssertEqual(Rules.due([1, ok, okN, t], at: at, calendar: cal), want, "ok \(ok) okN \(okN) at \(at)")
        }
        XCTAssertFalse(Rules.due(nil, at: 0))
    }

    /// #285: a missed tactic is due from the next day (Blind's rule for a miss); a solved one never; a retry isn't rated
    /// and a solve clears the miss.
    func testMissedTacticComesBack() {
        var cal = Calendar(identifier: .gregorian)
        cal.timeZone = TimeZone(identifier: "America/Denver")!
        let t = 1795028400000.0
        XCTAssertFalse(Rules.missDue([0, t], at: 1795068000000, calendar: cal))   // later the same day
        XCTAssertTrue(Rules.missDue([0, t], at: 1795075200000, calendar: cal))    // the next day
        XCTAssertFalse(Rules.missDue([1, t], at: 1796842800000, calendar: cal))   // solved: never
        XCTAssertFalse(Rules.missDue(nil, at: 1796842800000, calendar: cal))
        var s = Shown(tac: Rating(), blind: Rating(), recs: Records())
        WatchProgress.replay(.tactic(id: "a", ok: false, revealed: false, at: t, sets: "s"), into: &s, rating: { _, _ in 1500 })
        let after = s.tac
        WatchProgress.replay(.tactic(id: "a", ok: true, revealed: false, at: t + 864e5, sets: "s"), into: &s, rating: { _, _ in 1500 })
        XCTAssertEqual(s.tac, after)                                                // the retry isn't rated
        XCTAssertFalse(Rules.missDue(s.recs.tactic["a"], at: t + 3 * 864e5, calendar: cal))
    }

    func testCalcScore() {
        // js/calc.js: k === 0 -> 0 (no engine on the watch); k >= sol.length -> 1; else max(0.5, k / sol.length)
        XCTAssertEqual(Rules.calcScore(matched: 0, total: 9), 0)
        XCTAssertEqual(Rules.calcScore(matched: 1, total: 9), 0.5)
        XCTAssertEqual(Rules.calcScore(matched: 6, total: 9), 6.0 / 9)
        XCTAssertEqual(Rules.calcScore(matched: 9, total: 9), 1)
    }

    func testAutoStep() {
        // shared/blind.js autoStep: +1 ply after 3 clean in a row, -1 after 2 misses in a row, between 2 and 16
        var x = (plies: 4, run: 0)
        for _ in 0..<3 { x = Rules.autoStep(plies: x.plies, run: x.run, clean: true) }
        XCTAssertEqual(x.plies, 5); XCTAssertEqual(x.run, 0)
        x = Rules.autoStep(plies: x.plies, run: x.run, clean: true)
        x = Rules.autoStep(plies: x.plies, run: x.run, clean: false)
        XCTAssertEqual(x.run, -1)
        x = Rules.autoStep(plies: x.plies, run: x.run, clean: false)
        XCTAssertEqual(x.plies, 4); XCTAssertEqual(x.run, 0)
        XCTAssertEqual(Rules.autoStep(plies: 16, run: 2, clean: true).plies, 16)
        XCTAssertEqual(Rules.autoStep(plies: 2, run: -1, clean: false).plies, 2)
    }
}
