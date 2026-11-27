import XCTest
@testable import ThinkAheadKit

/// progress.json is the watch's only copy of results made without the iPhone app: it is never silently replaced
/// (roadmap #266).
final class FileTests: XCTestCase {
    private var dir: URL!
    private var file: URL { dir.appendingPathComponent("progress.json") }

    override func setUpWithError() throws {
        dir = FileManager.default.temporaryDirectory.appendingPathComponent("progress-\(UUID())")
        try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
    }
    override func tearDownWithError() throws { try? FileManager.default.removeItem(at: dir) }

    private func write(_ json: String) throws { try json.write(to: file, atomically: true, encoding: .utf8) }
    private func others() throws -> [String] {
        try FileManager.default.contentsOfDirectory(atPath: dir.path).filter { $0 != "progress.json" }.sorted()
    }

    func testNoFileIsNewProgressWithoutANote() throws {
        let l = WatchProgress.open(file, sets: "s1")
        XCTAssertEqual(l.progress, WatchProgress(sets: "s1"))
        XCTAssertNil(l.note); XCTAssertNil(l.keptAside); XCTAssertTrue(l.writable)
    }

    /// A file with fields missing (an older version: no `folded`, no `sent`, results without kind / v / sets, a rating
    /// without n) is read whole; the synthesized decoders failed it and the watch started from nothing.
    func testOlderFileIsReadWhole() throws {
        try write("""
        {"v":1,"sets":"open-old","base":{"made":5,"tac":{"r":1620},"recs":{"tactic":{"a":[1,4]}}},
         "log":[{"rid":"r1","type":"tactic","id":"b","at":7,"ok":false}]}
        """)
        let l = WatchProgress.open(file, sets: "new")
        XCTAssertNil(l.note); XCTAssertEqual(l.dropped, 0)
        let p = l.progress
        XCTAssertEqual(p.sets, "open-old"); XCTAssertEqual(p.base.made, 5); XCTAssertEqual(p.base.folded, 0)
        XCTAssertEqual(p.base.tac, Rating(r: 1620, n: 0)); XCTAssertEqual(p.base.blind, Rating())
        XCTAssertEqual(p.base.recs.tactic["a"], [1, 4])
        XCTAssertEqual(p.log.map(\.rid), ["r1"]); XCTAssertEqual(p.log[0].ok, false); XCTAssertEqual(p.log[0].kind, "result")
        XCTAssertNil(p.sent)
        XCTAssertEqual(try others(), [], "nothing to keep aside")
    }

    /// A newer version's file: unknown fields are ignored, a result of an unknown type stays in the log for the iPhone.
    func testNewerFileKeepsWhatItDoesNotKnow() throws {
        try write("""
        {"v":3,"sets":"s","later":true,"base":{"made":1,"tac":{"r":1500,"n":0,"peak":1500},"blind":{"r":1500,"n":0},
         "recs":{"tactic":{},"calc":{},"blind":{},"endgame":{}},"folded":0},
         "log":[{"kind":"result","v":3,"rid":"r9","type":"endgame","id":"e1","at":2,"sets":"s","moves":12}],"sent":{"r9":3}}
        """)
        let l = WatchProgress.open(file, sets: "s")
        XCTAssertNil(l.note)
        XCTAssertEqual(l.progress.log.map(\.type), ["endgame"]); XCTAssertEqual(l.progress.sent, ["r9": 3])
    }

    /// One entry of the log unreadable: the rest is used, the count is said, and a copy of the file is kept.
    func testABrokenEntryIsCountedAndTheFileCopied() throws {
        let json = """
        {"v":1,"sets":"s","base":{},"log":[{"rid":"r1","type":"tactic","id":"a","at":1,"ok":true},{"type":"tactic","at":"x"},
         {"rid":"r3","type":"calc","id":"c","at":3,"score":0.5}]}
        """
        try write(json)
        let l = WatchProgress.open(file, sets: "s", now: Date(timeIntervalSince1970: 1_795_000_000))
        XCTAssertEqual(l.progress.log.map(\.rid), ["r1", "r3"])
        XCTAssertEqual(l.dropped, 1); XCTAssertTrue(l.writable)
        XCTAssertEqual(l.keptAside?.lastPathComponent, "progress-unreadable-20261118-110640.json")
        XCTAssertEqual(try String(contentsOf: l.keptAside!, encoding: .utf8), json, "the copy is the file as it was")
        XCTAssertTrue(FileManager.default.fileExists(atPath: file.path))
        XCTAssertEqual(l.note?.hasPrefix("1 result in your progress file couldn't be read."), true)
    }

    /// Not progress at all (cut short, or not JSON): moved aside, never written over, and new progress starts.
    func testAnUnreadableFileIsMovedAsideNotReplaced() throws {
        for (i, junk) in ["{\"v\":1,\"sets\":\"s\",\"log\":[{\"rid\":", "not json", "[1,2]", "{\"base\":{\"recs\":{\"tactic\":{\"a\":\"x\"}}}}",
                          "{\"log\":{\"rid\":\"r1\"}}"].enumerated() {
            try write(junk)
            let l = WatchProgress.open(file, sets: "s", now: Date(timeIntervalSince1970: Double(1_795_000_000 + i)))
            XCTAssertEqual(l.progress, WatchProgress(sets: "s"), junk)
            XCTAssertTrue(l.writable)
            XCTAssertFalse(FileManager.default.fileExists(atPath: file.path), "moved, so the next save can't replace it")
            XCTAssertEqual(try String(contentsOf: l.keptAside!, encoding: .utf8), junk)
            XCTAssertEqual(l.note?.hasPrefix("Your progress file couldn't be read. It was kept aside"), true)
        }
        XCTAssertEqual(try others().count, 5)
    }

    /// What the watch writes today reads back the same.
    func testRoundTrip() throws {
        var p = WatchProgress(sets: "s")
        p.record(.blind(id: "z", ok: true, plies: 4, peek: false, gaveUp: false, at: 9, sets: "s", rid: "b1"))
        p.markSent(["b1"], at: 10)
        p.base.folded = 3
        try p.save(to: file)
        let l = WatchProgress.open(file, sets: "other")
        XCTAssertEqual(l.progress, p); XCTAssertNil(l.note)
    }
}
