import Foundation

/*
 PGN sharing (roadmap #34).
 - Out of the watch: a puzzle as a PGN game (its start position as a FEN tag, then the moves), so it can be sent by
   Messages or Mail and opened in any chess program; the Lichess link for Tactics and Calculation.
 - Into the iPhone app: a .pgn file opened from Files, Mail or another app's share sheet is read here (any common text
   encoding) before the page gets it.
 The sets already carry every move in SAN (tools/build_watch_sets.js, from chess.js), so nothing is recomputed here:
 only the move numbers, which follow from the FEN's side to move and move number.
*/
public enum PGN {
    /// "18... Qh4 19. Bxf7+ Ke7 20. Bxh5": the moves from `fen`, numbered as PGN numbers them.
    public static func movetext(fen: String, san: [String]) -> String {
        let f = fen.split(separator: " ")
        var white = f.count < 2 || f[1] != "b"
        var number = f.count >= 6 ? max(1, Int(f[5]) ?? 1) : 1
        var out: [String] = []
        for (i, m) in san.enumerated() {
            if white { out.append("\(number). \(m)") } else if i == 0 { out.append("\(number)... \(m)") } else { out.append(m) }
            if !white { number += 1 }
            white.toggle()
        }
        return out.joined(separator: " ")
    }

    /// A tag value: backslashes and quotes escaped, one line.
    public static func tag(_ s: String) -> String {
        s.replacingOccurrences(of: "\\", with: "\\\\").replacingOccurrences(of: "\"", with: "\\\"")
            .replacingOccurrences(of: "\n", with: " ").replacingOccurrences(of: "\r", with: " ")
    }

    /// The Lichess puzzle a watch puzzle came from (Blind tactics' ids are "bt-" and the Lichess id).
    public static func link(_ p: Puzzle) -> URL? {
        let id = p.id.hasPrefix("bt-") ? String(p.id.dropFirst(3)) : p.id
        guard !id.isEmpty, id.allSatisfy({ $0.isASCII && ($0.isLetter || $0.isNumber) }) else { return nil }
        return URL(string: "https://lichess.org/training/" + id)
    }

    private static let names: [SetType: String] = [.tactic: "Tactics", .calc: "Calculation", .blind: "Blind tactics"]

    /// A puzzle as a PGN game. Tactics and Calculation start where Lichess does, before the opponent's move that sets the
    /// puzzle; Blind tactics start 16 plies earlier, with a note where the hidden moves end.
    public static func puzzle(_ p: Puzzle, type: SetType) -> String {
        let blind = type == .blind
        let tags: [(String, String)] = [
            ("Event", "Think Ahead: \(names[type] ?? "Puzzle")"),
            ("Site", link(p)?.absoluteString ?? "Think Ahead"),
            ("Date", "????.??.??"), ("Round", "-"), ("White", "?"), ("Black", "?"), ("Result", "*"),
            ("SetUp", "1"), ("FEN", p.fen)
        ]
        let head = tags.map { "[\($0.0) \"\(tag($0.1))\"]" }.joined(separator: "\n")
        let note = "{Puzzle \(p.id), rated \(p.r), \(p.m)}"
        var body = movetext(fen: p.fen, san: p.san)
        if blind {
            // the hidden moves, a note, then the solution numbered from the position they lead to ("24... Qh4" after
            // a note, as PGN writes a Black move that follows a comment)
            body = movetext(fen: p.fen, san: p.hiddenSan) + " {The puzzle starts here} "
                + movetext(fen: Board.fen(p.fen, after: p.hiddenUci), san: p.san)
        }
        return head + "\n\n" + note + " " + body + " *\n"
    }

    /// The text of a PGN file, from its bytes: UTF-8 (with or without a byte order mark), UTF-16 with a mark, or else
    /// Windows Latin-1, as older chess programs write. nil for something that isn't a PGN (no tag and no "1." move) or
    /// is bigger than `limit` bytes.
    public static func text(_ data: Data, limit: Int = 8 << 20) -> String? {
        guard !data.isEmpty, data.count <= limit else { return nil }
        let b = [UInt8](data.prefix(3))
        var s: String?
        if b.count >= 2, (b[0] == 0xFF && b[1] == 0xFE) || (b[0] == 0xFE && b[1] == 0xFF) {
            s = String(data: data, encoding: .utf16)
        } else if b.count >= 3, b[0] == 0xEF, b[1] == 0xBB, b[2] == 0xBF {
            s = String(data: data.dropFirst(3), encoding: .utf8)
        } else {
            s = String(data: data, encoding: .utf8) ?? String(data: data, encoding: .windowsCP1252)
        }
        guard let t = s?.replacingOccurrences(of: "\r\n", with: "\n"), !t.contains("\u{0}") else { return nil }
        return looksLikePGN(t) ? t : nil
    }

    /// A tag pair ([Event "…"]) or a first move ("1." or "1...") somewhere near the start.
    public static func looksLikePGN(_ t: String) -> Bool {
        let head = t.prefix(4096)
        return head.range(of: #"\[[A-Za-z0-9_]+\s+"[^"]*"\]"#, options: .regularExpression) != nil
            || head.range(of: #"(^|\s)1\.(\.\.)?\s*[KQRBNOa-h]"#, options: .regularExpression) != nil
    }
}
