import WidgetKit
import SwiftUI
import ThinkAheadKit

/*
 The puzzle widget (roadmap #479): your next puzzle on Today, as a board on the home screen (small and large) and in
 StandBy (an iPhone on its side, charging, shows small widgets large). A tap opens that puzzle in Tactics.

 The page picks the puzzle (Today's plan: the first one not yet solved today) and writes it into the glance with the
 reviews forecast (WatchBridge.setGlance); the widget only draws it. The board and the pieces are Open's (Lichess's
 maple wood and cburnett set, copied by tools/make_watch_assets.py into this folder's asset catalog), drawn from the side
 to move, with the opponent's setup move highlighted as on the site.
*/
struct PuzzleWidget: Widget {
    var body: some WidgetConfiguration {
        StaticConfiguration(kind: "puzzle", provider: PuzzleProvider()) { PuzzleView(entry: $0) }
            .configurationDisplayName("Puzzle")
            .description("Your next puzzle from Today. Tap to solve it.")
            .supportedFamilies([.systemSmall, .systemLarge])
    }
}

struct PuzzleEntry: TimelineEntry {
    let date: Date
    let puzzle: Glance.Puzzle?
    let known: Bool                   // the app has written a glance (else: open it once)
}

struct PuzzleProvider: TimelineProvider {
    // the setup of Lichess puzzle 00FF5 (CC0), for the widget gallery
    private let sample = PuzzleEntry(date: Date(), puzzle: Glance.Puzzle(
        id: "00FF5", fen: "r3k3/ppp1qp2/1b1p3p/4p2r/2B1P1b1/P1PP1P2/1P4PQ/RN3R1K b q - 2 18", pre: "e7h4",
        title: "Puzzle", rating: 1919), known: true)

    func placeholder(in context: Context) -> PuzzleEntry { sample }

    func getSnapshot(in context: Context, completion: @escaping (PuzzleEntry) -> Void) {
        let g = Glance.read()
        completion(context.isPreview && g?.puzzle == nil ? sample : entry(g))
    }

    func getTimeline(in context: Context, completion: @escaping (Timeline<PuzzleEntry>) -> Void) {
        // the app asks for a new timeline when the puzzle changes (WatchBridge.setGlance: Glance.sameForecast)
        completion(Timeline(entries: [entry(Glance.read())], policy: .never))
    }

    private func entry(_ g: Glance?) -> PuzzleEntry { PuzzleEntry(date: Date(), puzzle: g?.puzzle, known: g != nil) }
}

struct PuzzleView: View {
    let entry: PuzzleEntry
    @Environment(\.widgetFamily) private var family

    private var link: URL? {
        entry.puzzle.map { URL(string: "thinkahead://puzzle?id=\($0.id)") } ?? URL(string: "thinkahead://open#today")
    }

    var body: some View {
        content.widgetURL(link ?? nil).widgetGround(home: true)
    }

    @ViewBuilder private var content: some View {
        if let p = entry.puzzle, let pos = p.position {
            let toMove = pos.board.whiteToMove ? "White to move" : "Black to move"
            if family == .systemLarge {
                VStack(alignment: .leading, spacing: 8) {
                    HStack(alignment: .firstTextBaseline) {
                        Text("Think Ahead").font(.caption.weight(.semibold)).foregroundStyle(WidgetPalette.brass)
                        Spacer()
                        Text([p.title, p.rating.map(String.init)].compactMap { $0 }.joined(separator: " · "))
                            .font(.caption).foregroundStyle(WidgetPalette.text2)
                    }
                    WidgetBoard(board: pos.board, last: pos.last).frame(maxWidth: .infinity)
                    Text("\(toMove) · tap to solve").font(.subheadline.weight(.medium)).foregroundStyle(WidgetPalette.head)
                }
            } else {
                WidgetBoard(board: pos.board, last: pos.last)
                    .accessibilityLabel("Think Ahead puzzle: \(toMove)")
            }
        } else {
            VStack(alignment: .leading, spacing: 4) {
                Text("Think Ahead").font(.caption.weight(.semibold)).foregroundStyle(WidgetPalette.brass)
                Spacer(minLength: 0)
                Text(entry.known ? "No puzzle waiting" : "Your puzzle")
                    .font(.system(.title3, design: .serif).weight(.semibold)).foregroundStyle(WidgetPalette.head)
                Text(entry.known ? "Open Think Ahead for more." : "Open Think Ahead once to see it here.")
                    .font(.caption).foregroundStyle(WidgetPalette.text2)
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        }
    }
}

/// The board, from the side to move, with the last move washed as on the site (Lichess's green-yellow).
struct WidgetBoard: View {
    let board: Board
    let last: (Int, Int)?

    private static let lastWash = Color(red: 155 / 255, green: 199 / 255, blue: 0).opacity(0.41)

    var body: some View {
        GeometryReader { geo in
            let side = min(geo.size.width, geo.size.height), s = side / 8, flipped = !board.whiteToMove
            ZStack(alignment: .topLeading) {
                Image("maple").resizable().interpolation(.high)
                ForEach(0..<64, id: \.self) { sq in
                    let col = flipped ? 7 - sq % 8 : sq % 8, row = flipped ? sq / 8 : 7 - sq / 8
                    ZStack {
                        if let last, sq == last.0 || sq == last.1 { Self.lastWash }
                        if let p = board.squares[sq] {
                            Image("piece-" + (Board.isWhite(p) ? "w" : "b") + String(p).uppercased())
                                .resizable().interpolation(.high).aspectRatio(contentMode: .fit)
                        }
                    }
                    .frame(width: s, height: s)
                    .offset(x: CGFloat(col) * s, y: CGFloat(row) * s)
                }
            }
            .frame(width: side, height: side)
            .clipShape(RoundedRectangle(cornerRadius: max(4, side / 40)))
            .position(x: geo.size.width / 2, y: geo.size.height / 2)
        }
        .aspectRatio(1, contentMode: .fit)
        .accessibilityHidden(true)
    }
}
