import Foundation

/*
 The three puzzle sets the watch carries, as Open's tools/build_watch_sets.js writes them
 (docs/01-design.md §2.1): tactics.json, calc.json, blind.json, and manifest.json. Every file names its sets version
 ("open-<commit>-<sha8>") and `made`, the Open commit's time; a line of moves is one string, moves separated by spaces.
*/

/// One puzzle of any set. Tactics and Calculation: `fen` is Lichess's (before the opponent's setup move) and `u[0]`
/// is that setup move. Blind tactics: `fen` is 16 plies before the puzzle, `hu`/`hs` are the 16 hidden moves (the last
/// one sets the puzzle), and `u`/`s` the solution from the real position, your move first.
public struct Puzzle: Codable, Equatable, Identifiable, Sendable {
    public let id: String
    public let fen: String
    public let r: Int            // the Lichess rating
    public let m: String         // the motif ("fork", "mateIn2", ...)
    public let u: String
    public let s: String
    public let hu: String?
    public let hs: String?

    public var uci: [String] { u.split(separator: " ").map(String.init) }
    public var san: [String] { s.split(separator: " ").map(String.init) }
    public var hiddenUci: [String] { (hu ?? "").split(separator: " ").map(String.init) }
    public var hiddenSan: [String] { (hs ?? "").split(separator: " ").map(String.init) }

    public init(id: String, fen: String, r: Int, m: String, u: String, s: String, hu: String? = nil, hs: String? = nil) {
        self.id = id; self.fen = fen; self.r = r; self.m = m; self.u = u; self.s = s; self.hu = hu; self.hs = hs
    }
}

public struct PuzzleSet: Codable, Sendable {
    public let v: Int
    public let type: String      // "tactic" | "calc" | "blind"
    public let sets: String      // the sets version
    public let made: Double      // ms
    public let n: Int
    public let items: [Puzzle]
}

public enum SetType: String, Codable, CaseIterable, Sendable {
    case tactic, calc, blind
    public var file: String { ["tactic": "tactics.json", "calc": "calc.json", "blind": "blind.json"][rawValue]! }
}

public enum WatchSetsError: Error, Equatable {
    case missing(String)
    case mismatched(String)
}

/// Sendable: the watch app reads the sets on a background thread and hands them to the main one (3 Dec 2026).
public struct WatchSets: Sendable {
    public let version: String
    public let made: Double
    public let sets: [SetType: PuzzleSet]

    public subscript(_ t: SetType) -> [Puzzle] { sets[t]?.items ?? [] }

    /// Reads the three files from a folder (the app bundle's resources, or a build folder in tests). Every file must
    /// be there and name the same version, so the watch never mixes puzzles from two builds.
    public static func load(from folder: URL) throws -> WatchSets {
        var out: [SetType: PuzzleSet] = [:]
        for t in SetType.allCases {
            let url = folder.appendingPathComponent(t.file)
            guard let data = try? Data(contentsOf: url) else { throw WatchSetsError.missing(t.file) }
            let set = try JSONDecoder().decode(PuzzleSet.self, from: data)
            guard set.type == t.rawValue, set.n == set.items.count else { throw WatchSetsError.mismatched(t.file) }
            out[t] = set
        }
        let versions = Set(out.values.map(\.sets))
        guard versions.count == 1, let v = versions.first, let made = out[.tactic]?.made else {
            throw WatchSetsError.mismatched("versions differ: \(versions.sorted())")
        }
        return WatchSets(version: v, made: made, sets: out)
    }
}
