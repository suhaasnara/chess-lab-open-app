import WidgetKit
import SwiftUI
import ThinkAheadKit

/*
 The home-screen widget (roadmap #34, 28 Nov 2026), on the iPhone and iPad home screen and the Lock Screen: how many
 reviews are due (Drills, Blind tactics, Endgames, Blunder check: the review reminder's counts) and, when none is, when
 the next one comes. A tap opens the page with the most due.

 A widget is a separate small program (an app extension) that iOS runs now and then to draw a few views ahead of time
 (a "timeline"); it can't read the site's storage. Open's page writes a forecast (ThinkAheadKit's Glance) into the App
 Group folder both can read (WatchBridge.setGlance), and the timeline has an entry at each moment a count changes, so a
 review that comes due on Thursday afternoon shows then, without the app running.
*/
@main
struct ThinkAheadWidgets: WidgetBundle {
    var body: some Widget {
        DueWidget()
        PuzzleWidget()
    }
}

struct DueWidget: Widget {
    var body: some WidgetConfiguration {
        StaticConfiguration(kind: "due", provider: Provider()) { DueView(entry: $0) }
            .configurationDisplayName("Reviews due")
            .description("How many reviews are due in Think Ahead, and when the next one comes.")
            .supportedFamilies([.systemSmall, .systemMedium, .accessoryCircular, .accessoryRectangular, .accessoryInline])
    }
}

struct Entry: TimelineEntry {
    let date: Date
    let point: Glance.Point?          // nil: the app hasn't written a glance yet
    let next: Glance.Point?
}

struct Provider: TimelineProvider {
    private let sample = Entry(date: Date(), point: Glance.Point(at: 0, n: 3, lines: ["2 drills", "1 Blind tactic"], hash: "#drills"), next: nil)

    func placeholder(in context: Context) -> Entry { sample }

    func getSnapshot(in context: Context, completion: @escaping (Entry) -> Void) {
        completion(context.isPreview && Glance.read() == nil ? sample : entries(Glance.read()).first ?? sample)
    }

    func getTimeline(in context: Context, completion: @escaping (Timeline<Entry>) -> Void) {
        // the app asks for a new timeline whenever its forecast changes (WatchBridge.setGlance), so none is asked for here
        completion(Timeline(entries: entries(Glance.read()), policy: .never))
    }

    private func entries(_ g: Glance?) -> [Entry] {
        let now = Date().timeIntervalSince1970 * 1000
        guard let g else { return [Entry(date: Date(), point: nil, next: nil)] }
        return g.dates(from: now).map { t in Entry(date: Date(timeIntervalSince1970: t / 1000), point: g.point(at: t), next: g.next(after: t)) }
    }
}

/// Open's Navy & Maple colours (site/shared/theme.css): paper and navy grounds, brass for the name.
enum WidgetPalette {
    static let ground = dynamic(light: 0xf9f6f2, dark: 0x0a1423)
    static let head = dynamic(light: 0x13284a, dark: 0xf5f1ea)
    static let text2 = dynamic(light: 0x555e6c, dark: 0xa4abb8)
    static let brass = dynamic(light: 0x7f5b2b, dark: 0xd4b27d)

    private static func dynamic(light: UInt32, dark: UInt32) -> Color {
        Color(UIColor { $0.userInterfaceStyle == .dark ? UIColor(hex: dark) : UIColor(hex: light) })
    }
}

extension UIColor {
    convenience init(hex: UInt32) {
        self.init(red: CGFloat((hex >> 16) & 0xff) / 255, green: CGFloat((hex >> 8) & 0xff) / 255, blue: CGFloat(hex & 0xff) / 255, alpha: 1)
    }
}

struct DueView: View {
    let entry: Entry
    @Environment(\.widgetFamily) private var family

    private var n: Int { entry.point?.n ?? 0 }
    private var lines: [String] { entry.point?.lines ?? [] }
    private var link: URL? { URL(string: "thinkahead://open" + (entry.point?.hash ?? "#today")) }

    var body: some View {
        content.widgetURL(link).widgetGround(home: family == .systemSmall || family == .systemMedium)
    }

    @ViewBuilder private var content: some View {
        switch family {
        case .accessoryCircular:
            ZStack {
                AccessoryWidgetBackground()
                VStack(spacing: 0) {
                    Text(entry.point == nil ? "–" : "\(n)").font(.title2.weight(.semibold)).minimumScaleFactor(0.6)
                    Text("due").font(.caption2)
                }
            }
            .accessibilityLabel(entry.point == nil ? "Think Ahead" : "\(n) due in Think Ahead")
        case .accessoryRectangular:
            VStack(alignment: .leading, spacing: 1) {
                Text("Think Ahead").font(.headline).widgetAccentable()
                Text(headline).font(.body)
                Text(detail).font(.caption).foregroundStyle(.secondary)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        case .accessoryInline:
            Text(entry.point == nil ? "Think Ahead" : n > 0 ? "\(n) due in Think Ahead" : "Think Ahead: nothing due")
        case .systemMedium:
            HStack(alignment: .top, spacing: 16) {
                count.frame(maxWidth: .infinity, alignment: .leading)
                VStack(alignment: .leading, spacing: 4) {
                    ForEach(lines.prefix(4), id: \.self) { Text($0).font(.subheadline).foregroundStyle(WidgetPalette.head) }
                    if n == 0 { Text(detail).font(.subheadline).foregroundStyle(WidgetPalette.text2) }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
            }
        default:
            VStack(alignment: .leading, spacing: 2) {
                count
                Spacer(minLength: 2)
                Text(n > 0 ? lines.prefix(2).joined(separator: ", ") : detail)
                    .font(.caption).foregroundStyle(WidgetPalette.text2).lineLimit(2)
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        }
    }

    /// The name, then the number or "Nothing due".
    private var count: some View {
        VStack(alignment: .leading, spacing: 2) {
            Text("Think Ahead").font(.caption.weight(.semibold)).foregroundStyle(WidgetPalette.brass)
            if entry.point == nil {
                Text("Open the app to see what's due").font(.subheadline).foregroundStyle(WidgetPalette.head)
            } else if n > 0 {
                Text("\(n)").font(.system(size: 44, weight: .semibold, design: .serif)).foregroundStyle(WidgetPalette.head)
                    .minimumScaleFactor(0.5).lineLimit(1)
                Text(n == 1 ? "review due" : "reviews due").font(.subheadline).foregroundStyle(WidgetPalette.head)
            } else {
                Text("Nothing due").font(.system(.title3, design: .serif).weight(.semibold)).foregroundStyle(WidgetPalette.head)
            }
        }
    }

    private var headline: String {
        entry.point == nil ? "Open the app" : n > 0 ? (n == 1 ? "1 review due" : "\(n) reviews due") : "Nothing due"
    }

    /// The first line, or when the next review comes ("Next: tomorrow", "Next: Thursday", "Next: 9 Dec").
    private var detail: String {
        if n > 0 { return lines.first ?? "" }
        guard let next = entry.next else { return entry.point == nil ? "" : "No reviews scheduled" }
        return "Next: " + Self.when(Date(timeIntervalSince1970: next.at / 1000), from: entry.date)
    }

    static func when(_ d: Date, from now: Date, calendar: Calendar = .current) -> String {
        let days = calendar.dateComponents([.day], from: calendar.startOfDay(for: now), to: calendar.startOfDay(for: d)).day ?? 0
        if days <= 0 { return "today, " + d.formatted(date: .omitted, time: .shortened) }
        if days == 1 { return "tomorrow" }
        if days < 7 { return d.formatted(.dateTime.weekday(.wide)) }
        return d.formatted(.dateTime.day().month(.abbreviated))
    }
}

extension View {
    /// iOS 17 draws a widget's ground itself (and removes it in StandBy and on a tinted home screen); iOS 16 needs it here,
    /// on the home screen only (the Lock Screen's widgets have none).
    @ViewBuilder func widgetGround(home: Bool) -> some View {
        if #available(iOS 17.0, *) {
            containerBackground(for: .widget) { WidgetPalette.ground }
        } else if home {
            padding().background(WidgetPalette.ground)
        } else {
            self
        }
    }
}
