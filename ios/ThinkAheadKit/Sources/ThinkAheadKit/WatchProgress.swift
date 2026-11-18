import Foundation

/*
 The watch's own progress (docs/01-design.md §2.2): a base the iPhone confirmed, plus a log of the results made on this
 watch since. What the watch shows is always the base with the log replayed on top, by the same rules as Chess Lab
 Open, so the numbers match what the iPhone will record. On a watch without the iPhone app the base stays empty
 (rating 1500, as for a new visitor of the site) and the log is the whole history.

 Stored as one file, progress.json, in the watch app's Documents folder.
*/

/// A rating as Open stores it (tac-rating, blind-rating): r, and n rated puzzles so far.
public struct Rating: Codable, Equatable {
    public var r: Int
    public var n: Int
    public init(r: Int = 1500, n: Int = 0) { self.r = r; self.n = n }

    /// Open's Elo update (js/tactics.js saveResult; shared/blind.js for Blind tactics): against the puzzle's Lichess
    /// rating, K = 32 for the first 30 rated puzzles, then 16, rounded as JavaScript's Math.round does.
    public mutating func update(puzzle: Int, won: Bool) {
        let k = n < 30 ? 32.0 : 16.0
        let e = 1 / (1 + pow(10, Double(puzzle - r) / 400))
        r = Int((Double(r) + k * ((won ? 1 : 0) - e) + 0.5).rounded(.down))
        n += 1
    }
}

/// One finished puzzle on this watch, as it is sent to the iPhone (§2.3).
public struct WatchResult: Codable, Equatable {
    public var kind = "result"
    public var v = 2
    public let rid: String           // made once on the watch; the iPhone records each rid once
    public let type: String          // "tactic" | "calc" | "blind"
    public let id: String            // the puzzle's id, as on the site
    public let at: Double            // when it was solved (ms)
    public let sets: String
    // per type, the fields Open's own code records
    public var ok: Bool? = nil        // tactic, blind: right on the first try
    public var late: String? = nil    // tactic: "solved-late" | "miss" (the solution was shown)
    public var score: Double? = nil   // calc: share of the line followed
    public var secs: Int? = nil       // calc
    public var mode: String? = nil    // calc: "play" | "reveal"
    public var plies: Int? = nil      // blind
    public var peek: Bool? = nil      // blind
    public var gaveUp: Bool? = nil    // blind

    public init(rid: String = UUID().uuidString, type: String, id: String, at: Double, sets: String) {
        self.rid = rid; self.type = type; self.id = id; self.at = at; self.sets = sets
    }

    public static func tactic(id: String, ok: Bool, revealed: Bool, at: Double, sets: String, rid: String = UUID().uuidString) -> WatchResult {
        var r = WatchResult(rid: rid, type: "tactic", id: id, at: at, sets: sets)
        r.ok = ok
        r.late = revealed ? "miss" : "solved-late"
        return r
    }

    public static func calc(id: String, score: Double, secs: Int, mode: String, at: Double, sets: String, rid: String = UUID().uuidString) -> WatchResult {
        var r = WatchResult(rid: rid, type: "calc", id: id, at: at, sets: sets)
        r.score = score; r.secs = secs; r.mode = mode
        return r
    }

    /// ok: right on the first try (before any Peek or Give up); the iPhone counts Peek and Give up as a miss.
    public static func blind(id: String, ok: Bool, plies: Int, peek: Bool, gaveUp: Bool, at: Double, sets: String, rid: String = UUID().uuidString) -> WatchResult {
        var r = WatchResult(rid: rid, type: "blind", id: id, at: at, sets: sets)
        r.ok = ok; r.plies = plies; r.peek = peek; r.gaveUp = gaveUp
        return r
    }
}

/// What is recorded about each puzzle, in the compact form of §2.2.
public struct Records: Codable, Equatable {
    public var tactic: [String: [Double]] = [:]   // [ok (1/0), t]
    public var calc: [String: [Double]] = [:]     // [score, t, tries]
    public var blind: [String: [Double]] = [:]    // [n, ok, okN, t]
    public init() {}
}

/// The state the iPhone last confirmed (empty on a watch-only install).
public struct Base: Codable, Equatable {
    public var made: Double = 0
    public var tac = Rating()
    public var blind = Rating()
    public var recs = Records()
    public var folded = 0            // results folded in by compaction, never confirmed by an iPhone (see compact)
    public init() {}
}

/// The iPhone's merged progress, as its site sends it (§2.3, kind "state"; Open's shared/native.js buildState).
public struct PhoneState: Codable {
    public let made: Double
    public let applied: [String]
    public let tac: Rating?
    public let blind: Rating?
    public let recs: Records?
    public let settings: PhoneSettings?

    public init(made: Double, applied: [String], tac: Rating?, blind: Rating?, recs: Records?, settings: PhoneSettings? = nil) {
        self.made = made; self.applied = applied; self.tac = tac; self.blind = blind; self.recs = recs; self.settings = settings
    }

    /// A state file from the iPhone; nil if it isn't one (another kind, or not readable).
    public static func decode(_ data: Data) -> PhoneState? {
        guard let o = try? JSONSerialization.jsonObject(with: data) as? [String: Any], o["kind"] as? String == "state" else { return nil }
        return try? JSONDecoder().decode(PhoneState.self, from: data)
    }
}

/// Open's Blind tactics setting, a default for the watch's own.
public struct PhoneSettings: Codable, Equatable {
    public let plies: Int?
    public let auto: Bool?
}

extension WatchResult {
    /// The result as WatchConnectivity carries it (transferUserInfo takes property-list values): the same fields as the
    /// JSON, which the iPhone's plugin keeps and hands to the site.
    public func userInfo() -> [String: Any] {
        guard let data = try? JSONEncoder().encode(self),
              let o = try? JSONSerialization.jsonObject(with: data) as? [String: Any] else { return [:] }
        return o
    }
}

/// What the watch shows: the base with the log replayed.
public struct Shown: Equatable {
    public var tac: Rating
    public var blind: Rating
    public var recs: Records
}

public struct WatchProgress: Codable, Equatable {
    public var v = 1
    public var sets: String
    public var base = Base()
    public var log: [WatchResult] = []
    public var sent: [String: Double]? = nil     // rid -> when it was last handed to WatchConnectivity (ms)

    /// A result not confirmed this long after it was sent, and no longer in WatchConnectivity's queue, is sent again.
    public static let resendAfter = 10 * 60 * 1000.0

    /// The log may grow to this many results before the oldest are folded into the base.
    public static let compactAbove = 5000

    public init(sets: String) { self.sets = sets }

    /// The base with every result of the log replayed, oldest first. `rating` gives a puzzle's Lichess rating
    /// (the Elo update needs it); a result of a type this version doesn't replay yet stays in the log untouched.
    public func shown(rating: (String, String) -> Int?) -> Shown {
        var s = Shown(tac: base.tac, blind: base.blind, recs: base.recs)
        for r in log.sorted(by: { $0.at < $1.at }) { WatchProgress.replay(r, into: &s, rating: rating) }
        return s
    }

    static func replay(_ r: WatchResult, into s: inout Shown, rating: (String, String) -> Int?) {
        switch r.type {
        case "tactic":
            // Open's TacticsTab.saveResult: the record, and the rating against the puzzle's rating
            let ok = r.ok ?? false
            s.recs.tactic[r.id] = [ok ? 1 : 0, r.at]
            if let pr = rating("tactic", r.id), pr > 0 { s.tac.update(puzzle: pr, won: ok) }
        case "calc":
            // Open's CalcTab.record: the best score is kept and the tries counted
            let prev = s.recs.calc[r.id]
            let score = max(min(1, max(0, r.score ?? 0)), prev?[0] ?? 0)
            s.recs.calc[r.id] = [score, r.at, (prev?[2] ?? 0) + 1]
        case "blind":
            // Open's BlindTactics.record (shared/blind.js): every try adds to the count; the review state (ok, okN, t)
            // follows only a result at least as new as the last one; the rating moves on the first try ever only.
            // Peek or Give up count as a miss, as js/native.js applies a watch result.
            let ok = (r.ok ?? false) && !(r.peek ?? false) && !(r.gaveUp ?? false)
            let before = s.recs.blind[r.id]
            var rec = before ?? [0, 0, 0, 0]                    // [n, ok, okN, t]
            rec[0] += 1
            if before == nil || r.at >= rec[3] { rec[1] = ok ? 1 : 0; rec[2] = ok ? rec[2] + 1 : 0; rec[3] = r.at }
            s.recs.blind[r.id] = rec
            if before == nil, let pr = rating("blind", r.id), pr > 0 { s.blind.update(puzzle: pr, won: ok) }
        default:
            break   // a type this version doesn't know: kept in the log for the iPhone
        }
    }

    public mutating func record(_ r: WatchResult) { log.append(r) }

    /// The results to hand to WatchConnectivity now (§2.3, "at least once"): every unconfirmed result never sent, or
    /// sent `resendAfter` ago and no longer waiting in the system's queue (`outstanding`: the rids still queued).
    public func toSend(now: Double, outstanding: Set<String>) -> [WatchResult] {
        log.filter { r in
            guard !outstanding.contains(r.rid) else { return false }
            guard let at = sent?[r.rid] else { return true }
            return now - at >= WatchProgress.resendAfter
        }.sorted { $0.at < $1.at }
    }

    public mutating func markSent(_ rids: [String], at: Double) {
        var s = sent ?? [:]
        for r in rids { s[r] = at }
        sent = s
    }

    /// A state from the iPhone arrives: it becomes the base, and every result it has recorded leaves the log. What is
    /// left (results made after the iPhone built the state, or not yet delivered) is replayed on top, so nothing just
    /// done disappears.
    public mutating func apply(_ st: PhoneState) {
        guard st.made >= base.made else { return }            // an older state than the one we have: ignore
        var b = Base()
        b.made = st.made
        b.tac = st.tac ?? Rating()
        b.blind = st.blind ?? Rating()
        b.recs = st.recs ?? Records()
        base = b
        let done = Set(st.applied)
        log.removeAll { done.contains($0.rid) }
        let left = Set(log.map(\.rid))
        sent = sent?.filter { left.contains($0.key) }
    }

    /// Keeps the file small on a watch used for a long time without the iPhone app: past `compactAbove` results, the
    /// oldest half is folded into the base. The trade-off: those results can no longer be sent to an iPhone app
    /// installed later (base.folded counts them). Only types the watch replays are folded.
    public mutating func compact(rating: (String, String) -> Int?) {
        guard log.count > WatchProgress.compactAbove else { return }
        let sorted = log.sorted(by: { $0.at < $1.at })
        let cut = sorted.count - WatchProgress.compactAbove / 2
        var s = Shown(tac: base.tac, blind: base.blind, recs: base.recs)
        var keep: [WatchResult] = [], folded = 0
        for (i, r) in sorted.enumerated() {
            if i < cut, ["tactic", "calc", "blind"].contains(r.type) { WatchProgress.replay(r, into: &s, rating: rating); folded += 1 }
            else { keep.append(r) }
        }
        base.tac = s.tac; base.blind = s.blind; base.recs = s.recs; base.folded += folded
        log = keep
    }

    // MARK: the file

    public static func load(from url: URL, sets: String) -> WatchProgress {
        guard let data = try? Data(contentsOf: url), let p = try? JSONDecoder().decode(WatchProgress.self, from: data) else {
            return WatchProgress(sets: sets)
        }
        return p
    }

    public func save(to url: URL) throws {
        let enc = JSONEncoder()
        enc.outputFormatting = [.sortedKeys]
        try enc.encode(self).write(to: url, options: .atomic)
    }
}
