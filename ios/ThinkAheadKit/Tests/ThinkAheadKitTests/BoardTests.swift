import XCTest
@testable import ThinkAheadKit

final class BoardTests: XCTestCase {
    /// Counts the leaf positions `depth` moves deep: the standard check of a move generator against known totals.
    private func perft(_ b: Board, _ depth: Int) -> Int {
        if depth == 0 { return 1 }
        let moves = b.legalMoves()
        if depth == 1 { return moves.count }
        return moves.reduce(0) { n, m in var c = b; c.apply(uci: m); return n + perft(c, depth - 1) }
    }

    func testPerftStandardPositions() {
        // totals from the Chess Programming Wiki's perft results
        XCTAssertEqual(perft(Board(fen: "rnbqkbnr/pppppppp/8/8/8/8/PPPPPPPP/RNBQKBNR w KQkq - 0 1"), 3), 8902)
        XCTAssertEqual(perft(Board(fen: "r3k2r/p1ppqpb1/bn2pnp1/3PN3/1p2P3/2N2Q1p/PPPBBPPP/R3K2R w KQkq - 0 1"), 2), 2039)   // "Kiwipete"
        XCTAssertEqual(perft(Board(fen: "8/2p5/3p4/KP5r/1R3p1k/8/4P1P1/8 w - - 0 1"), 4), 43238)                            // en passant pins
        XCTAssertEqual(perft(Board(fen: "rnbq1k1r/pp1Pbppp/2p5/8/2B5/8/PPP1NnPP/RNBQK2R w KQ - 1 8"), 3), 62379)            // promotions
    }

    func testSpecialMovesAndFen() {
        var b = Board(fen: "r3k2r/8/8/8/8/8/8/R3K2R w KQkq - 0 1")
        XCTAssertTrue(b.legalMoves().contains("e1g1") && b.legalMoves().contains("e1c1"))
        b.apply(uci: "e1g1")
        XCTAssertEqual(b.fen4, "r3k2r/8/8/8/8/8/8/R4RK1 b kq -")
        var e = Board(fen: "4k3/8/8/3pP3/8/8/8/4K3 w - d6 0 1")
        XCTAssertTrue(e.legalMoves().contains("e5d6"))
        e.apply(uci: "e5d6")
        XCTAssertEqual(e.fen4, "4k3/8/3P4/8/8/8/8/4K3 b - -")
        var p = Board(fen: "8/P7/8/8/8/8/8/k6K w - - 0 1")
        XCTAssertEqual(p.legalMoves().filter { $0.hasPrefix("a7a8") }.sorted(), ["a7a8b", "a7a8n", "a7a8q", "a7a8r"])
        p.apply(uci: "a7a8n")
        XCTAssertEqual(p.squares[56], "N")
    }

    func testFenAfter() {
        let f = "r1b2r1k/3nqppp/pp6/4p3/P2pP1N1/3P2QP/1PP3P1/R2B1RK1 w - - 4 20"
        XCTAssertEqual(Board.fen(f, after: []), "r1b2r1k/3nqppp/pp6/4p3/P2pP1N1/3P2QP/1PP3P1/R2B1RK1 w - - 0 20")
        XCTAssertEqual(Board.fen(f, after: ["g4h2"]).split(separator: " ").last, "20")
        XCTAssertEqual(Board.fen(f, after: ["g4h2", "f8g8"]).split(separator: " ").last, "21")
        let l = Line(fen: Board.fen(f, after: ["g4h2", "f8g8"]), uci: ["d1g4", "d7c5"], san: ["Bg4", "Nc5"])
        XCTAssertEqual(l.labels, ["21.Bg4", "Nc5"])
    }

    func testMate() {
        let m = Board(fen: "R5k1/5ppp/8/8/8/8/8/6K1 b - - 0 1")
        XCTAssertTrue(m.inCheck && m.isCheckmate)
        XCTAssertFalse(Board(fen: "6k1/5ppp/8/8/8/8/8/R5K1 w - - 0 1").isCheckmate)
    }

    func testLineLabels() {
        let l = Line(fen: "r3k3/ppp1qp2/1b1p3p/4p2r/2B1P1b1/P1PP1P2/1P4PQ/RN3R1K b q - 2 18",
                     uci: ["e7h4", "c4f7", "e8e7", "f7h5"], san: ["Qh4", "Bxf7+", "Ke7", "Bxh5"])
        XCTAssertEqual(l.labels, ["18...Qh4", "19.Bxf7+", "Ke7", "20.Bxh5"])
        XCTAssertEqual(l.count, 4)
    }

    /// Every position of every watch set, against chess.js: the same FEN and exactly the same legal moves. Needs the
    /// sets and the fixture from `python3 -I tools/fetch_open.py` (skipped when they aren't there).
    func testAgainstChessJs() throws {
        let root = URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent()
            .deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()   // the repo
        let setsDir = root.appendingPathComponent("ios/App/Watch/Sets")
        let fixURL = root.appendingPathComponent("build/watch-sets-fixture.json")
        guard FileManager.default.fileExists(atPath: fixURL.path), let sets = try? WatchSets.load(from: setsDir) else {
            throw XCTSkip("no watch sets or fixture: run python3 -I tools/fetch_open.py")
        }
        struct Fixture: Decodable { let sets: String; let items: [[Item]] }
        enum Item: Decodable {
            case s(String), positions([[String]])
            init(from d: Decoder) throws {
                let c = try d.singleValueContainer()
                if let s = try? c.decode(String.self) { self = .s(s) } else { self = .positions(try c.decode([[String]].self)) }
            }
        }
        let fx = try JSONDecoder().decode(Fixture.self, from: Data(contentsOf: fixURL))
        XCTAssertEqual(fx.sets, sets.version, "the fixture and the sets come from the same build")
        var byId: [String: Puzzle] = [:]
        for t in SetType.allCases { for p in sets[t] { byId[t.rawValue + " " + p.id] = p } }
        var positions = 0, bad: [String] = []
        for item in fx.items {
            guard case .s(let type) = item[0], case .s(let id) = item[1], case .positions(let pos) = item[2],
                  let p = byId[type + " " + id] else { bad.append("unreadable fixture item"); continue }
            let line = type == "blind" ? p.hiddenUci + p.uci : p.uci
            var b = Board(fen: p.fen)
            for (i, x) in pos.enumerated() {
                positions += 1
                let want = x[0].split(separator: " ").prefix(4).joined(separator: " ")
                if b.fen4 != want { bad.append("\(type) \(id) ply \(i): FEN \(b.fen4) vs \(want)"); break }
                if b.legalMoves().sorted().joined(separator: " ") != x[1] { bad.append("\(type) \(id) ply \(i): legal moves differ"); break }
                if i < line.count { b.apply(uci: line[i]) }
            }
        }
        XCTAssertTrue(bad.isEmpty, "\(bad.count) lines differ from chess.js, e.g. \(bad.prefix(5))")
        XCTAssertGreaterThan(positions, 100_000)
        print("Board matches chess.js on \(positions) positions of \(fx.items.count) lines")
    }
}
