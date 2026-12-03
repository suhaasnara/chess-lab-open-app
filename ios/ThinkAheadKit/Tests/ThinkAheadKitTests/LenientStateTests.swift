import XCTest
@testable import ThinkAheadKit

/// A state from the iPhone with one odd value (3 Dec 2026 review): it used to fail to decode as a whole, and the watch
/// silently ignored every state from then on. Now an odd value is read as Open reads it (`x||0`), and a count too large
/// for an Int can't crash the watch.
final class LenientStateTests: XCTestCase {
    func state(_ recs: String, tac: String = #"{"r":1600,"n":3}"#) -> Data {
        Data(#"{"kind":"state","v":2,"made":5,"applied":["a"],"tac":\#(tac),"blind":{"r":1500,"n":0},"recs":\#(recs)}"#.utf8)
    }

    func testANullOrStringValueKeepsTheRestOfTheState() throws {
        let st = try XCTUnwrap(PhoneState.decode(state(#"{"tactic":{"a":[1,null],"b":[0,"5"],"c":[1,7]},"calc":{},"blind":{}}"#)))
        XCTAssertEqual(st.recs?.tactic["a"], [1, 0], "null reads as 0, as Open's p[id].t||0")
        XCTAssertEqual(st.recs?.tactic["b"], [0, 5], "a number in a string is that number")
        XCTAssertEqual(st.recs?.tactic["c"], [1, 7])
        XCTAssertEqual(st.tac, Rating(r: 1600, n: 3))
    }

    func testARecordThatIsNotAListIsDroppedAlone() throws {
        let st = try XCTUnwrap(PhoneState.decode(state(#"{"tactic":{"a":"oops","c":[1,7]},"calc":{},"blind":{}}"#)))
        XCTAssertNil(st.recs?.tactic["a"])
        XCTAssertEqual(st.recs?.tactic["c"], [1, 7])
    }

    func testAFractionalRatingIsRounded() throws {
        let st = try XCTUnwrap(PhoneState.decode(state(#"{"tactic":{}}"#, tac: #"{"r":1500.6,"n":2}"#)))
        XCTAssertEqual(st.tac, Rating(r: 1501, n: 2))
    }

    func testAHugeCountDoesNotTrap() {
        let rec: [Double] = [1, 1, 1e30, 0]
        XCTAssertTrue(Rules.due(rec, at: 30 * 864e5), "read as the longest gap, 21 days")
        XCTAssertEqual(Rules.dueFrom(rec), 21 * 864e5)
        XCTAssertFalse(Rules.due([1, 1, .nan, 0], at: 2 * 864e5))
    }
}
