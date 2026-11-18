import SwiftUI
import WatchKit
import ThinkAheadKit

/// The watch's own settings (kept on the watch; docs/02-screens.md W5).
enum WatchSettings {
    static let welcomed = "welcomed"
    static let tacticsRange = "tacticsRange"          // "easier" | "near" | "harder"
    static let vibration = "vibration"
    static let autoNextTactics = "autoNextTactics"
}

/*
 Everything the screens read: the bundled sets (built from Chess Lab Open by tools/build_watch_sets.js, copied in by
 tools/fetch_open.py) and this watch's progress (ThinkAheadKit's WatchProgress: a base the iPhone confirmed, plus a log of
 results made here; docs/01-design.md §2.2). What the watch shows is always the base with the log replayed, by Open's
 rules. Sync with the iPhone comes in PR 12; until then the footer says "Progress on this watch".
*/
@MainActor
final class Store: ObservableObject {
    static let shared = Store()

    let sets: WatchSets?
    let loadError: String?
    @Published private(set) var progress: WatchProgress
    @Published private(set) var shown: Shown

    private let ratings: [String: [String: Int]]      // type -> id -> Lichess rating, for the Elo update
    private let file: URL

    init() {
        var s: WatchSets? = nil, err: String? = nil
        if let folder = Bundle.main.resourceURL {
            do { s = try WatchSets.load(from: folder) } catch { err = "\(error)" }
        }
        sets = s
        loadError = err
        var r: [String: [String: Int]] = [:]
        for t in SetType.allCases { r[t.rawValue] = Dictionary((s?[t] ?? []).map { ($0.id, $0.r) }, uniquingKeysWith: { a, _ in a }) }
        ratings = r
        let docs = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask)[0]
        file = docs.appendingPathComponent("progress.json")
        let p = WatchProgress.load(from: file, sets: s?.version ?? "")
        progress = p
        shown = p.shown(rating: { t, id in r[t]?[id] })
    }

    private func rating(_ t: String, _ id: String) -> Int? { ratings[t]?[id] }

    /// Records a finished puzzle; returns the rating change it made (shown as provisional until the iPhone confirms).
    @discardableResult
    func record(_ r: WatchResult) -> Int {
        let before = shown.tac.r
        progress.record(r)
        progress.compact(rating: rating)
        shown = progress.shown(rating: rating)
        do { try progress.save(to: file) } catch { print("[watch] progress not saved: \(error)") }
        return shown.tac.r - before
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

    /// The next puzzle: an untried one in the window; if none is left there, any untried one closest to the window.
    func nextTactic(_ range: String, not current: String? = nil) -> Puzzle? {
        let pool = untriedTactics(range).filter { $0.id != current }
        if let p = pool.randomElement() { return p }
        let w = tacticWindow(range), mid = (w.lowerBound + w.upperBound) / 2
        return (sets?[.tactic] ?? []).filter { shown.recs.tactic[$0.id] == nil && $0.id != current }
            .min { abs($0.r - mid) < abs($1.r - mid) }
    }

    // MARK: Haptics

    static var vibrate: Bool { UserDefaults.standard.object(forKey: WatchSettings.vibration) as? Bool ?? true }
    static func buzz(_ ok: Bool) { if vibrate { WKInterfaceDevice.current().play(ok ? .success : .failure) } }
    /// A light tick for a tap that isn't a legal move: ignored, not counted.
    static func nudge() { if vibrate { WKInterfaceDevice.current().play(.click) } }
}
