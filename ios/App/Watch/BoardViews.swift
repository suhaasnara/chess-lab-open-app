import SwiftUI
import WatchKit
import ThinkAheadKit

/*
 The board and the parts every puzzle screen shares, brought over from the private watch app's Board.swift
 (import_private_swift.py); the chess itself is in ThinkAheadKit's Board.
 Pieces: Lichess's cburnett set (GPLv2+), the board: Lichess's maple wood (AGPLv3+), both copied from Open by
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
    @AppStorage(WatchSettings.coords) private var coords = true

    var body: some View {
        GeometryReader { geo in
            let side = min(geo.size.width, geo.size.height)
            let s = side / 8
            ZStack(alignment: .topLeading) {
                // the wood has a light square top left from either side (a8 for White, h1 for Black), so it never turns
                Image("maple").resizable().interpolation(.high).accessibilityHidden(true)
                VStack(spacing: 0) {
                    ForEach(0..<8, id: \.self) { row in
                        HStack(spacing: 0) {
                            ForEach(0..<8, id: \.self) { col in
                                square(flipped ? row * 8 + (7 - col) : (7 - row) * 8 + col, size: s,
                                       file: coords && row == 7, rank: coords && col == 7)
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

    /*
     Coordinates inside the edge squares, as on Lichess and Open (style.css .coord, 19 Nov 2026): the file
     letter at the bottom right of each square on the bottom row, the rank number at the top right of each square in the
     right-hand column, from whichever side you play. Each takes the other square colour (Open's #a66f3c on a light
     square, #f3e2c4 on a dark one), so it reads on the wood without covering the piece. Settings → Board coordinates.
    */
    private static let coordOnLight = Color(hex: 0xa66f3c)
    private static let coordOnDark = Color(hex: 0xf3e2c4)

    @ViewBuilder
    private func coord(_ text: String, light: Bool, size s: CGFloat, at a: Alignment) -> some View {
        Text(text)
            .font(.system(size: max(6, s * 0.27), weight: .semibold, design: .rounded))
            .foregroundStyle(light ? Self.coordOnLight : Self.coordOnDark)
            .padding(.horizontal, s * 0.05)
            .padding(.vertical, s * 0.02)
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: a)
            .allowsHitTesting(false)
            .accessibilityHidden(true)
    }

    @ViewBuilder
    private func square(_ sq: Int, size s: CGFloat, file: Bool = false, rank: Bool = false) -> some View {
        let light = (sq / 8 + sq % 8) % 2 == 1        // a1 (0) is dark
        ZStack {
            Color.clear
            if file { coord(String(Board.name(sq).prefix(1)), light: light, size: s, at: .bottomTrailing) }
            if rank { coord(String(sq / 8 + 1), light: light, size: s, at: .topTrailing) }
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
        // VoiceOver (3 Dec 2026 review): each square reads as one button, "e4, white knight", and says when it is the
        // picked piece or a legal move, so a puzzle can be played without seeing the board. A double tap is the same tap.
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(BoardView.spoken(sq, board.squares[sq]))
        .accessibilityValue(selected == sq ? "picked" : dots.contains(sq) ? "can move here" : cross == sq ? "wrong move" : "")
        .accessibilityAddTraits(onTap == nil ? [] : selected == sq ? [.isButton, .isSelected] : .isButton)
        .accessibilityAction { onTap?(sq) }
    }

    /// What VoiceOver says for a square: its name, then the piece on it ("e4, white knight"), or "empty".
    static func spoken(_ sq: Int, _ piece: Character?) -> String {
        guard let p = piece else { return "\(Board.name(sq)), empty" }
        let names: [Character: String] = ["k": "king", "q": "queen", "r": "rook", "b": "bishop", "n": "knight", "p": "pawn"]
        let kind = names[Character(String(p).lowercased())] ?? "piece"
        return "\(Board.name(sq)), \(Board.isWhite(p) ? "white" : "black") \(kind)"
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
            Text("Turn the Crown to step through the moves. Tap the board to scroll instead.")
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
/// board. The bar with the back button is hidden (the clock stays); a ‹ chip at the top left goes back (27 Nov 2026,
/// roadmap #278), as do Back at the bottom of the page and a swipe in from the left edge. The board starts 18.5% of the
/// height down (clear of the clock) and is 86% of the width, less if needed so its bottom corners clear the rounded
/// screen. A strip (stripHeight > 0) can sit right under the board, then the status line (what just happened: "Try
/// again: 2 left", "Solved ✓"; it used to start one screen down), both on the first screenful. Once a puzzle is over
/// (next != nil), a small Next button sits beside the ‹ chip, left of the clock; Double Tap (pinch twice, watchOS 11+)
/// presses it.
struct PuzzlePage<Top: View, Strip: View, Below: View>: View {
    var stripHeight: CGFloat = 0
    var status: String? = nil
    var tone: Color = .primary
    var next: (() -> Void)? = nil
    @ViewBuilder var top: () -> Top
    @ViewBuilder var strip: () -> Strip
    @ViewBuilder var below: () -> Below
    @Environment(\.dismiss) private var dismiss
    @Environment(\.textScale) private var textScale

    /* Larger Text (3 Dec 2026 review): the status line and the strip grow with the watch's text size, up to a third
       larger, and the board gives up that much room; past that the text shrinks to fit, so the board stays playable. */
    private var statusHeight: CGFloat { (StatusLine.height * textScale).rounded() }
    private var stripRoom: CGFloat { (stripHeight * textScale).rounded() }

    var body: some View {
        let w = watchScreen.width, h = watchScreen.height
        let gap = (h * 0.185).rounded()
        let room: CGFloat = (stripHeight > 0 ? stripRoom + 4 : 0) + (status != nil ? statusHeight + 4 : 0)
        let bottom: CGFloat = room > 0 ? 12 : 28     // a line under the board keeps its corners clear of the rounded screen
        let side = max(100, min(w * 0.86, h - gap - bottom - room)).rounded()
        ScrollViewReader { proxy in
        ScrollView {
            VStack(spacing: 10) {
                VStack(spacing: 4) {
                    top()
                        .frame(width: side, height: side)
                    if stripHeight > 0 {
                        strip()
                            .frame(width: side, height: stripRoom)
                    }
                    if let status {
                        StatusLine(text: status, tone: tone)
                            .frame(width: side, height: statusHeight)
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
                    .id("end")
            }
            .frame(width: w)
        }
        #if DEBUG
        // simulator checks only: `-scroll` opens the page at its bottom (the watch simulator can't be scrolled by hand)
        .onAppear { if ProcessInfo.processInfo.arguments.contains("-scroll") { DispatchQueue.main.asyncAfter(deadline: .now() + 0.5) { proxy.scrollTo("end", anchor: .bottom) } } }
        #endif
        }
        .ignoresSafeArea()
        /* 19 Nov 2026: the band behind the clock stays put. The page scrolls under a fade to black, so the board never
           runs into the time, and Next (once the puzzle is over) stays in reach however far you scroll. */
        .overlay(alignment: .topLeading) {
            ZStack(alignment: .bottomLeading) {
                LinearGradient(stops: [.init(color: .black, location: 0), .init(color: .black, location: 0.7),
                                       .init(color: .black.opacity(0), location: 1)], startPoint: .top, endPoint: .bottom)
                    .allowsHitTesting(false)
                HStack(spacing: 6) {
                    BackChip { dismiss() }
                    if let next { NextChip(action: next) }
                }
                .padding(.leading, max(8, (w - side) / 2 - 4))       // at the board's left edge, clear of the rounded corner
                .padding(.bottom, 4)
            }
            .frame(width: w, height: gap - 2)
            .ignoresSafeArea()
        }
        .toolbar(.hidden, for: .navigationBar)
    }
}

/// Share a finished puzzle (roadmap #34): its PGN (the start position and every move, Blind tactics' hidden moves
/// too) and the Lichess link, by Messages or Mail, to open in any chess program. Shown only once the puzzle is over,
/// so it never gives the solution away.
struct SharePuzzle: View {
    let puzzle: Puzzle
    let type: SetType
    var body: some View {
        ShareLink(item: PGN.puzzle(puzzle, type: type), subject: Text("A puzzle from Think Ahead"),
                  preview: SharePreview("Puzzle \(puzzle.r) (PGN)")) {
            Label("Share PGN", systemImage: "square.and.arrow.up")
        }
    }
}

/// The facts under a puzzle, as label and value rows (Puzzle 1678, You 1500, Theme Fork …), instead of a run-on line.
struct Facts: View {
    let rows: [(String, String)]
    var body: some View {
        VStack(spacing: 3) {
            ForEach(rows.indices, id: \.self) { i in
                HStack(alignment: .firstTextBaseline) {
                    Text(rows[i].0).foregroundStyle(.secondary)
                    Spacer(minLength: 8)
                    Text(rows[i].1).multilineTextAlignment(.trailing)
                }
            }
        }
        .font(.footnote)
        .padding(.horizontal, 4)
    }
}

extension PuzzlePage where Strip == EmptyView {
    init(status: String? = nil, tone: Color = .primary, next: (() -> Void)? = nil,
         @ViewBuilder top: @escaping () -> Top, @ViewBuilder below: @escaping () -> Below) {
        self.init(stripHeight: 0, status: status, tone: tone, next: next, top: top, strip: { EmptyView() }, below: below)
    }
}

/// The one line under the board on the first screenful: what just happened, in the verdict's colour.
struct StatusLine: View {
    static let height: CGFloat = 16
    let text: String
    let tone: Color
    @Environment(\.textScale) private var textScale
    var body: some View {
        Text(text)
            .font(.system(size: 13 * textScale, weight: .semibold))
            .foregroundStyle(tone)
            .lineLimit(1)
            .minimumScaleFactor(0.6)
            .frame(maxWidth: .infinity)
            .accessibilityAddTraits(.updatesFrequently)
            // a new verdict ("Solved ✓", "Try again") is spoken as it appears, not only felt as a buzz
            .onChange(of: text) { _, new in
                if !new.isEmpty { AccessibilityNotification.Announcement(new).post() }
            }
    }
}

/// The ‹ chip at the top left of a puzzle page: back to Home (the bar with the system's back button is hidden).
struct BackChip: View {
    let action: () -> Void
    @Environment(\.textScale) private var textScale
    var body: some View {
        Button(action: action) {
            Image(systemName: "chevron.backward")
                .font(.system(size: 13 * textScale, weight: .semibold))
                .frame(width: NextChip.height, height: NextChip.height)
        }
        .buttonStyle(.plain)
        .foregroundStyle(.white)
        .background(Circle().fill(Color.white.opacity(0.18)))
        .accessibilityLabel("Back")
    }
}

/// The small Next button above a finished puzzle. Double Tap is the screen's "primary action", and this is the only
/// control that claims it, so a pinch always means Next.
struct NextChip: View {
    static let height: CGFloat = 28
    let action: () -> Void
    @Environment(\.textScale) private var textScale

    var body: some View {
        Button(action: action) {
            HStack(spacing: 2) {
                Text("Next")
                Image(systemName: "chevron.forward")
            }
            .font(.system(size: 13 * textScale, weight: .semibold))
            .minimumScaleFactor(0.8)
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

/// How much larger than the default the watch's text size is, for the few fixed sizes on the puzzle page (status
/// line, chips, Blind's strip): 1 at the default size and smaller, up to 4/3 at the larger ones (3 Dec 2026 review).
/// The rest of the app uses text styles (.footnote, .headline), which follow Larger Text on their own.
extension EnvironmentValues {
    var textScale: CGFloat {
        switch dynamicTypeSize {
        case ...DynamicTypeSize.large: return 1
        case .xLarge: return 1.1
        case .xxLarge: return 1.2
        default: return 4.0 / 3
        }
    }
}
