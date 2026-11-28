import XCTest
@testable import ThinkAheadKit

final class SyncTests: XCTestCase {
    /// The state Open's own app layer sent after recording four watch results (captured by running its
    /// shared/native.js watchSync under its test harness, with a fake WatchBridge; recaptured 26 Nov 2026 on Open's
    /// branch for roadmap #260, where a second try at a puzzle isn't rated and a result keeps the watch's time).
    let openState = #"""
    {"kind":"state","v":2,"made":1795745894378,"applied":["r-tac","r-calc","r-blind","r-tac2"],
     "recs":{"tactic":{"00FF5":[0,1763281260000]},"calc":{"8oXla":[0.5,1763281240000,1]},"blind":{"bt-zYZ1U":[1,1,1,1763281250000]}},
     "tac":{"r":1529,"n":1},"blind":{"r":1502,"n":1},"settings":{"plies":4,"auto":false}}
    """#

    func results() -> [WatchResult] {
        [.tactic(id: "00FF5", ok: true, revealed: false, at: 1763281234567, sets: "s", rid: "r-tac"),
         .calc(id: "8oXla", score: 0.5, secs: 41, mode: "play", at: 1763281240000, sets: "s", rid: "r-calc"),
         .blind(id: "bt-zYZ1U", ok: true, plies: 4, peek: false, gaveUp: false, at: 1763281250000, sets: "s", rid: "r-blind"),
         .tactic(id: "00FF5", ok: false, revealed: false, at: 1763281260000, sets: "s", rid: "r-tac2")]   // a second try: a miss, not rated
    }
    let ratings = ["00FF5": 1919, "8oXla": 2201, "bt-zYZ1U": 1000]

    /// The watch shows what the phone records: replaying the same results gives Open's ratings and records.
    func testWatchReplayMatchesWhatOpenRecorded() throws {
        let st = try XCTUnwrap(PhoneState.decode(Data(openState.utf8)))
        var p = WatchProgress(sets: "s")
        for r in results() { p.record(r) }
        let shown = p.shown(rating: { _, id in self.ratings[id] })
        XCTAssertEqual(shown.tac, st.tac)
        XCTAssertEqual(shown.blind, st.blind)
        XCTAssertEqual(shown.recs.calc, st.recs?.calc)
        XCTAssertEqual(shown.recs.blind, st.recs?.blind)
        XCTAssertEqual(shown.recs.tactic, st.recs?.tactic, "the newest try, at the watch's own time (#260)")
        XCTAssertEqual(st.settings, PhoneSettings(plies: 4, auto: false))
    }

    func testStateArrivalEmptiesTheLog() throws {
        var p = WatchProgress(sets: "s")
        for r in results() { p.record(r) }
        p.markSent(p.log.map(\.rid), at: 1)
        let later = WatchResult.tactic(id: "x", ok: false, revealed: false, at: 1795036399999, sets: "s", rid: "r-later")
        p.record(later)
        p.apply(try XCTUnwrap(PhoneState.decode(Data(openState.utf8))))
        XCTAssertEqual(p.log.map(\.rid), ["r-later"], "confirmed results leave; the one made after the state stays")
        XCTAssertEqual(p.sent ?? [:], [:], "nothing left to track for the confirmed ones")
        XCTAssertEqual(p.base.tac, Rating(r: 1529, n: 1))
    }

    func testNotAStateIsIgnored() {
        XCTAssertNil(PhoneState.decode(Data(#"{"kind":"sets","made":1,"applied":[]}"#.utf8)))
        XCTAssertNil(PhoneState.decode(Data("not json".utf8)))
    }

    func testAtLeastOnceDelivery() {
        var p = WatchProgress(sets: "s")
        for r in results() { p.record(r) }
        XCTAssertEqual(p.toSend(now: 0, outstanding: []).map(\.rid), ["r-tac", "r-calc", "r-blind", "r-tac2"], "never sent: send, oldest first")
        p.markSent(["r-tac", "r-calc", "r-blind", "r-tac2"], at: 1000)
        XCTAssertTrue(p.toSend(now: 1000 + 60_000, outstanding: []).isEmpty, "sent a minute ago: wait")
        let late = 1000 + WatchProgress.resendAfter
        XCTAssertEqual(p.toSend(now: late, outstanding: ["r-calc"]).map(\.rid), ["r-tac", "r-blind", "r-tac2"],
                       "after 10 minutes, again, unless watchOS still has it queued")
    }

    /// Roadmap #272: each further send of an unconfirmed result waits twice as long, up to a day.
    func testResendsBackOff() {
        var p = WatchProgress(sets: "s")
        p.record(results()[0])
        let m = WatchProgress.resendAfter
        p.markSent(["r-tac"], at: 0)
        XCTAssertEqual(p.toSend(now: m, outstanding: []).count, 1, "first resend after 10 minutes")
        p.markSent(["r-tac"], at: m)
        XCTAssertTrue(p.toSend(now: m + m, outstanding: []).isEmpty, "the next waits 20 minutes")
        XCTAssertEqual(p.toSend(now: m + 2 * m, outstanding: []).count, 1)
        for i in 0..<30 { p.markSent(["r-tac"], at: Double(i)) }
        XCTAssertEqual(p.resendWait("r-tac"), WatchProgress.resendMax, "never more than a day apart")
        p.apply(try! XCTUnwrap(PhoneState.decode(Data(openState.utf8))))
        XCTAssertEqual(p.sends ?? [:], [:], "a confirmed result leaves the count too")
    }

    /// Roadmap #282: a state with short record arrays (older or damaged) is padded, not trapped on.
    func testShortRecordsFromAStateArePadded() throws {
        let short = #"{"kind":"state","v":2,"made":5,"applied":[],"recs":{"tactic":{"a":[1]},"calc":{"c":[0.5]},"blind":{"b":[2,1]}}}"#
        var p = WatchProgress(sets: "s")
        p.apply(try XCTUnwrap(PhoneState.decode(Data(short.utf8))))
        XCTAssertEqual(p.base.recs.tactic["a"], [1, 0]); XCTAssertEqual(p.base.recs.calc["c"], [0.5, 0, 0]); XCTAssertEqual(p.base.recs.blind["b"], [2, 1, 0, 0])
        p.record(.blind(id: "b", ok: true, plies: 4, peek: false, gaveUp: false, at: 10, sets: "s", rid: "x"))
        p.record(.calc(id: "c", score: 1, secs: 9, mode: "play", at: 10, sets: "s", rid: "y"))
        let shown = p.shown(rating: { _, _ in 1500 })
        XCTAssertEqual(shown.recs.blind["b"]?[0], 3); XCTAssertEqual(shown.recs.calc["c"]?[2], 1)
    }

    /// Roadmap #282: results folded in by compaction (never seen by an iPhone) keep their records when a first state comes.
    func testFoldedHistorySurvivesAState() throws {
        var p = WatchProgress(sets: "s")
        p.base.recs.tactic["old"] = [1, 3]; p.base.folded = 2600
        p.apply(try XCTUnwrap(PhoneState.decode(Data(openState.utf8))))
        XCTAssertEqual(p.base.recs.tactic["old"], [1, 3], "the watch's own history stays")
        XCTAssertEqual(p.base.recs.tactic["00FF5"], [0, 1763281260000], "what the iPhone has wins where both have it")
        XCTAssertEqual(p.base.folded, 2600)
    }

    func testUserInfoCarriesOpensFields() {
        let u = results()[2].userInfo()
        XCTAssertEqual(u["kind"] as? String, "result"); XCTAssertEqual(u["rid"] as? String, "r-blind")
        XCTAssertEqual(u["type"] as? String, "blind"); XCTAssertEqual(u["plies"] as? Int, 4)
        XCTAssertEqual(u["ok"] as? Bool, true); XCTAssertNil(u["score"], "fields of other types are left out")
        XCTAssertTrue(PropertyListSerialization.propertyList(u, isValidFor: .binary), "WatchConnectivity can carry it")
    }
}
