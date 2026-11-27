import XCTest
@testable import ThinkAheadKit

final class ProgressTests: XCTestCase {
    /// The numbers come from Open's own formula run in JavaScript (js/tactics.js saveResult), not from this code.
    func testEloMatchesOpen() {
        var a = Rating()
        let seq: [(Int, Bool, Int)] = [(1919, true, 1529), (1200, false, 1501), (1500, true, 1517), (2400, false, 1517), (1650, true, 1539)]
        for (p, ok, want) in seq { a.update(puzzle: p, won: ok); XCTAssertEqual(a.r, want) }
        XCTAssertEqual(a.n, 5)
        var b = Rating(r: 1612, n: 29)
        b.update(puzzle: 1700, won: true); XCTAssertEqual(b, Rating(r: 1632, n: 30))     // the 30th: K is still 32
        b.update(puzzle: 1700, won: false); XCTAssertEqual(b, Rating(r: 1626, n: 31))    // then 16
        var c = Rating(); c.update(puzzle: 1500, won: true); XCTAssertEqual(c.r, 1516)   // exactly .5 rounds up, as Math.round
    }

    let ratings = ["a": 1919, "b": 1200, "c": 1500]
    func rating(_ t: String, _ id: String) -> Int? { t == "tactic" ? ratings[id] : nil }

    func testLogReplaysOnTheBase() {
        var p = WatchProgress(sets: "open-x-1")
        p.record(.tactic(id: "a", ok: true, revealed: false, at: 1, sets: "open-x-1", rid: "r1"))
        p.record(.tactic(id: "b", ok: false, revealed: true, at: 2, sets: "open-x-1", rid: "r2"))
        var s = p.shown(rating: rating)
        XCTAssertEqual(s.tac, Rating(r: 1501, n: 2))
        XCTAssertEqual(s.recs.tactic["a"], [1, 1]); XCTAssertEqual(s.recs.tactic["b"], [0, 2])
        // out of order in the file, replayed by time
        p.log.reverse()
        s = p.shown(rating: rating)
        XCTAssertEqual(s.tac, Rating(r: 1501, n: 2))
        // calculation: the best score kept, tries counted
        var c1 = WatchResult(rid: "c1", type: "calc", id: "x", at: 3, sets: "s"); c1.score = 0.5
        var c2 = WatchResult(rid: "c2", type: "calc", id: "x", at: 4, sets: "s"); c2.score = 0.25
        p.record(c1); p.record(c2)
        XCTAssertEqual(p.shown(rating: rating).recs.calc["x"], [0.5, 4, 2])
    }

    func testPhoneStateDropsConfirmedAndKeepsTheRest() {
        var p = WatchProgress(sets: "s")
        p.record(.tactic(id: "a", ok: true, revealed: false, at: 1, sets: "s", rid: "r1"))
        p.record(.tactic(id: "b", ok: true, revealed: false, at: 5, sets: "s", rid: "r2"))
        var recs = Records(); recs.tactic["a"] = [1, 1]
        p.apply(PhoneState(made: 3, applied: ["r1"], tac: Rating(r: 1600, n: 40), blind: nil, recs: recs))
        XCTAssertEqual(p.log.map(\.rid), ["r2"], "the confirmed result leaves the log")
        let s = p.shown(rating: rating)
        XCTAssertEqual(s.recs.tactic["a"], [1, 1]); XCTAssertEqual(s.recs.tactic["b"], [1, 5])
        var want = Rating(r: 1600, n: 40); want.update(puzzle: 1200, won: true)
        XCTAssertEqual(s.tac, want, "the phone's rating, then this watch's unconfirmed result on top")
        // an older state changes nothing
        p.apply(PhoneState(made: 2, applied: ["r2"], tac: Rating(r: 1, n: 1), blind: nil, recs: nil))
        XCTAssertEqual(p.log.count, 1); XCTAssertEqual(p.base.tac.r, 1600)
    }

    func testCompactionKeepsTheNumbers() {
        var p = WatchProgress(sets: "s")
        for i in 0..<(WatchProgress.compactAbove + 10) {
            p.record(.tactic(id: ["a", "b", "c"][i % 3], ok: i % 2 == 0, revealed: false, at: Double(i), sets: "s"))
        }
        let before = p.shown(rating: rating)
        p.compact(rating: rating)
        XCTAssertEqual(p.log.count, WatchProgress.compactAbove / 2)
        XCTAssertEqual(p.base.folded, WatchProgress.compactAbove / 2 + 10)
        XCTAssertEqual(p.shown(rating: rating), before, "what the watch shows doesn't change")
    }

    func testFileRoundTrip() throws {
        var p = WatchProgress(sets: "s")
        p.record(.tactic(id: "a", ok: true, revealed: false, at: 1, sets: "s", rid: "r1"))
        let url = FileManager.default.temporaryDirectory.appendingPathComponent("progress-\(UUID()).json")
        try p.save(to: url)
        XCTAssertEqual(WatchProgress.load(from: url, sets: "s"), p)
        let json = try String(contentsOf: url, encoding: .utf8)
        XCTAssertTrue(json.contains("\"kind\":\"result\"") && json.contains("\"late\":\"solved-late\""))
        XCTAssertEqual(WatchProgress.load(from: url.appendingPathExtension("missing"), sets: "new").sets, "new")
    }
}

/// Open's Tactics rule since 26 Nov 2026 (roadmap #260): only the first try at a puzzle is rated, and the record
/// follows the newest try. The expected values were produced by Open's own saveResult (tests/appfixes.js t96, run in
/// Node on its branch): puzzles 0jbFz (2397) and 10zNv (2175); a solved at 1000 and 2000, missed at 3000, solved at 2500
/// (arriving late), then b missed: tac-rating {r: 1531, n: 2}, a's record {ok: false, t: 3000}.
final class FirstTryTests: XCTestCase {
    func testOnlyTheFirstTryIsRated() {
        var p = WatchProgress(sets: "s")
        for (id, ok, at) in [("0jbFz", true, 1000.0), ("0jbFz", true, 2000), ("0jbFz", false, 3000), ("0jbFz", true, 2500), ("10zNv", false, 4000)] {
            p.record(.tactic(id: id, ok: ok, revealed: false, at: at, sets: "s"))
        }
        let s = p.shown(rating: { _, id in ["0jbFz": 2397, "10zNv": 2175][id] })
        XCTAssertEqual(s.tac, Rating(r: 1531, n: 2))
        XCTAssertEqual(s.recs.tactic["0jbFz"], [0, 3000])
        XCTAssertEqual(s.recs.tactic["10zNv"]?[0], 0)
    }

    /// A puzzle the iPhone already recorded (in the base) isn't rated again by a try on the watch, and an older watch
    /// result doesn't overwrite the iPhone's newer record.
    func testThePhonesRecordCounts() {
        var p = WatchProgress(sets: "s")
        p.base.recs.tactic["a"] = [1, 5000]
        p.base.tac = Rating(r: 1600, n: 10)
        p.record(.tactic(id: "a", ok: false, revealed: false, at: 4000, sets: "s"))
        let s = p.shown(rating: { _, _ in 1700 })
        XCTAssertEqual(s.tac, Rating(r: 1600, n: 10))
        XCTAssertEqual(s.recs.tactic["a"], [1, 5000])
    }
}
