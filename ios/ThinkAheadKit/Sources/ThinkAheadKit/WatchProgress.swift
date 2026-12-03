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

    /// Every record at its full length (Rules, Home and the lists index them; a short one from a state would trap).
    public func padded() -> Records {
        func pad(_ d: [String: [Double]], _ n: Int) -> [String: [Double]] { d.mapValues { $0.count >= n ? $0 : $0 + Array(repeating: 0, count: n - $0.count) } }
        var r = self; r.tactic = pad(tactic, 2); r.calc = pad(calc, 3); r.blind = pad(blind, 4); return r
    }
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
        let d = JSONDecoder()
        d.userInfo[Loose.key] = true          // one odd value from the site never loses the whole state (Loose)
        return try? d.decode(PhoneState.self, from: data)
    }
}

/// The watch's whole progress, handed back to the iPhone when a state shows the iPhone lost history (reinstalled, reset,
/// an older backup: `WatchProgress.losesHistory`). The site asks before it brings any of it in (option B, his call,
/// 3 Dec 2026). The same shapes as a state: records by set, the two ratings.
public struct WatchHistory: Codable, Equatable {
    public var kind = "history"
    public var v = 1
    public let made: Double
    public let sets: String
    public let tac: Rating
    public let blind: Rating
    public let recs: Records

    public func json() -> Data? { try? JSONEncoder().encode(self) }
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
    public var sends: [String: Int]? = nil       // rid -> how many times it was handed over (the back-off below)

    /// A result not confirmed this long after it was sent, and no longer in WatchConnectivity's queue, is sent again.
    /// Each further send waits twice as long, up to a day (27 Nov 2026, roadmap #272: with the iPhone app not opened for
    /// weeks, every new puzzle re-sent the whole unconfirmed log every 10 minutes).
    public static let resendAfter = 10 * 60 * 1000.0
    public static let resendMax = 24 * 60 * 60 * 1000.0
    public func resendWait(_ rid: String) -> Double {
        let n = max(1, sends?[rid] ?? 1)
        return min(WatchProgress.resendMax, WatchProgress.resendAfter * pow(2, Double(min(n - 1, 20))))
    }

    /// The log may grow to this many results before the oldest are folded into the base.
    public static let compactAbove = 5000
    /// How far ahead of the watch's clock a base may claim to be before `apply` treats its time as wrong: a day.
    public static let clockSlack = 24 * 60 * 60 * 1000.0

    public init(sets: String) { self.sets = sets }

    /// The base with every result of the log replayed, oldest first. `rating` gives a puzzle's Lichess rating
    /// (the Elo update needs it); a result of a type this version doesn't replay yet stays in the log untouched.
    public func shown(rating: (String, String) -> Int?) -> Shown {
        var s = Shown(tac: base.tac, blind: base.blind, recs: base.recs)
        for r in log.sorted(by: { $0.at < $1.at }) { WatchProgress.replay(r, into: &s, rating: rating) }
        return s
    }

    /// A record padded to its length: a short array from a state (an older or damaged one) would trap on an index
    /// (27 Nov 2026, roadmap #282).
    static func padded(_ a: [Double]?, _ n: Int) -> [Double]? {
        guard let a else { return nil }
        return a.count >= n ? a : a + Array(repeating: 0, count: n - a.count)
    }

    static func replay(_ r: WatchResult, into s: inout Shown, rating: (String, String) -> Int?) {
        switch r.type {
        case "tactic":
            // Open's TacticsTab.saveResult (26 Nov 2026, roadmap #260): the record follows the newest try only, and the
            // rating moves against the puzzle's rating on the first try ever (a puzzle the iPhone already has in the
            // base is not rated again here)
            let ok = r.ok ?? false
            let before = padded(s.recs.tactic[r.id], 2)
            if before == nil || r.at >= (before?[1] ?? 0) { s.recs.tactic[r.id] = [ok ? 1 : 0, r.at] }
            if before == nil, let pr = rating("tactic", r.id), pr > 0 { s.tac.update(puzzle: pr, won: ok) }
        case "calc":
            // Open's CalcTab.record: the best score is kept and the tries counted
            let prev = padded(s.recs.calc[r.id], 3)
            let score = max(min(1, max(0, r.score ?? 0)), prev?[0] ?? 0)
            s.recs.calc[r.id] = [score, r.at, (prev?[2] ?? 0) + 1]
        case "blind":
            // Open's BlindTactics.record (shared/blind.js): every try adds to the count; the review state (ok, okN, t)
            // follows only a result at least as new as the last one; the rating moves on the first try ever only.
            // Peek or Give up count as a miss, as js/native.js applies a watch result.
            let ok = (r.ok ?? false) && !(r.peek ?? false) && !(r.gaveUp ?? false)
            let before = padded(s.recs.blind[r.id], 4)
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
            return now - at >= resendWait(r.rid)
        }.sorted { $0.at < $1.at }
    }

    public mutating func markSent(_ rids: [String], at: Double) {
        var s = sent ?? [:], n = sends ?? [:]
        for r in rids { s[r] = at; n[r] = (n[r] ?? 0) + 1 }
        sent = s; sends = n
    }

    /// A state from the iPhone arrives: it becomes the base, and every result it has recorded leaves the log. What is
    /// left (results made after the iPhone built the state, or not yet delivered) is replayed on top, so nothing just
    /// done disappears.
    ///
    /// An older state than the base is ignored, unless the base claims a time more than a day ahead of `now`: it was made
    /// by an iPhone whose clock was wrong, and keeping it would lock out every later state (3 Dec 2026 review).
    public mutating func apply(_ st: PhoneState, now: Double = Date().timeIntervalSince1970 * 1000) {
        let baseFromTheFuture = base.made > now + WatchProgress.clockSlack
        guard st.made >= base.made || baseFromTheFuture else { return }
        var b = Base()
        b.made = st.made
        b.tac = st.tac ?? Rating()
        b.blind = st.blind ?? Rating()
        b.recs = (st.recs ?? Records()).padded()
        // results folded in by compaction never reached an iPhone: their records stay where the state has none
        // (27 Nov 2026, roadmap #282: a first state after compaction dropped 2,500+ results of a watch used alone)
        if base.folded > 0 {
            for (k, v) in base.recs.tactic where b.recs.tactic[k] == nil { b.recs.tactic[k] = v }
            for (k, v) in base.recs.calc where b.recs.calc[k] == nil { b.recs.calc[k] = v }
            for (k, v) in base.recs.blind where b.recs.blind[k] == nil { b.recs.blind[k] = v }
            b.folded = base.folded
        }
        base = b
        let done = Set(st.applied)
        log.removeAll { done.contains($0.rid) }
        let left = Set(log.map(\.rid))
        sent = sent?.filter { left.contains($0.key) }
        sends = sends?.filter { left.contains($0.key) }
    }

    /// True when applying this state would take the watch back: it is newer than the base (so `apply` takes it) but has
    /// fewer rated games in Tactics or Blind tactics than the base. Ratings only count up, so the iPhone has lost history:
    /// the app reinstalled, a reset, or an older backup restored (3 Dec 2026 review). The watch keeps a copy first.
    public func losesHistory(_ st: PhoneState, now: Double = Date().timeIntervalSince1970 * 1000) -> Bool {
        guard st.made >= base.made || base.made > now + WatchProgress.clockSlack else { return false }
        return (st.tac?.n ?? 0) < base.tac.n || (st.blind?.n ?? 0) < base.blind.n
    }

    /// What the watch has (the base with the log replayed), to hand back to an iPhone that lost it.
    public func history(rating: (String, String) -> Int?, now: Double = Date().timeIntervalSince1970 * 1000) -> WatchHistory {
        let s = shown(rating: rating)
        return WatchHistory(made: now, sets: sets, tac: s.tac, blind: s.blind, recs: s.recs)
    }

    /// Keeps the file small on a watch used for a long time without the iPhone app: past `compactAbove` results, the
    /// oldest half is folded into the base. The trade-off: those results can no longer be sent to an iPhone app
    /// installed later (base.folded counts them). Only types the watch replays are folded. With the iPhone app installed
    /// (`onlySent`), only results already handed to the system for delivery are folded, so none is lost on the way
    /// (3 Dec 2026 review); the oldest results are folded first.
    public mutating func compact(rating: (String, String) -> Int?, onlySent: Bool = false) {
        guard log.count > WatchProgress.compactAbove else { return }
        let sorted = log.sorted(by: { $0.at < $1.at })
        var cut = sorted.count - WatchProgress.compactAbove / 2
        var s = Shown(tac: base.tac, blind: base.blind, recs: base.recs)
        var keep: [WatchResult] = [], folded = 0
        for r in sorted {
            let foldable = ["tactic", "calc", "blind"].contains(r.type) && (!onlySent || sent?[r.rid] != nil)
            if cut > 0, foldable { WatchProgress.replay(r, into: &s, rating: rating); folded += 1; cut -= 1 }
            else { keep.append(r) }
        }
        base.tac = s.tac; base.blind = s.blind; base.recs = s.recs; base.folded += folded
        log = keep
    }

    // MARK: the file

    /// What reading progress.json found (26 Nov 2026, roadmap #266: any read or decode failure used to give empty
    /// progress, which the next save wrote over the file).
    public struct Loaded {
        public var progress: WatchProgress
        /// Where the file that could not be read (or not all of it) was kept, so nothing is lost.
        public var keptAside: URL? = nil
        /// Log entries that could not be read (the rest of the file was).
        public var dropped = 0
        /// False when an unreadable file could not be moved aside: saving would replace it, so the watch must not save.
        public var writable = true
        /// In plain words, for Home; nil when the file was read whole (or there was none yet).
        public var note: String? = nil
    }

    /// Reads the progress file. No file yet: new progress. A file that can't be read or isn't progress: it is moved aside
    /// (progress-unreadable-<time>.json) and new progress starts. A file read only in part (some log entries unreadable):
    /// what could be read is used, and a copy of the file is kept aside. Fields added in later versions, or missing
    /// from older ones, take their defaults instead of failing the whole file.
    public static func open(_ url: URL, sets: String, now: Date = Date(), files: FileManager = .default) -> Loaded {
        guard files.fileExists(atPath: url.path) else { return Loaded(progress: WatchProgress(sets: sets)) }
        let aside = url.deletingLastPathComponent().appendingPathComponent("progress-unreadable-\(stamp(now)).json")
        if let data = try? Data(contentsOf: url), let read = try? JSONDecoder().decode(Lenient.self, from: data) {
            guard read.dropped > 0 else { return Loaded(progress: read.progress) }
            let kept = (try? files.copyItem(at: url, to: aside)) != nil
            return Loaded(progress: read.progress, keptAside: kept ? aside : nil, dropped: read.dropped, writable: kept,
                          note: "\(read.dropped) result\(read.dropped == 1 ? "" : "s") in your progress file couldn't be read. "
                            + (kept ? "A copy of the file was kept." : "The file is left as it is and nothing new is saved over it."))
        }
        let moved = (try? files.moveItem(at: url, to: aside)) != nil
        return Loaded(progress: WatchProgress(sets: sets), keptAside: moved ? aside : nil, writable: moved,
                      note: "Your progress file couldn't be read. " + (moved
                        ? "It was kept aside and new progress started; the iPhone app still has what it had synced."
                        : "It is left as it is and nothing is saved over it until the app is reinstalled or updated."))
    }

    /// The old reader, kept for callers that only want the progress.
    public static func load(from url: URL, sets: String) -> WatchProgress { open(url, sets: sets).progress }

    public func save(to url: URL) throws {
        let enc = JSONEncoder()
        enc.outputFormatting = [.sortedKeys]
        try enc.encode(self).write(to: url, options: .atomic)
    }

    private static func stamp(_ d: Date) -> String {
        let f = DateFormatter()
        f.locale = Locale(identifier: "en_US_POSIX")
        f.timeZone = TimeZone(identifier: "UTC")
        f.dateFormat = "yyyyMMdd-HHmmss"
        return f.string(from: d)
    }
}

// MARK: reading leniently (#266)
//
// The synthesized decoders need every stored field, so a field added in a later version (or missing from an older file)
// failed the whole file. These take a default for anything missing, and read the log entry by entry.

extension Rating {
    enum CodingKeys: String, CodingKey { case r, n }
    public init(from d: Decoder) throws {
        let c = try d.container(keyedBy: CodingKeys.self)
        // a number Open wrote as 1500.6 (or "1500") is still a rating: rounded, never a failed state (3 Dec 2026 review)
        if d.userInfo[Loose.key] as? Bool == true {
            self.init(r: Loose.int(c, .r) ?? 1500, n: Loose.int(c, .n) ?? 0)
        } else {
            self.init(r: try c.decodeIfPresent(Int.self, forKey: .r) ?? 1500, n: try c.decodeIfPresent(Int.self, forKey: .n) ?? 0)
        }
    }
}

/// Reading a state from the iPhone's site as JavaScript would (3 Dec 2026 review): one odd value (a null, or a number in a
/// string, from an older export) used to fail the whole state, and the watch then ignored every state silently.
enum Loose {
    /// Set on the decoder of a state from the iPhone (PhoneState.decode) only.
    static let key = CodingUserInfoKey(rawValue: "thinkahead.loose")!

    /// One value of a record: a number; a number in a string; anything else 0 (Open reads such values as `x||0`).
    struct Number: Decodable {
        let value: Double
        init(from d: Decoder) throws {
            let c = try d.singleValueContainer()
            if let x = try? c.decode(Double.self), x.isFinite { value = x }
            else if let b = try? c.decode(Bool.self) { value = b ? 1 : 0 }
            else if let s = try? c.decode(String.self), let x = Double(s), x.isFinite { value = x }
            else { value = 0 }
        }
    }

    /// A record that is a list survives an odd value; one that isn't a list is dropped on its own.
    struct Record: Decodable {
        let values: [Double]?
        init(from d: Decoder) throws { values = (try? d.singleValueContainer().decode([Number].self))?.map(\.value) }
    }

    static func records<K: CodingKey>(_ c: KeyedDecodingContainer<K>, _ k: K) -> [String: [Double]] {
        guard let d = try? c.decodeIfPresent([String: Record].self, forKey: k) else { return [:] }
        return d.compactMapValues(\.values)
    }

    static func int<K: CodingKey>(_ c: KeyedDecodingContainer<K>, _ k: K) -> Int? {
        guard let x = (try? c.decodeIfPresent(Number.self, forKey: k)).flatMap({ $0 })?.value else { return nil }
        return Rules.whole(x)
    }
}

extension Records {
    enum CodingKeys: String, CodingKey { case tactic, calc, blind }
    public init(from d: Decoder) throws {
        let c = try d.container(keyedBy: CodingKeys.self)
        self.init()
        if d.userInfo[Loose.key] as? Bool == true {
            tactic = Loose.records(c, .tactic); calc = Loose.records(c, .calc); blind = Loose.records(c, .blind)
            return
        }
        // the watch's own progress.json stays strict: a part that can't be read keeps the file aside (#266), it is never
        // trimmed and then saved over
        tactic = try c.decodeIfPresent([String: [Double]].self, forKey: .tactic) ?? [:]
        calc = try c.decodeIfPresent([String: [Double]].self, forKey: .calc) ?? [:]
        blind = try c.decodeIfPresent([String: [Double]].self, forKey: .blind) ?? [:]
    }
}

extension Base {
    enum CodingKeys: String, CodingKey { case made, tac, blind, recs, folded }
    public init(from d: Decoder) throws {
        let c = try d.container(keyedBy: CodingKeys.self)
        self.init()
        made = try c.decodeIfPresent(Double.self, forKey: .made) ?? 0
        tac = try c.decodeIfPresent(Rating.self, forKey: .tac) ?? Rating()
        blind = try c.decodeIfPresent(Rating.self, forKey: .blind) ?? Rating()
        recs = try c.decodeIfPresent(Records.self, forKey: .recs) ?? Records()
        folded = (try? c.decodeIfPresent(Int.self, forKey: .folded)) ?? 0
    }
}

extension WatchResult {
    enum CodingKeys: String, CodingKey { case kind, v, rid, type, id, at, sets, ok, late, score, secs, mode, plies, peek, gaveUp }
    /// rid, type, id and at are what make a result; without them an entry can't be sent or replayed.
    public init(from d: Decoder) throws {
        let c = try d.container(keyedBy: CodingKeys.self)
        self.init(rid: try c.decode(String.self, forKey: .rid), type: try c.decode(String.self, forKey: .type),
                  id: try c.decode(String.self, forKey: .id), at: try c.decode(Double.self, forKey: .at),
                  sets: try c.decodeIfPresent(String.self, forKey: .sets) ?? "")
        kind = try c.decodeIfPresent(String.self, forKey: .kind) ?? "result"
        v = try c.decodeIfPresent(Int.self, forKey: .v) ?? 2
        ok = try? c.decodeIfPresent(Bool.self, forKey: .ok)
        late = try? c.decodeIfPresent(String.self, forKey: .late)
        score = try? c.decodeIfPresent(Double.self, forKey: .score)
        secs = try? c.decodeIfPresent(Int.self, forKey: .secs)
        mode = try? c.decodeIfPresent(String.self, forKey: .mode)
        plies = try? c.decodeIfPresent(Int.self, forKey: .plies)
        peek = try? c.decodeIfPresent(Bool.self, forKey: .peek)
        gaveUp = try? c.decodeIfPresent(Bool.self, forKey: .gaveUp)
    }
}

extension WatchProgress {
    enum CodingKeys: String, CodingKey { case v, sets, base, log, sent, sends }
    public init(from d: Decoder) throws { self = try Lenient(from: d).progress }
}

/// One log entry, or nil if it can't be read (the others still are).
private struct Entry: Decodable {
    let result: WatchResult?
    init(from d: Decoder) throws { result = try? WatchResult(from: d) }
}

/// The progress, and how many log entries were left out. A missing field takes its default; a field that is there but
/// isn't what it should be (the base, the records, the log not being a list) fails the whole file, which is then kept
/// aside: only single log entries may be left out, and they are counted.
private struct Lenient: Decodable {
    var progress: WatchProgress
    var dropped = 0
    init(from d: Decoder) throws {
        let c = try d.container(keyedBy: WatchProgress.CodingKeys.self)
        progress = WatchProgress(sets: try c.decodeIfPresent(String.self, forKey: .sets) ?? "")
        progress.v = (try? c.decodeIfPresent(Int.self, forKey: .v)) ?? 1
        progress.base = try c.decodeIfPresent(Base.self, forKey: .base) ?? Base()
        let entries = try c.decodeIfPresent([Entry].self, forKey: .log) ?? []
        progress.log = entries.compactMap(\.result)
        dropped = entries.count - progress.log.count
        progress.sent = try? c.decodeIfPresent([String: Double].self, forKey: .sent)
        progress.sends = try? c.decodeIfPresent([String: Int].self, forKey: .sends)
    }
}
