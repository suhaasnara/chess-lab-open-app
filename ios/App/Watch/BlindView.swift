import SwiftUI
import ThinkAheadKit

/*
 Blind tactics (docs/02-screens.md W4), brought over from the private watch app's BlindView (import_private_swift.py) and
 recorded by Open's rules (shared/blind.js):
 - the board shows the position a few plies before the puzzle and stays there; the hidden moves are right under it;
   picture the position after them, then tap the squares of your move (from, then to) on the board as it is;
 - a tap that isn't a legal move in the real position says so and is not a miss; no move dots here (they would give
   the position away);
 - a wrong move is a miss (only the first try counts) and you try again; any mate counts;
 - Peek shows the real position for 2 seconds and counts as a miss; Give up shows the solution;
 - one result per puzzle, at the first try's outcome; reviews come back after 3, 7, 21 days (a miss the next day);
 - Auto (Settings): one more hidden ply after 3 clean solves in a row, one fewer after 2 misses (Rules.autoStep).
 When it's over the board plays it all out (the hidden moves, then the solution); ‹ › or the Digital Crown step through.
*/
/// The most hidden plies this watch shows. The sets carry 16 before each puzzle (Open's tools/build_watch_sets.js), the
/// site's own maximum, so 16 is the cap; 40 and 41 mm watches stop at 8, where 16 shrank the moves to 6.6 pt (roadmap #284).
let blindMaxPlies = watchScreen.width < 180 ? 8 : 16

struct BlindSession: View {
    @EnvironmentObject var store: Store
    @AppStorage(WatchSettings.blindPlies) private var plies = 4
    @State private var current: Puzzle?
    @State private var currentPlies = 4

    var body: some View {
        Group {
            if let z = current {
                // the puzzle records the plies it really hid (blindMaxPlies: 8 on 40 and 41 mm watches)
                BlindView(z: z, plies: min(currentPlies, blindMaxPlies)) { next(z.id) }
                    .id(z.id)
            } else {
                // all tried and none due yet is not "every one tried" (roadmap #282)
                Text(store.sets == nil ? "The puzzles didn't load." : "Nothing due now. Your reviews come back 3, 7 and 21 days after a solve.")
                    .font(.headline).multilineTextAlignment(.center)
            }
        }
        .onAppear { if current == nil { currentPlies = plies; current = store.nextBlind() } }
    }

    /// Auto may have changed the setting: it applies from the next puzzle, never the one on the board (as on the site).
    /// Next, from the puzzle `id`: only while it is still the one on the board. Auto next waits on a timer that nothing
    /// cancels, so a Next pressed before it fires left the old timer to swap out the puzzle you had moved on to
    /// (26 Nov 2026, roadmap #261); a stale call now does nothing.
    private func next(_ id: String) {
        guard current?.id == id else { return }
        currentPlies = plies
        current = store.nextBlind(not: id)
    }
}

struct BlindView: View {
    @EnvironmentObject var store: Store
    @Environment(\.textScale) private var textScale
    @AppStorage(WatchSettings.autoNextBlind) private var autoNext = false
    @AppStorage(WatchSettings.blindAuto) private var auto = false
    @AppStorage(WatchSettings.blindPlies) private var settingPlies = 4
    @AppStorage(WatchSettings.blindRun) private var autoRun = 0
    let z: Puzzle
    let plies: Int
    let onNext: () -> Void

    @State private var step = 0
    @State private var selected: Int?
    @State private var marks: [Int: Color] = [:]
    @State private var cross: Int? = nil
    @State private var failed = false
    @State private var assisted = false
    @State private var peeking = false
    @State private var finished = false
    @State private var gaveUp = false
    @State private var said: [String] = []
    @State private var status = "Picture the position after the hidden moves."
    @State private var brief: String? = nil          // the status in a few words, under the board (roadmap #278)
    @State private var ply = 0
    @State private var run = 0
    @State private var scored = false
    @State private var goOn = false          // Auto next: go to the next puzzle once the line has played out
    @State private var delta: Int? = nil

    private let shown: Board
    private let real: Board
    private let hiddenText: String
    private let line: Line
    private let sol: [String]
    private let solSan: [String]

    init(z: Puzzle, plies: Int, onNext: @escaping () -> Void) {
        self.z = z
        self.onNext = onNext
        let hu = z.hiddenUci, hs = z.hiddenSan
        let h = max(1, min(hu.count, plies))
        self.plies = h
        let shownFen = Board.fen(z.fen, after: Array(hu.prefix(hu.count - h)))
        shown = Board(fen: shownFen)
        real = Board(fen: Board.fen(z.fen, after: hu))
        sol = z.uci
        solSan = z.san
        hiddenText = Line(fen: shownFen, uci: Array(hu.suffix(h)), san: Array(hs.suffix(h))).labels.joined(separator: " ")
        line = Line(fen: shownFen, uci: Array(hu.suffix(h)) + z.uci, san: Array(hs.suffix(h)) + z.san)
    }

    private var me: Bool { real.whiteToMove }

    var body: some View {
        PuzzlePage(stripHeight: hiddenText.count > 46 ? 38 : 26, status: brief ?? "\(me ? "White" : "Black") to move",
                   tone: finished ? (failed || assisted || gaveUp ? Palette.warn : Palette.success) : (brief?.contains("try again") == true ? Palette.error : .primary),
                   next: finished ? onNext : nil) {
            if finished {
                BoardView(board: line.boards[ply], flipped: !me, last: line.lasts[ply])
                    .crownSteps($ply, count: line.count, active: true)
            } else {
                BoardView(board: peeking ? now : shown, flipped: !me, selected: selected, marks: marks, cross: cross) { tap($0) }
            }
        } strip: {
            strip
        } below: {
            VStack(spacing: 8) {
                Text(status).font(.headline)
                    .foregroundStyle(finished ? (failed || assisted || gaveUp ? Palette.warn : Palette.success) : Color.primary)
                Facts(rows: info)
                if finished {
                    LineBar(line: line, ply: $ply)
                    Button("Next puzzle") { onNext() }.tint(Palette.accent)
                    SharePuzzle(puzzle: z, type: .blind)
                } else {
                    ViewThatFits {                       // side by side where they fit, stacked on a small watch (roadmap #284)
                        HStack {
                            Button("Peek") { peek() }
                            Button("Give up") { giveUp() }
                        }
                        VStack {
                            Button("Peek") { peek() }
                            Button("Give up") { giveUp() }
                        }
                    }
                }
            }
            .multilineTextAlignment(.center)
        }
    }

    private var info: [(String, String)] {
        [("Puzzle", "\(z.r)"), ("Hidden", "\(plies) \(plies == 1 ? "ply" : "plies")"), ("You play", me ? "White" : "Black"),
         ("Blind rating", "\(store.shown.blind.r)" + (delta.flatMap { $0 == 0 ? nil : " (\($0 > 0 ? "+" : "−")\(abs($0)))" } ?? ""))]
    }

    /// The hidden moves, then your moves and the replies in the accent colour, small enough to fit under the board.
    private var strip: some View {
        (Text(hiddenText) + Text(said.isEmpty ? "" : "  " + said.joined(separator: " ")).foregroundColor(Palette.accent))
            .font(.system(size: 11 * textScale, weight: .medium))
            .lineLimit(hiddenText.count > 46 ? 3 : 2)
            .minimumScaleFactor(0.6)
            .multilineTextAlignment(.center)
            .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    /// The real position now: after the hidden moves and the moves played so far (the board keeps showing the start).
    private var now: Board {
        var b = real
        for u in sol.prefix(step) { b.apply(uci: u) }
        return b
    }

    private func tap(_ sq: Int) {
        guard !finished, !peeking else { return }
        guard let from = selected else { selected = sq; return }
        let pos = now
        if sq != from, let p = pos.squares[sq], Board.isWhite(p) == me { selected = sq; return }   // another of yours
        selected = nil
        if from == sq { return }
        guard step < sol.count else { return }
        let want = sol[step]
        // not a legal move in the real position: it doesn't count (Open's rule)
        guard pos.dests(from, want: want).contains(sq) else {
            Store.nudge()
            status = "\(Board.name(from))–\(Board.name(sq)) isn't a legal move there. It doesn't count."
            brief = "\(Board.name(from))–\(Board.name(sq)): not legal, doesn't count"
            return
        }
        var after = pos
        after.apply(uci: pos.uci(from: from, to: sq))
        let mate = after.isCheckmate
        if want.hasPrefix(Board.name(from) + Board.name(sq)) || mate {     // any mate counts, as on the site
            Store.right(mate || step + 2 >= sol.count)       // the last move, or only the reply left
            said.append((mate && !want.hasPrefix(Board.name(from) + Board.name(sq)) ? pos.label(from: from, to: sq, mate: true) : solSan[step]) + " ✓")
            step += 1
            if mate || step >= sol.count { finish(); return }
            said.append(solSan[step])              // the opponent's reply
            step += 1
            if step >= sol.count { finish(); return }
            status = "Your move. The board still shows the start."
            brief = "Right. Your move"
        } else {
            Store.buzz(false)
            marks = [from: Palette.wrongSquare, sq: Palette.wrongSquare]; cross = sq
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.6) { marks = [:]; cross = nil }
            if !failed { failed = true; score(false) }
            status = "\(Board.name(from))–\(Board.name(sq)) isn't it. Try again (only the first try counts)."
            brief = "\(Board.name(from))–\(Board.name(sq)) isn't it: try again"
        }
    }

    private func peek() {
        guard !peeking else { return }
        peeking = true
        if !assisted { assisted = true; if !failed { failed = true; score(false) } }
        DispatchQueue.main.asyncAfter(deadline: .now() + 2) { peeking = false }
    }

    private func giveUp() {
        gaveUp = true
        if !failed { failed = true; score(false) }
        said = solSan
        status = "The solution"
        brief = status
        end()
    }

    private func finish() {
        let clean = !failed && !assisted
        status = clean ? "Solved first try ✓" : "Solved, not first try"
        brief = status
        if !failed { score(true) }
        // Auto next: only after a puzzle solved first try, and only once the board has played the whole line out, so
        // you see it before the next puzzle comes
        goOn = clean && autoNext
        end()
    }

    /// The board plays it all out from the position shown: the hidden moves, then the solution.
    private func end() {
        ply = 0
        finished = true
        run += 1
        let r = run
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.8) { playThrough(r, 1) }
    }

    /// One move every 0.9 s; stepping with ‹ › or the Crown stops it (and Auto next with it). At the end, Auto next.
    private func playThrough(_ r: Int, _ next: Int) {
        guard r == run, ply == next - 1 else { return }
        guard next <= line.count else {
            if goOn { DispatchQueue.main.asyncAfter(deadline: .now() + 0.6) { if r == run, ply == line.count { onNext() } } }
            return
        }
        ply = next
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.9) { playThrough(r, next + 1) }
    }

    /// One result per puzzle, at the first try's outcome, as on the site; Auto moves the setting for the next puzzle.
    private func score(_ ok: Bool) {
        guard !scored else { return }
        scored = true
        delta = store.record(.blind(id: z.id, ok: ok && !assisted, plies: plies, peek: assisted, gaveUp: gaveUp,
                                    at: Store.now, sets: store.sets?.version ?? ""))
        if auto {
            let x = Rules.autoStep(plies: settingPlies, run: autoRun, clean: ok && !assisted)
            settingPlies = x.plies
            autoRun = x.run
        }
    }
}
