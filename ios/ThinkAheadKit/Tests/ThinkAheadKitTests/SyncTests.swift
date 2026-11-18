import XCTest
@testable import ThinkAheadKit

final class SyncTests: XCTestCase {
    /// The state Chess Lab Open's own app layer sent after recording three watch results (captured by running its
    /// shared/native.js watchSync under its test harness, with a fake WatchBridge, on the pinned build).
    let openState = #"""
    {"kind":"state","v":2,"made":1795036392723,"applied":["r-tac","r-calc","r-blind"],
     "recs":{"tactic":{"00FF5":[1,1795036392713]},"calc":{"8oXla":[0.5,1763281240000,1]},"blind":{"bt-zYZ1U":[1,1,1,1763281250000]}},
     "tac":{"r":1529,"n":1},"blind":{"r":1502,"n":1},"settings":{"plies":4,"auto":false}}
    """#

    func results() -> [WatchResult] {
        [.tactic(id: "00FF5", ok: true, revealed: false, at: 1763281234567, sets: "s", rid: "r-tac"),
         .calc(id: "8oXla", score: 0.5, secs: 41, mode: "play", at: 1763281240000, sets: "s", rid: "r-calc"),
         .blind(id: "bt-zYZ1U", ok: true, plies: 4, peek: false, gaveUp: false, at: 1763281250000, sets: "s", rid: "r-blind")]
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
        // Open stamps a tactic with the time the phone recorded it; the result itself is the same
        XCTAssertEqual(shown.recs.tactic["00FF5"]?[0], st.recs?.tactic["00FF5"]?[0])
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
        XCTAssertEqual(p.toSend(now: 0, outstanding: []).map(\.rid), ["r-tac", "r-calc", "r-blind"], "never sent: send, oldest first")
        p.markSent(["r-tac", "r-calc", "r-blind"], at: 1000)
        XCTAssertTrue(p.toSend(now: 1000 + 60_000, outstanding: []).isEmpty, "sent a minute ago: wait")
        let late = 1000 + WatchProgress.resendAfter
        XCTAssertEqual(p.toSend(now: late, outstanding: ["r-calc"]).map(\.rid), ["r-tac", "r-blind"],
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
