import XCTest
@testable import ThinkAheadKit

/// PGN sharing (roadmap #34). The two PGNs below were read back by chess.js 0.10.3 (Open's vendor copy, load_pgn),
/// which played every move and reached the positions the sets give, so they are games any chess program can open.
final class PGNTests: XCTestCase {
    // as in the sets (tactics.json, blind.json at open-7d6432b)
    private let tactic = Puzzle(id: "00FF5", fen: "r3k3/ppp1qp2/1b1p3p/4p2r/2B1P1b1/P1PP1P2/1P4PQ/RN3R1K b q - 2 18", r: 1919,
                                m: "attackingF2F7", u: "e7h4 c4f7 e8e7 f7h5", s: "Qh4 Bxf7+ Ke7 Bxh5")
    private let blind = Puzzle(id: "bt-zYZ1U", fen: "r1b2r1k/3nqppp/pp6/4p3/P2pP1N1/3P2QP/1PP3P1/R2B1RK1 w - - 4 20", r: 1000,
                               m: "clearance", u: "h4g6 h7g6 g3h4", s: "Ng6+ hxg6 Qh4#",
                               hu: "g4h2 f8g8 d1g4 d7c5 g4c8 a8c8 f1f2 f7f6 b2b3 c5e6 h2f3 e6f4 f3h4 e7c7 f2f4 e5f4",
                               hs: "Nh2 Rg8 Bg4 Nc5 Bxc8 Raxc8 Rf2 f6 b3 Ne6 Nf3 Nf4 Nh4 Qc7 Rxf4 exf4")

    func testMoveNumbers() {
        XCTAssertEqual(PGN.movetext(fen: tactic.fen, san: tactic.san), "18... Qh4 19. Bxf7+ Ke7 20. Bxh5")
        XCTAssertEqual(PGN.movetext(fen: "8/8/8/8/8/8/8/K6k w - - 0 1", san: ["Kb1", "Kg1", "Kc1"]), "1. Kb1 Kg1 2. Kc1")
        XCTAssertEqual(PGN.movetext(fen: "8/8/8/8/8/8/8/K6k b - -", san: ["Kg1"]), "1... Kg1")   // no counters: move 1
        XCTAssertEqual(PGN.movetext(fen: tactic.fen, san: []), "")
    }

    func testTacticPGN() {
        XCTAssertEqual(PGN.puzzle(tactic, type: .tactic), """
        [Event "Think Ahead: Tactics"]
        [Site "https://lichess.org/training/00FF5"]
        [Date "????.??.??"]
        [Round "-"]
        [White "?"]
        [Black "?"]
        [Result "*"]
        [SetUp "1"]
        [FEN "r3k3/ppp1qp2/1b1p3p/4p2r/2B1P1b1/P1PP1P2/1P4PQ/RN3R1K b q - 2 18"]

        {Puzzle 00FF5, rated 1919, attackingF2F7} 18... Qh4 19. Bxf7+ Ke7 20. Bxh5 *

        """)
    }

    func testBlindPGNMarksWhereThePuzzleStarts() {
        let pgn = PGN.puzzle(blind, type: .blind)
        XCTAssertTrue(pgn.hasPrefix("[Event \"Think Ahead: Blind tactics\"]\n[Site \"https://lichess.org/training/zYZ1U\"]"))
        XCTAssertTrue(pgn.hasSuffix("""
        {Puzzle bt-zYZ1U, rated 1000, clearance} 20. Nh2 Rg8 21. Bg4 Nc5 22. Bxc8 Raxc8 23. Rf2 f6 24. b3 Ne6 25. Nf3 Nf4 \
        26. Nh4 Qc7 27. Rxf4 exf4 {The puzzle starts here} 28. Ng6+ hxg6 29. Qh4# *

        """), pgn)
    }

    func testTagsAndLinks() {
        XCTAssertEqual(PGN.tag(#"a "b" \c"#), #"a \"b\" \\c"#)
        XCTAssertEqual(PGN.tag("two\nlines"), "two lines")
        XCTAssertNil(PGN.link(Puzzle(id: "../x", fen: "", r: 0, m: "", u: "", s: "")))
        XCTAssertNil(PGN.link(Puzzle(id: "bt-", fen: "", r: 0, m: "", u: "", s: "")))
        let odd = Puzzle(id: "x\"y", fen: tactic.fen, r: 1, m: "m", u: "", s: "")
        XCTAssertTrue(PGN.puzzle(odd, type: .calc).contains("[Site \"Think Ahead\"]"))
    }

    func testReadsFilesInCommonEncodings() {
        let game = "[Event \"Club\"]\n[White \"Müller\"]\n\n1. e4 e5 *\n"
        XCTAssertEqual(PGN.text(Data(game.utf8)), game)
        XCTAssertEqual(PGN.text(Data([0xEF, 0xBB, 0xBF]) + Data(game.utf8)), game)                       // UTF-8 with a mark
        XCTAssertEqual(PGN.text(game.data(using: .utf16)!), game)                                           // UTF-16 with a mark
        XCTAssertEqual(PGN.text(game.data(using: .windowsCP1252)!), game)                                   // Latin-1 (ü is 0xFC)
        XCTAssertEqual(PGN.text(Data(game.replacingOccurrences(of: "\n", with: "\r\n").utf8)), game)        // Windows lines
        XCTAssertEqual(PGN.text(Data("1. d4 d5 2. c4 *".utf8)), "1. d4 d5 2. c4 *")                         // moves only
    }

    func testRefusesWhatIsNotAPGN() {
        XCTAssertNil(PGN.text(Data()))
        XCTAssertNil(PGN.text(Data("just some notes".utf8)))
        XCTAssertNil(PGN.text(Data([0x89, 0x50, 0x4E, 0x47, 0x00, 0x01, 0x5B])))                          // a PNG's bytes
        XCTAssertNil(PGN.text(Data("[Event \"x\"]\u{0}".utf8)))
        XCTAssertNil(PGN.text(Data(repeating: 0x20, count: 100) + Data("1. e4 *".utf8), limit: 50))        // too big
    }
}
