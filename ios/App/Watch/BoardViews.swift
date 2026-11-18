import SwiftUI
import WatchKit
import ThinkAheadKit

/*
 The board and the parts every puzzle screen shares, brought over from the private watch app's Board.swift
 (import_private_swift.py); the chess itself is in ThinkAheadKit's Board.
 Pieces: Lichess's cburnett set (GPLv2+), the board: Lichess's maple wood (AGPLv3+), both copied from Chess Lab Open by
 tools/make_watch_assets.py into the asset catalog ("maple", "piece-wK" ... "piece-bP").
*/
struct BoardView: View {
    let board: Board
    var flipped = false
    var selected: Int? = nil
    var last: (Int, Int)? = nil
    var marks: [Int: Color] = [:]
    var dots: Set<Int> = []                  // the picked piece's legal moves: a dot, or a ring on a piece it can take
    var cross: Int? = nil                    // a wrong move's square: a ✗ badge over the orange wash (the site's flash)
    var onTap: ((Int) -> Void)? = nil

    var body: some View {
        GeometryReader { geo in
            let side = min(geo.size.width, geo.size.height)
            let s = side / 8
            ZStack(alignment: .topLeading) {
                // the wood has a light square top left from either side (a8 for White, h1 for Black), so it never turns
                Image("maple").resizable().interpolation(.high)
                VStack(spacing: 0) {
                    ForEach(0..<8, id: \.self) { row in
                        HStack(spacing: 0) {
                            ForEach(0..<8, id: \.self) { col in
                                square(flipped ? row * 8 + (7 - col) : (7 - row) * 8 + col, size: s)
                            }
                        }
                    }
                }
            }
            .frame(width: side, height: side)
            .position(x: geo.size.width / 2, y: geo.size.height / 2)
        }
        .aspectRatio(1, contentMode: .fit)
    }

    static func asset(_ p: Character) -> String {
        "piece-" + (Board.isWhite(p) ? "w" : "b") + String(p).uppercased()
    }

    @ViewBuilder
    private func square(_ sq: Int, size s: CGFloat) -> some View {
        ZStack {
            Color.clear
            if let l = last, l.0 == sq || l.1 == sq { Palette.lastMove }
            if selected == sq { Palette.picked }
            if let c = marks[sq] { c }
            if let p = board.squares[sq] {
                Image(BoardView.asset(p)).resizable().interpolation(.high).aspectRatio(contentMode: .fit)
            }
            if dots.contains(sq) {
                if board.squares[sq] == nil {
                    Circle().fill(Palette.dot).frame(width: s * 0.32, height: s * 0.32)
                } else {
                    Circle().strokeBorder(Palette.dot, lineWidth: max(2, s * 0.1))
                }
            }
            if cross == sq {
                Image(systemName: "xmark")
                    .font(.system(size: max(5, s * 0.22), weight: .heavy))
                    .foregroundStyle(.white)
                    .frame(width: s * 0.44, height: s * 0.44)
                    .background(Circle().fill(Palette.wrongMark))
                    .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topTrailing)
            }
        }
        .frame(width: s, height: s)
        .contentShape(Rectangle())
        .onTapGesture { onTap?(sq) }
    }
}

/// Under the board after a puzzle: the move shown, ‹ › to step, and the whole line with that move picked out.
struct LineBar: View {
    let line: Line
    @Binding var ply: Int

    var body: some View {
        VStack(spacing: 6) {
            HStack(spacing: 6) {
                Button { ply = max(0, ply - 1) } label: { Image(systemName: "chevron.left") }
                    .frame(width: 44)
                    .disabled(ply == 0)
                Text(ply == 0 ? "Start" : line.labels[ply - 1])
                    .font(.headline)
                    .lineLimit(1)
                    .minimumScaleFactor(0.6)
                    .frame(maxWidth: .infinity)
                Button { ply = min(line.count, ply + 1) } label: { Image(systemName: "chevron.right") }
                    .frame(width: 44)
                    .disabled(ply >= line.count)
            }
            moves.font(.footnote).multilineTextAlignment(.center)
            Text("While the board is outlined, the Crown steps the moves. Tap the board to make the Crown scroll again.")
                .font(.caption2).foregroundStyle(.secondary).multilineTextAlignment(.center)
        }
    }

    private var moves: Text {
        line.labels.enumerated().reduce(Text("")) { acc, x in
            let t = Text(x.element + " ")
            return acc + (x.offset == ply - 1 ? t.bold().foregroundColor(Palette.accent) : t.foregroundColor(.secondary))
        }
    }
}

/// The watch's screen in points (49 mm Ultra: 205 × 251; 41 mm: 176 × 215).
let watchScreen = WKInterfaceDevice.current().screenBounds.size

/// Every puzzle screen: the board on its own just under the clock, and the rest below it on scroll, as wide as the
/// board. The bar with the back button is hidden (the clock stays); Back is at the bottom of the page, or swipe in from
/// the left edge. The board starts 18.5% of the height down (clear of the clock) and is 86% of the width, less if
/// needed so its bottom corners clear the rounded screen. A strip (stripHeight > 0) can sit right under the board on
/// the first screenful. Once a puzzle is over (next != nil), a small Next button sits above the board's top-left
/// corner, beside the clock; Double Tap (pinch twice, watchOS 11+) presses it.
struct PuzzlePage<Top: View, Strip: View, Below: View>: View {
    var stripHeight: CGFloat = 0
    var next: (() -> Void)? = nil
    @ViewBuilder var top: () -> Top
    @ViewBuilder var strip: () -> Strip
    @ViewBuilder var below: () -> Below
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        let w = watchScreen.width, h = watchScreen.height
        let gap = (h * 0.185).rounded()
        let room: CGFloat = stripHeight > 0 ? stripHeight + 4 : 0
        let bottom: CGFloat = stripHeight > 0 ? 12 : 28
        let side = max(100, min(w * 0.86, h - gap - bottom - room)).rounded()
        ScrollView {
            VStack(spacing: 10) {
                VStack(spacing: 4) {
                    top()
                        .frame(width: side, height: side)
                        .overlay(alignment: .topLeading) {
                            if let next {
                                NextChip(action: next)
                                    .padding(.leading, 12)              // clear of the screen's rounded corner
                                    .offset(y: -(NextChip.height + 6))  // in the gap above the board, level with the clock
                            }
                        }
                    if stripHeight > 0 {
                        strip()
                            .frame(width: side, height: stripHeight)
                    }
                }
                .padding(.top, gap)
                .padding(.bottom, max(0, h - gap - side - room - 10))   // the board (and strip) alone on the first screenful
                below()
                    .frame(width: side)
                Button("Back") { dismiss() }
                    .tint(.gray)
                    .frame(width: side)
                    .padding(.bottom, 30)
            }
            .frame(width: w)
        }
        .ignoresSafeArea()
        .toolbar(.hidden, for: .navigationBar)
    }
}

extension PuzzlePage where Strip == EmptyView {
    init(next: (() -> Void)? = nil, @ViewBuilder top: @escaping () -> Top, @ViewBuilder below: @escaping () -> Below) {
        self.init(stripHeight: 0, next: next, top: top, strip: { EmptyView() }, below: below)
    }
}

/// The small Next button above a finished puzzle. Double Tap is the screen's "primary action", and this is the only
/// control that claims it, so a pinch always means Next.
struct NextChip: View {
    static let height: CGFloat = 28
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            HStack(spacing: 2) {
                Text("Next")
                Image(systemName: "chevron.forward")
            }
            .font(.system(size: 13, weight: .semibold))
            .padding(.horizontal, 10)
            .frame(height: Self.height)
        }
        .buttonStyle(.plain)
        .foregroundStyle(Palette.onAccent)
        .background(Capsule().fill(Palette.accentSolid))
        .fixedSize()
        .doubleTap()
    }
}

extension View {
    /// Double Tap (watchOS 11+) presses this control; older watchOS: nothing.
    @ViewBuilder func doubleTap() -> some View {
        if #available(watchOS 11.0, *) { handGestureShortcut(.primaryAction) } else { self }
    }
}

/*
 The Digital Crown on a finished puzzle. While the board has focus (an outline in the accent colour), turning the
 crown steps through the line, one move per click; tap the board to give the crown back to the page, where it scrolls
 (tap again to step). The board takes focus when the puzzle ends. ‹ › under the board step too, in step with the crown.
*/
struct CrownSteps: ViewModifier {
    @Binding var ply: Int
    let count: Int
    let active: Bool
    @FocusState private var focused: Bool
    @State private var crown = 0.0

    func body(content: Content) -> some View {
        if active, count > 0 {
            content
                .overlay(RoundedRectangle(cornerRadius: 4).stroke(focused ? Palette.accent : Color.clear, lineWidth: 2))
                .focusable(true)
                .focusEffectDisabled()
                .focused($focused)
                .digitalCrownRotation($crown, from: 0, through: Double(count), by: 1, sensitivity: .low,
                                      isContinuous: false, isHapticFeedbackEnabled: true)
                .onChange(of: crown) { _, v in
                    let p = min(count, max(0, Int(v.rounded())))
                    if p != ply { ply = p }
                }
                .onChange(of: ply) { _, p in
                    if Int(crown.rounded()) != p { crown = Double(p) }
                }
                .simultaneousGesture(TapGesture().onEnded { focused.toggle() })
                .onAppear {
                    crown = Double(ply)
                    focused = true
                }
        } else {
            content
        }
    }
}

extension View {
    /// Once a puzzle is over (active), the Digital Crown steps through its line (see CrownSteps).
    func crownSteps(_ ply: Binding<Int>, count: Int, active: Bool) -> some View {
        modifier(CrownSteps(ply: ply, count: count, active: active))
    }
}
