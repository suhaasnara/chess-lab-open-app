import SwiftUI
import ThinkAheadKit

/*
 Tactics (docs/02-screens.md W2), brought over from the private watch app's TacticView (import_private_swift.py) and
 scored by Chess Lab Open's rule (js/tactics.js), so the iPhone records the same result the site would:
 - tap a piece, then its square; a tap that isn't a legal move is ignored (a light tick, never a miss);
 - a right move: a tap on the wrist, and the opponent answers; a wrong one: a buzz, an orange flash with a ✗,
   "Try again" (3 tries a move; after the third miss the rest of the solution plays out);
 - the puzzle counts as solved when your FIRST move was right first time and the solution wasn't shown; a slip later
   in the line just means "try again", as on the site;
 - any checkmate counts, as on Lichess and the site; the line then ends with your mate.
 Once it's over, ‹ › or the Digital Crown (while the board is outlined) step through the line.
*/
struct TacticSession: View {
    @EnvironmentObject var store: Store
    @AppStorage(WatchSettings.tacticsRange) private var range = "near"
    @State private var current: Puzzle?

    var body: some View {
        Group {
            if let t = current {
                TacticView(t: t) { current = store.nextTactic(range, not: t.id) }
                    .id(t.id)
            } else {
                VStack(spacing: 8) {
                    Image(systemName: "checkmark.circle").font(.largeTitle).foregroundStyle(Palette.success)
                    Text("You've tried every puzzle.").font(.headline).multilineTextAlignment(.center)
                }
            }
        }
        .onAppear { if current == nil { current = store.nextTactic(range) } }
    }
}

struct TacticView: View {
    @EnvironmentObject var store: Store
    let t: Puzzle
    let onNext: () -> Void

    @State private var board: Board
    @State private var step = 0
    @State private var selected: Int?
    @State private var last: (Int, Int)?
    @State private var marks: [Int: Color] = [:]
    @State private var cross: Int? = nil
    @State private var tries = 0
    @State private var failedFirst = false      // your first move was wrong: the puzzle counts as missed (Open's rule)
    @State private var slipped = false          // a wrong move later in the line: no penalty, but not "clean" either
    @State private var revealed = false
    @State private var busy = false
    @State private var finished = false
    @State private var status = ""
    @State private var delta: Int? = nil        // the rating change this result made on the watch
    @State private var ply = 0                  // once it's over: the position shown while stepping through the line
    @AppStorage(WatchSettings.autoNextTactics) private var autoNext = false
    private let me: Bool                        // true = you play White
    private let moves: [String]
    @State private var otherMate = false
    @State private var line: Line               // the puzzle's line; ends with your own mate if you found another one

    init(t: Puzzle, onNext: @escaping () -> Void) {
        self.t = t
        self.onNext = onNext
        moves = t.uci
        var b = Board(fen: t.fen)
        let l = moves.first.flatMap { b.apply(uci: $0) }          // the opponent's setup move
        _board = State(initialValue: b)
        _last = State(initialValue: l)
        _step = State(initialValue: 1)
        me = b.whiteToMove
        _line = State(initialValue: Line(fen: t.fen, uci: t.uci, san: t.san))
        _status = State(initialValue: (b.whiteToMove ? "White" : "Black") + " to move")
    }

    var body: some View {
        PuzzlePage(next: finished ? onNext : nil) {
            BoardView(board: finished ? line.boards[ply] : board, flipped: !me, selected: selected,
                      last: finished ? line.lasts[ply] : last, marks: marks, dots: finished ? [] : dots, cross: cross) { tap($0) }
                .crownSteps($ply, count: line.count, active: finished)
        } below: {
            VStack(spacing: 8) {
                Text(headline).font(.headline).foregroundStyle(tone)
                if finished {
                    LineBar(line: line, ply: $ply)
                    Button("Next puzzle") { onNext() }.tint(Palette.accent)
                }
                Text(info).font(.footnote).foregroundStyle(.secondary)
            }
            .multilineTextAlignment(.center)
        }
    }

    private var clean: Bool { !failedFirst && !revealed }
    private var headline: String {
        guard finished else { return status }
        if revealed { return "The solution" }
        let base = otherMate ? "Solved with another mate" : "Solved"
        return failedFirst ? base + ", not on the first try" : base + " ✓"
    }
    private var tone: Color { finished ? (clean ? Palette.success : Palette.warn) : (status.hasPrefix("Try") ? Palette.error : .primary) }
    private var info: String {
        var lines = ["Puzzle \(t.r) · you \(store.shown.tac.r)"]
        if let d = delta { lines.append("\(d >= 0 ? "+" : "")\(d) (on this watch)") }
        if finished, !t.m.isEmpty { lines.append(theme(t.m)) }
        lines.append("Lichess puzzle · you play \(me ? "White" : "Black")")
        return lines.joined(separator: "\n")
    }

    private var expected: String? { step < moves.count ? moves[step] : nil }
    /// The picked piece's legal moves, shown as dots (as on the site with "Show legal moves" on).
    private var dots: Set<Int> { selected.map { board.dests($0, want: expected) } ?? [] }

    private func tap(_ sq: Int) {
        guard !busy, !finished else { return }
        guard let from = selected else {
            if let p = board.squares[sq], Board.isWhite(p) == me { selected = sq }
            return
        }
        if let p = board.squares[sq], Board.isWhite(p) == me, sq != from { selected = sq; return }
        if sq == from { selected = nil; return }
        guard let want = expected else { selected = nil; return }
        // a slip of the finger (not a legal move) doesn't count: a light tick, and the piece stays picked
        guard board.dests(from, want: want).contains(sq) else { Store.nudge(); return }
        selected = nil
        let uci = board.uci(from: from, to: sq)
        if want.hasPrefix(Board.name(from) + Board.name(sq)) {
            Store.buzz(true)
            play(want)
            if board.isCheckmate || step >= moves.count { finish(); return }
            status = "Right. Keep going."
            reply()
            return
        }
        // any mate counts, as on Lichess and the site
        var after = board
        after.apply(uci: uci)
        if after.isCheckmate { mateInstead(from, sq, uci); return }
        Store.buzz(false)
        if step == 1 { failedFirst = true } else { slipped = true }
        tries += 1
        marks = [from: Palette.wrongSquare, sq: Palette.wrongSquare]; cross = sq
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.6) { marks = [:]; cross = nil }
        if tries >= 3 { status = "Three misses: the solution"; playOut() }
        else { status = "Try again: \(3 - tries) left" }
    }

    /// A different move that mates: that solves it too. The line to step through ends with your move.
    private func mateInstead(_ from: Int, _ to: Int, _ uci: String) {
        var sans = Array(t.san.prefix(step))
        sans.append(board.label(from: from, to: to, mate: true))
        line = Line(fen: t.fen, uci: Array(moves.prefix(step)) + [uci], san: sans)
        otherMate = true
        Store.buzz(true)
        last = board.apply(uci: uci)
        step = moves.count
        finish()
    }

    private func play(_ uci: String) {
        last = board.apply(uci: uci)
        step += 1
    }

    /// The opponent's answer, then your turn again (or the end).
    private func reply() {
        busy = true
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.45) {
            if let r = expected { play(r) }
            busy = false
            tries = 0
            if step >= moves.count { finish() }
        }
    }

    /// After three misses: the rest of the solution, both sides, one move at a time. Counts as a miss (as Hint does).
    private func playOut() {
        revealed = true
        selected = nil
        busy = true
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.8) { playOutStep() }
    }

    private func playOutStep() {
        guard let m = expected else { busy = false; finish(); return }
        play(m)
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.9) { playOutStep() }
    }

    private func finish() {
        guard !finished else { return }
        ply = line.count                       // the stepper starts at the end, where the board already is
        finished = true
        busy = false
        delta = store.record(.tactic(id: t.id, ok: clean, revealed: revealed, at: Date().timeIntervalSince1970 * 1000,
                                     sets: store.sets?.version ?? ""))
        // Auto next (W5), as the site's: only after a clean solve, and not once you've started stepping the line
        if clean, !slipped, autoNext {
            DispatchQueue.main.asyncAfter(deadline: .now() + 1.2) { if ply == line.count { onNext() } }
        }
    }
}

/// A Lichess theme id in words ("attackingF2F7" → "Attacking f2/f7", "mateIn2" → "Mate in 2"), as the site writes them.
func theme(_ m: String) -> String {
    if m == "attackingF2F7" { return "Attacking f2/f7" }
    var out = ""
    for (i, c) in m.enumerated() {
        if i > 0, c.isUppercase || (c.isNumber && !(out.last?.isNumber ?? false)) { out.append(" ") }
        out.append(i == 0 ? Character(c.uppercased()) : Character(c.lowercased()))
    }
    return out
}
