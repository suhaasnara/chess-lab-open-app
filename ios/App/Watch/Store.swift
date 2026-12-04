import SwiftUI
import WatchKit
import WidgetKit
import ThinkAheadKit

/// The watch's own settings (kept on the watch; docs/02-screens.md W5).
enum WatchSettings {
    static let welcomed = "welcomed"
    static let tacticsRange = "tacticsRange"          // "easier" | "near" | "harder"
    static let vibration = "vibration"
    static let autoNextTactics = "autoNextTactics"
    static let autoNextBlind = "autoNextBlind"
    static let autoNextCalc = "autoNextCalc"          // Calculation, Play it: after the whole line solved
    static let calcMode = "calcMode"                  // "play" | "reveal"
    static let blindPlies = "blindPlies"              // 2...16 hidden plies (Open's default: 4)
    static let blindAuto = "blindAuto"                // Auto: the plies follow your streak (Rules.autoStep)
    static let coords = "coords"                      // Board coordinates (Settings), on by default, as on the site
    static let blindRun = "blindRun"                  // Auto's streak
}

/*
 Everything the screens read: the bundled sets (built from Open by tools/build_watch_sets.js, copied in by
 tools/fetch_open.py) and this watch's progress (ThinkAheadKit's WatchProgress: a base the iPhone confirmed, plus a log of
 results made here; docs/01-design.md §2.2). What the watch shows is always the base with the log replayed, by Open's
 rules. The sync with the iPhone app is in Sync.swift.
*/
@MainActor
final class Store: ObservableObject {

    let sets: WatchSets?
    let loadError: String?
    /// Set when progress.json couldn't be read, or not all of it (#266), or when the iPhone sent less progress than the
    /// watch had: what happened to it, for Home.
    @Published private(set) var progressNote: String?
    private let writable: Bool                         // false: an unreadable file is still in place, never save over it
    @Published private(set) var progress: WatchProgress
    @Published private(set) var shown: Shown { didSet { recount() } }
    /// What Home shows beside each set, counted once each time what's shown changes (3 Dec 2026 review: Home filtered
    /// every set, about 30,000 puzzles, on each redraw).
    @Published private(set) var counts = HomeCounts()

    let sync = Sync()
    private let ratings: [String: [String: Int]]      // type -> id -> Lichess rating, for the Elo update
    private let file: URL

    /// What is read from the app bundle before the Store can exist: the sets (about 3.4 MB of JSON) and the rating maps.
    /// Read on a background thread at launch (3 Dec 2026 review: decoding them on the main thread held the first frame).
    struct Bundled: Sendable {
        let sets: WatchSets?
        let error: String?
        let ratings: [String: [String: Int]]

        nonisolated static func read() -> Bundled {
            var s: WatchSets? = nil, err: String? = nil
            if let folder = Bundle.main.resourceURL {
                do { s = try WatchSets.load(from: folder) } catch { err = "\(error)" }
            }
            var r: [String: [String: Int]] = [:]
            for t in SetType.allCases { r[t.rawValue] = Dictionary((s?[t] ?? []).map { ($0.id, $0.r) }, uniquingKeysWith: { a, _ in a }) }
            return Bundled(sets: s, error: err, ratings: r)
        }
    }

    init(_ b: Bundled) {
        let s = b.sets, r = b.ratings
        sets = s
        loadError = b.error
        ratings = r
        let docs = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask)[0]
        file = docs.appendingPathComponent("progress.json")
        let loaded = WatchProgress.open(file, sets: s?.version ?? "")
        let p = loaded.progress
        progressNote = loaded.note
        writable = loaded.writable
        if let a = loaded.keptAside { print("[watch] progress file kept aside as \(a.lastPathComponent)") }
        progress = p
        shown = p.shown(rating: { t, id in r[t]?[id] })
        recount()
        sync.start(self)
        updateGlance()
    }

    struct HomeCounts {
        var missed = 0, calc = 0, due = 0, newBlind = 0
        var untried: [String: Int] = [:]                 // Tactics range ("easier" | "near" | "harder") -> untried in it
    }

    private func recount() {
        var c = HomeCounts()
        c.missed = missedTactics().count
        let ranges = ["easier", "near", "harder"].map { ($0, tacticWindow($0)) }
        for p in sets?[.tactic] ?? [] where shown.recs.tactic[p.id] == nil {
            for (k, w) in ranges where w.contains(p.r) { c.untried[k, default: 0] += 1 }
        }
        c.calc = untriedCalc.count
        c.due = dueBlind().count
        c.newBlind = newBlind().count
        counts = c
    }

    /// The complication's forecast (roadmap #34): tactics to try again and Blind tactics due, now and at each moment one
    /// comes due, written to the App Group folder the complication reads; the complication redraws only when what it
    /// shows changed (watchOS allows a complication only so many redraws a day).
    func updateGlance() {
        let tac = (sets?[.tactic] ?? []).compactMap { shown.recs.tactic[$0.id] }
        let blind = (sets?[.blind] ?? []).compactMap { shown.recs.blind[$0.id] }
        let g = Glance.watch(tactic: tac, blind: blind, rating: shown.tac.n == 0 ? nil : shown.tac.r, now: Store.now)
        if g.write(now: Store.now) { WidgetCenter.shared.reloadAllTimelines() }
    }

    /// Recomputes what the screens show as of now, and the complication's forecast: on opening the app, when the
    /// clock may have moved past a review's due time though nothing in the progress changed.
    func refresh() {
        shown = progress.shown(rating: rating)
        updateGlance()
    }

    private func save() {
        guard writable else { print("[watch] progress not saved: the unreadable file is still in place"); return }
        do { try progress.save(to: file) } catch { print("[watch] progress not saved: \(error)") }
    }

    func markSent(_ rids: [String]) {
        progress.markSent(rids, at: Store.now)
        save()
    }

    /// A state from the iPhone: it becomes the base (the phone's numbers win), confirmed results leave the log, and
    /// Open's Blind tactics setting becomes the watch's default if the watch's own was never changed.
    func apply(_ st: PhoneState) {
        // the iPhone lost history (reinstalled, reset, an older backup): keep this watch's progress first (3 Dec 2026)
        if progress.losesHistory(st) {
            let copy = file.deletingLastPathComponent().appendingPathComponent("progress-before-iphone-\(Int(Store.now)).json")
            do {
                try progress.save(to: copy)
                progressNote = "Your iPhone sent less progress than this watch had (reinstalled or reset?). The watch's copy is kept, and your iPhone will ask whether to bring it in."
                // option B (his call, 3 Dec 2026): hand the whole history back; the iPhone asks before it takes any of it
                if let data = progress.history(rating: rating).json() { sync.sendHistory(data) }
            } catch { print("[watch] state not applied: no copy of this watch's progress could be saved: \(error)"); return }
        }
        progress.apply(st)
        shown = progress.shown(rating: rating)
        save()
        updateGlance()
        let d = UserDefaults.standard
        // never set on the watch: neither the number nor Auto (choosing Auto here used to be replaced once: roadmap #282)
        if d.object(forKey: WatchSettings.blindPlies) == nil, d.object(forKey: WatchSettings.blindAuto) == nil, let s = st.settings {
            if let n = s.plies { d.set(max(2, min(16, n)), forKey: WatchSettings.blindPlies) }
            if let a = s.auto { d.set(a, forKey: WatchSettings.blindAuto) }
        }
    }

    private func rating(_ t: String, _ id: String) -> Int? { ratings[t]?[id] }

    /// Records a finished puzzle; returns the rating change it made in its set (Tactics or Blind tactics; shown as
    /// provisional until the iPhone confirms it), or nil when it wasn't rated (not the first try at that puzzle).
    @discardableResult
    func record(_ r: WatchResult) -> Int? {
        let before = r.type == "blind" ? shown.blind : shown.tac
        progress.record(r)
        progress.compact(rating: rating, onlySent: sync.companion)        // with the iPhone app, never fold what it hasn't been sent
        shown = progress.shown(rating: rating)
        save()
        updateGlance()
        sync.flush()
        let after = r.type == "blind" ? shown.blind : shown.tac
        return after.n == before.n ? nil : after.r - before.r
    }

    static var now: Double { Date().timeIntervalSince1970 * 1000 }

    // MARK: Calculation

    /// Long puzzles not tried yet, easiest first (as Open's Calculation lists them, by rating).
    var untriedCalc: [Puzzle] {
        (sets?[.calc] ?? []).filter { shown.recs.calc[$0.id] == nil && $0.uci.count / 2 >= 4 }.sorted { $0.r < $1.r }
    }
    /// The next one: untried first, then ones not yet fully solved.
    func nextCalc(not current: String? = nil) -> Puzzle? {
        if let p = untriedCalc.first(where: { $0.id != current }) { return p }
        return (sets?[.calc] ?? []).filter { ($0.id != current) && (shown.recs.calc[$0.id]?[0] ?? 0) < 1 }.min { $0.r < $1.r }
    }

    // MARK: Blind tactics

    /// Reviews due now (Open's rule: a miss the next day, a solve after 3, 7, 21 days), oldest first.
    func dueBlind() -> [Puzzle] {
        let at = Store.now
        return (sets?[.blind] ?? []).filter { Rules.due(shown.recs.blind[$0.id], at: at) }
            .sorted { (shown.recs.blind[$0.id]?[3] ?? 0) < (shown.recs.blind[$1.id]?[3] ?? 0) }
    }
    /// New puzzles within 250 of your Blind rating.
    func newBlind() -> [Puzzle] {
        let r = shown.blind.r
        return (sets?[.blind] ?? []).filter { shown.recs.blind[$0.id] == nil && abs($0.r - r) <= 250 }
    }
    /// Due reviews first, then a new one near your rating, then any untried one closest to it.
    func nextBlind(not current: String? = nil) -> Puzzle? {
        if let p = dueBlind().first(where: { $0.id != current }) { return p }
        if let p = newBlind().filter({ $0.id != current }).randomElement() { return p }
        let r = shown.blind.r
        return (sets?[.blind] ?? []).filter { shown.recs.blind[$0.id] == nil && $0.id != current }.min { abs($0.r - r) < abs($1.r - r) }
    }

    // MARK: Tactics

    /// The rating window for Tactics (W5): ±250 around your rating, shifted 200 down or up for Easier / Harder.
    func tacticWindow(_ range: String) -> ClosedRange<Int> {
        let c = shown.tac.r + (range == "easier" ? -200 : range == "harder" ? 200 : 0)
        return (c - 250)...(c + 250)
    }

    /// Puzzles in the window you haven't tried yet (the number on Home).
    func untriedTactics(_ range: String) -> [Puzzle] {
        let w = tacticWindow(range)
        return (sets?[.tactic] ?? []).filter { shown.recs.tactic[$0.id] == nil && w.contains($0.r) }
    }

    /// Misses to try again (roadmap #285): puzzles whose last try was a miss, from the next day on, oldest first, at any
    /// rating. Solving one clears it; missing it again brings it back the day after.
    func missedTactics() -> [Puzzle] {
        let at = Store.now
        return (sets?[.tactic] ?? []).filter { Rules.missDue(shown.recs.tactic[$0.id], at: at) }
            .sorted { (shown.recs.tactic[$0.id]?[1] ?? 0) < (shown.recs.tactic[$1.id]?[1] ?? 0) }
    }

    /// The next puzzle: a miss to try again first (#285); then an untried one in the window; if none is left there, any
    /// untried one closest to the window.
    func nextTactic(_ range: String, not current: String? = nil) -> Puzzle? {
        if let p = missedTactics().first(where: { $0.id != current }) { return p }
        let pool = untriedTactics(range).filter { $0.id != current }
        if let p = pool.randomElement() { return p }
        let w = tacticWindow(range), mid = (w.lowerBound + w.upperBound) / 2
        return (sets?[.tactic] ?? []).filter { shown.recs.tactic[$0.id] == nil && $0.id != current }
            .min { abs($0.r - mid) < abs($1.r - mid) }
    }

    // MARK: Haptics

    static var vibrate: Bool { UserDefaults.standard.object(forKey: WatchSettings.vibration) as? Bool ?? true }
    static func buzz(_ ok: Bool) { if vibrate { WKInterfaceDevice.current().play(ok ? .success : .failure) } }
    /// A right move: a lighter rising tap while the line goes on, the success buzz when it finishes the puzzle
    /// (27 Nov 2026, roadmap #278: every right move felt like the end).
    static func right(_ done: Bool) { if vibrate { WKInterfaceDevice.current().play(done ? .success : .directionUp) } }
    /// A light tick for a tap that isn't a legal move: ignored, not counted.
    static func nudge() { if vibrate { WKInterfaceDevice.current().play(.click) } }
}
