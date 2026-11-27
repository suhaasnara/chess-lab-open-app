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

    func testUserInfoCarriesOpensFields() {
        let u = results()[2].userInfo()
        XCTAssertEqual(u["kind"] as? String, "result"); XCTAssertEqual(u["rid"] as? String, "r-blind")
        XCTAssertEqual(u["type"] as? String, "blind"); XCTAssertEqual(u["plies"] as? Int, 4)
        XCTAssertEqual(u["ok"] as? Bool, true); XCTAssertNil(u["score"], "fields of other types are left out")
        XCTAssertTrue(PropertyListSerialization.propertyList(u, isValidFor: .binary), "WatchConnectivity can carry it")
    }
}
