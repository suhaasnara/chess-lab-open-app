/*
 A chess position for the watch: enough to show a puzzle, play its moves, and tell a legal move from a mis-tap.
 Adapted from the private watch app's Board.swift (docs/03-leak-prevention.md §5); the move generator is the same,
 checked there against the standard perft counts and here against chess.js on every position of the watch sets
 (BoardTests, with the fixture from Chess Lab Open's tools/build_watch_sets.js).

 Moves are UCI ("e2e4", "e7e8q"). Squares are 0...63: a1 = 0, b1 = 1, ..., h8 = 63.
 A tap that isn't a legal move is ignored, as on the site, where an illegal move can't be played at all.
*/
public struct Board: Equatable {
    public var squares: [Character?] = Array(repeating: nil, count: 64)
    public var whiteToMove = true
    public var castling = ""        // the FEN's rights, "KQkq" or part of it
    public var ep: Int? = nil       // the en passant square, if the last move was a pawn's double step

    public init(fen: String) {
        let parts = fen.split(separator: " ")
        guard let placement = parts.first else { return }
        var rank = 7, file = 0
        for c in placement {
            if c == "/" { rank -= 1; file = 0 }
            else if let n = c.wholeNumberValue { file += n }
            else if rank >= 0, file < 8 { squares[rank * 8 + file] = c; file += 1 }
        }
        whiteToMove = parts.count < 2 || parts[1] == "w"
        if parts.count > 2, parts[2] != "-" { castling = String(parts[2]) }
        if parts.count > 3 { ep = Board.square(parts[3]) }
    }

    public static func square<S: StringProtocol>(_ name: S) -> Int? {
        let ch = Array(name), files: [Character] = Array("abcdefgh")
        guard ch.count == 2, let f = files.firstIndex(of: ch[0]), let r = ch[1].wholeNumberValue, (1...8).contains(r) else { return nil }
        return (r - 1) * 8 + f
    }

    public static func name(_ sq: Int) -> String {
        let files = Array("abcdefgh")
        return "\(files[sq % 8])\(sq / 8 + 1)"
    }

    public static func isWhite(_ p: Character) -> Bool { p.isUppercase }

    /// The first four fields of the FEN (placement, side, castling, en passant), as chess.js writes them.
    public var fen4: String {
        var rows: [String] = []
        for rank in stride(from: 7, through: 0, by: -1) {
            var row = "", empty = 0
            for file in 0..<8 {
                if let p = squares[rank * 8 + file] {
                    if empty > 0 { row += String(empty); empty = 0 }
                    row.append(p)
                } else { empty += 1 }
            }
            if empty > 0 { row += String(empty) }
            rows.append(row)
        }
        return [rows.joined(separator: "/"), whiteToMove ? "w" : "b", castling.isEmpty ? "-" : castling,
                ep.map(Board.name) ?? "-"].joined(separator: " ")
    }

    /// Plays a UCI move: castling moves the rook too, en passant removes the pawn, promotion makes the new piece.
    /// Returns (from, to) for highlighting, or nil if the move can't be read.
    @discardableResult
    public mutating func apply(uci: String) -> (Int, Int)? {
        guard uci.count >= 4, let from = Board.square(uci.prefix(2)), let to = Board.square(uci.dropFirst(2).prefix(2)),
              let piece = squares[from] else { return nil }
        let lower = Character(piece.lowercased())
        if lower == "k", abs(to % 8 - from % 8) == 2 {               // castling: the rook jumps over
            let rank = from / 8
            if to % 8 == 6 { squares[rank * 8 + 5] = squares[rank * 8 + 7]; squares[rank * 8 + 7] = nil }
            else { squares[rank * 8 + 3] = squares[rank * 8 + 0]; squares[rank * 8 + 0] = nil }
        }
        if lower == "p", from % 8 != to % 8, squares[to] == nil {     // en passant
            squares[(from / 8) * 8 + to % 8] = nil
        }
        squares[from] = nil
        if uci.count == 5, let promo = uci.last {
            squares[to] = Board.isWhite(piece) ? Character(promo.uppercased()) : Character(promo.lowercased())
        } else {
            squares[to] = piece
        }
        // castling rights go when the king or a rook leaves its square, or a rook is taken on it
        for (sq, rights) in [(4, "KQ"), (60, "kq"), (0, "Q"), (7, "K"), (56, "q"), (63, "k")] where sq == from || sq == to {
            castling.removeAll { rights.contains($0) }
        }
        ep = lower == "p" && abs(to - from) == 16 ? (from + to) / 2 : nil
        whiteToMove.toggle()
        return (from, to)
    }

    // MARK: Legal moves

    private static let knightSteps = [(1, 2), (2, 1), (2, -1), (1, -2), (-1, -2), (-2, -1), (-2, 1), (-1, 2)]
    private static let kingSteps = [(1, 0), (1, 1), (0, 1), (-1, 1), (-1, 0), (-1, -1), (0, -1), (1, -1)]
    private static let rookDirs = [(1, 0), (-1, 0), (0, 1), (0, -1)]
    private static let bishopDirs = [(1, 1), (1, -1), (-1, 1), (-1, -1)]

    /// The square df files and dr ranks away, or nil off the board.
    private static func step(_ sq: Int, _ df: Int, _ dr: Int) -> Int? {
        let f = sq % 8 + df, r = sq / 8 + dr
        return (0..<8).contains(f) && (0..<8).contains(r) ? r * 8 + f : nil
    }

    /// Is sq attacked by a piece of that colour?
    public func attacked(_ sq: Int, byWhite w: Bool) -> Bool {
        func has(_ s: Int?, _ kinds: String) -> Bool {
            guard let s, let p = squares[s], Board.isWhite(p) == w else { return false }
            return kinds.contains(Character(p.lowercased()))
        }
        let back = w ? -1 : 1                                   // a white pawn attacks upwards, from the rank below
        if has(Board.step(sq, -1, back), "p") || has(Board.step(sq, 1, back), "p") { return true }
        if Board.knightSteps.contains(where: { has(Board.step(sq, $0.0, $0.1), "n") }) { return true }
        if Board.kingSteps.contains(where: { has(Board.step(sq, $0.0, $0.1), "k") }) { return true }
        for (dirs, kinds) in [(Board.rookDirs, "rq"), (Board.bishopDirs, "bq")] {
            for d in dirs {
                var s = sq
                while let n = Board.step(s, d.0, d.1) {
                    if squares[n] != nil { if has(n, kinds) { return true }; break }
                    s = n
                }
            }
        }
        return false
    }

    /// Where the piece on `from` could go, before checking that its own king is safe.
    private func reach(_ from: Int) -> [Int] {
        guard let p = squares[from] else { return [] }
        let w = Board.isWhite(p), kind = Character(p.lowercased())
        func free(_ s: Int) -> Bool { squares[s] == nil }
        func open(_ s: Int) -> Bool { squares[s].map { Board.isWhite($0) != w } ?? true }   // empty or an enemy
        var out: [Int] = []
        switch kind {
        case "p":
            let dir = w ? 1 : -1
            if let one = Board.step(from, 0, dir), free(one) {
                out.append(one)
                if from / 8 == (w ? 1 : 6), let two = Board.step(from, 0, 2 * dir), free(two) { out.append(two) }
            }
            for df in [-1, 1] {
                if let s = Board.step(from, df, dir), (squares[s].map { Board.isWhite($0) != w } ?? false) || s == ep {
                    out.append(s)
                }
            }
        case "n", "k":
            for d in kind == "n" ? Board.knightSteps : Board.kingSteps {
                if let s = Board.step(from, d.0, d.1), open(s) { out.append(s) }
            }
            let e = w ? 4 : 60
            if kind == "k", from == e, !attacked(e, byWhite: !w) {
                let rook: Character = w ? "R" : "r"
                if castling.contains(w ? "K" : "k"), free(e + 1), free(e + 2), squares[e + 3] == rook,
                   !attacked(e + 1, byWhite: !w) { out.append(e + 2) }
                if castling.contains(w ? "Q" : "q"), free(e - 1), free(e - 2), free(e - 3), squares[e - 4] == rook,
                   !attacked(e - 1, byWhite: !w) { out.append(e - 2) }
            }
        default:
            let dirs = kind == "r" ? Board.rookDirs : kind == "b" ? Board.bishopDirs : Board.rookDirs + Board.bishopDirs
            for d in dirs {
                var s = from
                while let n = Board.step(s, d.0, d.1) {
                    if free(n) { out.append(n); s = n } else { if open(n) { out.append(n) }; break }
                }
            }
        }
        return out
    }

    /// The legal moves of the piece on `from` (side to move only): where it can go without leaving its king in check.
    public func legalTargets(_ from: Int) -> [Int] {
        guard let p = squares[from], Board.isWhite(p) == whiteToMove else { return [] }
        let w = Board.isWhite(p)
        return reach(from).filter { to in
            var b = self
            b.apply(uci: Board.name(from) + Board.name(to) + (Board.promotes(p, to) ? "q" : ""))
            guard let king = b.squares.firstIndex(of: w ? "K" : "k") else { return true }
            return !b.attacked(king, byWhite: !w)
        }
    }

    static func promotes(_ p: Character, _ to: Int) -> Bool {
        Character(p.lowercased()) == "p" && (to / 8 == 0 || to / 8 == 7)
    }

    /// Every legal move in UCI, promotions to each piece (as chess.js lists them), for tests and the fixture check.
    public func legalMoves() -> [String] {
        var out: [String] = []
        for from in 0..<64 {
            guard let p = squares[from] else { continue }
            for to in legalTargets(from) {
                let m = Board.name(from) + Board.name(to)
                if Board.promotes(p, to) { out += ["q", "r", "b", "n"].map { m + $0 } } else { out.append(m) }
            }
        }
        return out
    }

    /// Is the side to move in check / checkmated?
    public var inCheck: Bool {
        guard let k = squares.firstIndex(of: whiteToMove ? "K" : "k") else { return false }
        return attacked(k, byWhite: !whiteToMove)
    }
    public var isCheckmate: Bool { inCheck && (0..<64).allSatisfy { legalTargets($0).isEmpty } }

    /// The UCI for a tap from `from` to `to` (a promotion becomes a queen, as on the site's default).
    public func uci(from: Int, to: Int) -> String {
        guard let p = squares[from] else { return Board.name(from) + Board.name(to) }
        return Board.name(from) + Board.name(to) + (Board.promotes(p, to) ? "q" : "")
    }

    /// A short name for a move, enough to label it in the line ("Qh7#", "exf7#"; no disambiguation).
    public func label(from: Int, to: Int, mate: Bool) -> String {
        guard let p = squares[from] else { return Board.name(from) + Board.name(to) }
        let kind = Character(p.lowercased()), take = squares[to] != nil || (kind == "p" && from % 8 != to % 8)
        let piece = kind == "p" ? (take ? String(Board.name(from).prefix(1)) : "") : String(kind).uppercased()
        let promo = kind == "p" && (to / 8 == 0 || to / 8 == 7) ? "=Q" : ""
        return piece + (take ? "x" : "") + Board.name(to) + promo + (mate ? "#" : "")
    }

    /// The dots for a picked piece: its legal moves, plus the puzzle's own move from that square (`want`), so the
    /// right answer can always be played, even if the generator and the puzzle ever disagreed.
    public func dests(_ from: Int, want: String?) -> Set<Int> {
        var d = Set(legalTargets(from))
        if let want, want.hasPrefix(Board.name(from)), let to = Board.square(want.dropFirst(2).prefix(2)) { d.insert(to) }
        return d
    }
}

extension Board {
    /// The full FEN after playing `uci` from `fen`: the four fields chess.js compares, then the move counters
    /// (the halfmove clock is reset to 0: nothing on the watch reads it; the fullmove number numbers the moves).
    public static func fen(_ fen: String, after uci: [String]) -> String {
        var b = Board(fen: fen)
        let parts = fen.split(separator: " ")
        var n = parts.count > 5 ? Int(parts[5]) ?? 1 : 1
        for u in uci {
            let black = !b.whiteToMove
            guard b.apply(uci: u) != nil else { break }
            if black { n += 1 }
        }
        return b.fen4 + " 0 \(n)"
    }
}

/// A line of moves from a position, with every position along it, to step through after a puzzle.
/// labels: the moves numbered as in a score sheet ("24.Qxh7+", "Kxh7"); SAN from the set, else UCI.
public struct Line {
    public let boards: [Board]            // boards[0] is the start, boards[i] the position after i moves
    public let lasts: [(Int, Int)?]       // the move that led to boards[i], for the highlight
    public let labels: [String]
    public var count: Int { boards.count - 1 }

    public init(fen: String, uci: [String], san: [String]? = nil) {
        var b = Board(fen: fen)
        var bs = [b]
        var ls: [(Int, Int)?] = [nil]
        var labs: [String] = []
        let parts = fen.split(separator: " ")
        var n = parts.count > 5 ? Int(parts[5]) ?? 1 : 1
        var white = b.whiteToMove
        for (i, u) in uci.enumerated() {
            guard let move = b.apply(uci: u) else { break }
            bs.append(b)
            ls.append(move)
            let s = (san != nil && i < san!.count) ? san![i] : u
            labs.append(white ? "\(n).\(s)" : (i == 0 ? "\(n)...\(s)" : s))
            if !white { n += 1 }
            white.toggle()
        }
        boards = bs
        lasts = ls
        labels = labs
    }
}
