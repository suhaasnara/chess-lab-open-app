import XCTest
@testable import ThinkAheadKit

/// Two sync edge cases from the 3 Dec 2026 review.
final class SyncEdgeTests: XCTestCase {
    private let rating: (String, String) -> Int? = { _, _ in 1200 }
    private let day = 24 * 60 * 60 * 1000.0

    func testAStateFromAPhoneWhoseClockRanAheadDoesNotLockOutLaterOnes() {
        let now = 1_800_000_000_000.0
        var p = WatchProgress(sets: "s")
        p.apply(PhoneState(made: now + 30 * day, applied: [], tac: Rating(r: 1500, n: 10), blind: nil, recs: nil), now: now)
        XCTAssertEqual(p.base.tac.r, 1500)
        // the iPhone's clock is right again: its next state is "older", but the base's time is a month in the future
        p.apply(PhoneState(made: now + 60_000, applied: [], tac: Rating(r: 1520, n: 11), blind: nil, recs: nil), now: now + 60_000)
        XCTAssertEqual(p.base.tac.r, 1520, "the later state is taken")
        // an ordinary older state (no clock trouble) is still ignored
        p.apply(PhoneState(made: now, applied: [], tac: Rating(r: 1, n: 1), blind: nil, recs: nil), now: now + 120_000)
        XCTAssertEqual(p.base.tac.r, 1520)
        // and a base only a little ahead (under a day) is trusted
        var q = WatchProgress(sets: "s")
        q.apply(PhoneState(made: now + 60_000, applied: [], tac: Rating(r: 1600, n: 5), blind: nil, recs: nil), now: now)
        q.apply(PhoneState(made: now, applied: [], tac: Rating(r: 1, n: 1), blind: nil, recs: nil), now: now)
        XCTAssertEqual(q.base.tac.r, 1600)
    }

    func testWithTheIPhoneAppCompactionFoldsOnlySentResults() {
        var p = WatchProgress(sets: "s")
        let n = WatchProgress.compactAbove + 10
        for i in 0..<n {
            p.record(.tactic(id: ["a", "b", "c"][i % 3], ok: i % 2 == 0, revealed: false, at: Double(i), sets: "s", rid: "r\(i)"))
        }
        // only the newer half was handed to the system; the oldest 1,000 never left the watch
        p.markSent((1000..<n).map { "r\($0)" }, at: Double(n))
        let before = p.shown(rating: rating)
        p.compact(rating: rating, onlySent: true)
        XCTAssertEqual(p.log.count, WatchProgress.compactAbove / 2)
        XCTAssertEqual(p.log.filter { p.sent?[$0.rid] == nil }.count, 1000, "every unsent result is kept")
        XCTAssertEqual(p.shown(rating: rating).recs, before.recs)
        XCTAssertEqual(p.shown(rating: rating).tac.n, before.tac.n)
    }

    func testCompactionWithNothingSentFoldsNothing() {
        var p = WatchProgress(sets: "s")
        for i in 0..<(WatchProgress.compactAbove + 10) {
            p.record(.tactic(id: "a", ok: true, revealed: false, at: Double(i), sets: "s", rid: "r\(i)"))
        }
        p.compact(rating: rating, onlySent: true)
        XCTAssertEqual(p.log.count, WatchProgress.compactAbove + 10)
        XCTAssertEqual(p.base.folded, 0)
    }

    func testAStateWithFewerGamesThanTheWatchIsFlagged() {
        let now = 1_800_000_000_000.0
        var p = WatchProgress(sets: "s")
        p.apply(PhoneState(made: now, applied: [], tac: Rating(r: 1500, n: 300), blind: Rating(r: 1400, n: 50), recs: nil), now: now)
        let fresh = PhoneState(made: now + 1000, applied: [], tac: nil, blind: nil, recs: nil)      // a reinstalled iPhone
        XCTAssertTrue(p.losesHistory(fresh, now: now + 1000))
        XCTAssertTrue(p.losesHistory(PhoneState(made: now + 1000, applied: [], tac: Rating(r: 1500, n: 300), blind: Rating(r: 1, n: 3), recs: nil), now: now + 1000))
        XCTAssertFalse(p.losesHistory(PhoneState(made: now + 1000, applied: [], tac: Rating(r: 1510, n: 301), blind: Rating(r: 1400, n: 50), recs: nil), now: now + 1000), "more games: the usual case")
        XCTAssertFalse(p.losesHistory(PhoneState(made: now - 1000, applied: [], tac: nil, blind: nil, recs: nil), now: now), "an older state is ignored anyway")
        XCTAssertFalse(WatchProgress(sets: "s").losesHistory(fresh, now: now), "a new watch has nothing to lose")
    }

    func testTheHistoryHandedBackHoldsEverythingTheWatchShows() throws {
        var p = WatchProgress(sets: "open-x")
        p.apply(PhoneState(made: 1, applied: [], tac: Rating(r: 1500, n: 40), blind: nil, recs: { var r = Records(); r.tactic["a"] = [1, 1]; return r }()), now: 2)
        p.record(.tactic(id: "b", ok: false, revealed: false, at: 5, sets: "open-x", rid: "r1"))      // not confirmed yet
        let h = p.history(rating: rating, now: 9)
        XCTAssertEqual(h.recs.tactic["a"], [1, 1]); XCTAssertEqual(h.recs.tactic["b"], [0, 5])
        XCTAssertEqual(h.tac, p.shown(rating: rating).tac); XCTAssertEqual(h.tac.n, 41)
        let o = try XCTUnwrap(JSONSerialization.jsonObject(with: XCTUnwrap(h.json())) as? [String: Any])
        XCTAssertEqual(o["kind"] as? String, "history"); XCTAssertEqual(o["v"] as? Int, 1); XCTAssertEqual(o["sets"] as? String, "open-x")
        let recs = try XCTUnwrap(o["recs"] as? [String: Any]); XCTAssertNotNil(recs["tactic"]); XCTAssertNotNil(recs["calc"]); XCTAssertNotNil(recs["blind"])
        XCTAssertEqual((o["tac"] as? [String: Any])?["n"] as? Int, 41)
    }
}
