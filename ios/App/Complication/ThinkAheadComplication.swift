import WidgetKit
import SwiftUI
import ThinkAheadKit

/*
 The watch complication (roadmap #34, 28 Nov 2026): on a watch face or in the Smart Stack, what waits on the watch:
 tactics to try again (#285) and Blind tactics due, and the Tactics rating. A tap opens that set.

 On watchOS a complication is a widget too: a small extension that draws a timeline ahead of time and can't see the
 watch app's own files. The watch app writes a forecast (ThinkAheadKit's Glance.watch, from its progress) into the App
 Group folder they share, with a point at each moment a puzzle comes due, so the count goes up at midnight by itself.
*/
@main
struct ThinkAheadComplications: WidgetBundle {
    var body: some Widget { WaitingComplication() }
}

struct WaitingComplication: Widget {
    var body: some WidgetConfiguration {
        StaticConfiguration(kind: "waiting", provider: Provider()) { WaitingView(entry: $0) }
            .configurationDisplayName("Think Ahead")
            .description("Tactics to try again and Blind tactics due.")
            .supportedFamilies([.accessoryCircular, .accessoryRectangular, .accessoryInline, .accessoryCorner])
    }
}

struct Entry: TimelineEntry {
    let date: Date
    let point: Glance.Point?           // nil: the watch app hasn't run since it was installed
    let title: String?
}

struct Provider: TimelineProvider {
    private let sample = Entry(date: Date(), point: Glance.Point(at: 0, n: 3, lines: ["1 to try again", "2 Blind due"], hash: "blind"), title: "Tactics 1850")

    func placeholder(in context: Context) -> Entry { sample }

    func getSnapshot(in context: Context, completion: @escaping (Entry) -> Void) {
        completion(context.isPreview && Glance.read() == nil ? sample : entries(Glance.read()).first ?? sample)
    }

    func getTimeline(in context: Context, completion: @escaping (Timeline<Entry>) -> Void) {
        // the watch app asks again when its forecast changes (Store.updateGlance)
        completion(Timeline(entries: entries(Glance.read()), policy: .never))
    }

    private func entries(_ g: Glance?) -> [Entry] {
        let now = Date().timeIntervalSince1970 * 1000
        guard let g else { return [Entry(date: Date(), point: nil, title: nil)] }
        return g.dates(from: now).map { t in Entry(date: Date(timeIntervalSince1970: t / 1000), point: g.point(at: t), title: g.title) }
    }
}

struct WaitingView: View {
    let entry: Entry
    @Environment(\.widgetFamily) private var family

    private var n: Int { entry.point?.n ?? 0 }
    private var link: URL? { URL(string: "thinkahead://" + (entry.point?.hash ?? "tactics")) }
    private static let brass = Color(red: 0xd4 / 255, green: 0xb2 / 255, blue: 0x7d / 255)   // Open's dark --accent

    var body: some View {
        content.widgetURL(link).containerBackground(for: .widget) { Color.clear }
    }

    @ViewBuilder private var content: some View {
        switch family {
        case .accessoryCircular:
            ZStack {
                AccessoryWidgetBackground()
                if entry.point == nil {
                    Text("–").font(.title3.weight(.semibold))   // the app has not run yet: not "done" (as the iPhone widget)
                } else if n > 0 {
                    VStack(spacing: -2) {
                        Text("\(n)").font(.title3.weight(.semibold)).minimumScaleFactor(0.6)
                        Text("to do").font(.system(size: 10))
                    }
                } else {
                    Image(systemName: "checkmark").font(.title3.weight(.semibold))
                }
            }
            .widgetAccentable()
            .accessibilityLabel(entry.point == nil ? "Think Ahead" : n > 0 ? "\(n) waiting in Think Ahead" : "Nothing waiting in Think Ahead")
        case .accessoryCorner:
            Text(entry.point == nil ? "–" : n > 0 ? "\(n)" : "✓").font(.title3.weight(.semibold))
                .widgetLabel(n > 0 ? "to do" : (entry.title ?? "Think Ahead"))
        case .accessoryInline:
            Text(n > 0 ? "\(n) to do · Think Ahead" : entry.title ?? "Think Ahead")
        default:
            VStack(alignment: .leading, spacing: 1) {
                Text("Think Ahead").font(.headline).foregroundStyle(Self.brass).widgetAccentable()
                if entry.point == nil {
                    Text("Open the app once").font(.body)
                } else if n > 0 {
                    ForEach((entry.point?.lines ?? []).prefix(2), id: \.self) { Text($0).font(.body) }
                } else {
                    Text("Nothing to review").font(.body)
                }
                if let t = entry.title, (entry.point?.lines.count ?? 0) < 2 { Text(t).font(.footnote).foregroundStyle(.secondary) }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
    }
}
