import SwiftUI
import ThinkAheadKit

/*
 Calculation (docs/02-screens.md W3a, W3b): Lichess's long puzzles from Open's Calculation, 4 to 13 of your
 moves. Written here, not imported (the private watch's Calculation is built around other material).
 - "Play it" (the default): play your moves; the opponent answers. A wrong move ends the try, the rest of the line plays
   out, and the score is Open's: the share of the line you followed (Rules.calcScore). Only the solution's moves count
   (the site also accepts a first move Stockfish rates as good; the watch has no engine). Illegal taps are ignored.
 - Auto next (Settings, Play it only): after the whole line solved, the next puzzle comes up by itself, as in Tactics.
 - "Think, then reveal": work the line out, Reveal plays it through, and you grade yourself (Solved 1, Partly 0.5,
   Missed 0).
*/
struct CalcSession: View {
    @EnvironmentObject var store: Store
    @AppStorage(WatchSettings.calcMode) private var mode = "play"
    @State private var current: Puzzle?

    var body: some View {
        Group {
            if let c = current {
                Group {
                    if mode == "reveal" { CalcRevealView(c: c) { next(from: c.id) } } else { CalcPlayView(c: c) { next(from: c.id) } }
                }
                .id(c.id + mode)
            } else {
                Text("You've solved every calculation puzzle.").font(.headline).multilineTextAlignment(.center)
            }
        }
        .onAppear { if current == nil { current = store.nextCalc() } }
    }

    /// Next, from the puzzle `id`: only while it is still the one on the board. Auto next waits on a timer that nothing
    /// cancels, so a Next pressed before it fires left the old timer to swap out the puzzle you had moved on to
    /// (26 Nov 2026, roadmap #261); a stale call now does nothing.
    private func next(from id: String) {
        guard current?.id == id else { return }
        current = store.nextCalc(not: id)
    }
}

/// The start: Lichess's position after the opponent's setup move (the first move of the line).
private func startOf(_ c: Puzzle) -> (Board, (Int, Int)?) {
    var b = Board(fen: c.fen)
    let l = c.uci.first.flatMap { b.apply(uci: $0) }
    return (b, l)
}

struct CalcPlayView: View {
    @EnvironmentObject var store: Store
    let c: Puzzle
    let onNext: () -> Void

    @State private var board: Board
    @State private var last: (Int, Int)?
    @State private var step = 1                 // index into c.uci of the next move (0 is the setup move)
    @State private var selected: Int?
    @State private var marks: [Int: Color] = [:]
    @State private var cross: Int? = nil
    @State private var busy = false
    @State private var finished = false
    @State private var matched = 0              // plies of the solution followed
    @State private var score = 0.0
    @State private var ply = 0
    @State private var status: String
    private let me: Bool
    private let line: Line
    @State private var started = Date()    // @State: a rebuilt view (the watch redraws it) keeps its clock (roadmap #282)
    @AppStorage(WatchSettings.autoNextCalc) private var autoNext = false

    init(c: Puzzle, onNext: @escaping () -> Void) {
        self.c = c
        self.onNext = onNext
        let (b, l) = startOf(c)
        _board = State(initialValue: b)
        _last = State(initialValue: l)
        me = b.whiteToMove
        line = Line(fen: c.fen, uci: c.uci, san: c.san)
        _status = State(initialValue: "\(b.whiteToMove ? "White" : "Black") to move")
    }

    private var total: Int { c.uci.count - 1 }
    private var yourMove: Int { step / 2 + 1 }

    var body: some View {
        PuzzlePage(status: headline, tone: tone, next: finished ? onNext : nil) {
            BoardView(board: finished ? line.boards[ply] : board, flipped: !me, selected: selected,
                      last: finished ? line.lasts[ply] : last, marks: marks,
                      dots: finished ? [] : selected.map { board.dests($0, want: expected) } ?? [], cross: cross) { tap($0) }
                .crownSteps($ply, count: line.count, active: finished)
        } below: {
            VStack(spacing: 8) {
                if !finished { Text("Move \(yourMove) of \(c.uci.count / 2)").font(.footnote).foregroundStyle(.secondary) }
                if finished {
                    LineBar(line: line, ply: $ply)
                    Button("Next") { onNext() }.tint(Palette.accent)
                    SharePuzzle(puzzle: c, type: .calc)
                }
                Facts(rows: [("Puzzle", "\(c.r)"), ("From", "Lichess")])
            }
            .multilineTextAlignment(.center)
        }
    }

    private var headline: String {
        guard finished else { return status }
        let yours = (matched + 1) / 2, of = c.uci.count / 2
        return score >= 1 ? "Solved the whole line ✓" : "\(yours) of \(of) moves · \(Int((score * 100).rounded()))%"
    }
    private var tone: Color { finished ? (score >= 1 ? Palette.success : score > 0 ? Palette.warn : Palette.error) : .primary }
    private var expected: String? { step < c.uci.count ? c.uci[step] : nil }

    private func tap(_ sq: Int) {
        guard !busy, !finished else { return }
        guard let from = selected else {
            if let p = board.squares[sq], Board.isWhite(p) == me { selected = sq }
            return
        }
        if let p = board.squares[sq], Board.isWhite(p) == me, sq != from { selected = sq; return }
        if sq == from { selected = nil; return }
        guard let want = expected else { selected = nil; return }
        guard board.dests(from, want: want).contains(sq) else { Store.nudge(); return }
        selected = nil
        if want.hasPrefix(Board.name(from) + Board.name(sq)) {
            play(want); matched += 1
            Store.right(step + 1 >= c.uci.count)     // the last move of the line, or only the reply left
            if step >= c.uci.count { finish(); return }
            busy = true
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.45) {
                if let r = expected { play(r); matched += 1 }
                busy = false
                if step >= c.uci.count { finish() } else { status = "Right. Keep going." }
            }
        } else {
            // a wrong move ends the try: Open scores how far you got
            Store.buzz(false)
            marks = [from: Palette.wrongSquare, sq: Palette.wrongSquare]; cross = sq
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.6) { marks = [:]; cross = nil }
            finish()
        }
    }

    private func play(_ uci: String) {
        last = board.apply(uci: uci)
        step += 1
    }

    private func finish() {
        guard !finished else { return }
        score = Rules.calcScore(matched: matched, total: total)
        finished = true
        ply = min(line.count, matched + 1)        // the board where you stopped; step on from there
        store.record(.calc(id: c.id, score: score, secs: Int(Date().timeIntervalSince(started).rounded()), mode: "play",
                           at: Store.now, sets: store.sets?.version ?? ""))
        // Auto next (Settings), as in Tactics: only after the whole line solved, and not once you've started stepping it
        if score >= 1, autoNext {
            DispatchQueue.main.asyncAfter(deadline: .now() + 1.2) { if ply == line.count { onNext() } }
        }
    }
}

struct CalcRevealView: View {
    @EnvironmentObject var store: Store
    let c: Puzzle
    let onNext: () -> Void

    @State private var revealed = false
    @State private var graded: Double? = nil
    @State private var ply = 1
    private let me: Bool
    private let line: Line
    @State private var started = Date()    // @State: a rebuilt view (the watch redraws it) keeps its clock (roadmap #282)

    init(c: Puzzle, onNext: @escaping () -> Void) {
        self.c = c
        self.onNext = onNext
        me = startOf(c).0.whiteToMove
        line = Line(fen: c.fen, uci: c.uci, san: c.san)
    }

    var body: some View {
        PuzzlePage(status: revealStatus.0, tone: revealStatus.1, next: graded != nil ? onNext : nil) {
            BoardView(board: line.boards[ply], flipped: !me, last: line.lasts[ply])
                .crownSteps($ply, count: line.count, active: revealed)
        } below: {
            VStack(spacing: 8) {
                if !revealed {
                    Text("\(me ? "White" : "Black") to move").font(.headline)
                    Text("Work out the whole line in your head, then reveal it.").font(.footnote).foregroundStyle(.secondary)
                    Button("Reveal") { reveal() }.tint(Palette.accent)
                } else {
                    LineBar(line: line, ply: $ply)
                    if let g = graded {
                        Text(g >= 1 ? "Solved ✓" : g > 0 ? "Partly" : "Missed").font(.headline)
                            .foregroundStyle(g >= 1 ? Palette.success : g > 0 ? Palette.warn : Palette.error)
                        Button("Next") { onNext() }.tint(Palette.accent)
                        SharePuzzle(puzzle: c, type: .calc)
                    } else {
                        Text("How did you do?").font(.headline)
                        // One full-width button per row (23 Nov 2026, his device test: three side by side were cut off).
                        VStack(spacing: 6) {
                            Button("Solved") { grade(1) }.tint(Palette.success)
                            Button("Partly") { grade(0.5) }.tint(Palette.warn)
                            Button("Missed") { grade(0) }.tint(Palette.error)
                        }
                    }
                }
                Facts(rows: [("Puzzle", "\(c.r)"), ("Line", "\(c.uci.count / 2) of your moves"), ("From", "Lichess")])
            }
            .multilineTextAlignment(.center)
        }
    }

    /// The line under the board: whose move until it is revealed, then the grade asked for or given.
    private var revealStatus: (String, Color) {
        guard revealed else { return ("\(me ? "White" : "Black") to move", .primary) }
        guard let g = graded else { return ("How did you do?", .primary) }
        return g >= 1 ? ("Solved ✓", Palette.success) : g > 0 ? ("Partly", Palette.warn) : ("Missed", Palette.error)
    }

    /// Reveal plays the line through, one move a second, from the start; stepping yourself stops it.
    private func reveal() {
        revealed = true
        ply = 1
        playOn(2)
    }
    private func playOn(_ next: Int) {
        guard next <= line.count else { return }
        DispatchQueue.main.asyncAfter(deadline: .now() + 1.0) {
            guard ply == next - 1, graded == nil else { return }
            ply = next
            playOn(next + 1)
        }
    }

    private func grade(_ s: Double) {
        guard graded == nil else { return }    // a second tap on a grade button recorded the puzzle twice (roadmap #282)
        graded = s
        store.record(.calc(id: c.id, score: s, secs: Int(Date().timeIntervalSince(started).rounded()), mode: "reveal",
                           at: Store.now, sets: store.sets?.version ?? ""))
    }
}
