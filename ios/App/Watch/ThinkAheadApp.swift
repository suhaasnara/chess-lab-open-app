import SwiftUI
import ThinkAheadKit

/*
 Think Ahead on the Apple Watch (docs/02-screens.md): a complete trainer on its own, with its own puzzle sets and its
 own progress. W0 first launch, W1 Home, W2 Tactics, W5 Settings, W6 About. Calculation and Blind tactics come in PR 11,
 the sync with the iPhone in PR 12.
*/
@main
struct ThinkAheadApp: App {
    @StateObject private var boot = Boot.shared
    @AppStorage(WatchSettings.welcomed) private var welcomed = false
    @Environment(\.scenePhase) private var phase

    var body: some Scene {
        WindowGroup {
            if !welcomed { FirstLaunch { welcomed = true } }
            else if let store = boot.store { HomeView().environmentObject(store).environmentObject(store.sync) }
            else { ProgressView().accessibilityLabel("Loading puzzles") }
        }
        // each time it opens: send what waits, and redraw the counts (a day may have passed since: reviews and misses come
        // due at midnight, and Home would show yesterday's numbers until something else changed; 3 Dec 2026 review)
        .onChange(of: phase) { _, p in if p == .active, let store = boot.store { store.refresh(); store.sync.flush() } }
    }
}

/// Makes the Store once the bundled sets are read, off the main thread, so the first frame (and the spinner) shows at
/// once (3 Dec 2026 review). Started when the app starts, also when watchOS launches it in the background for a sync.
@MainActor
final class Boot: ObservableObject {
    static let shared = Boot()
    @Published private(set) var store: Store?

    private init() {
        Task {
            let b = await Task.detached(priority: .userInitiated) { Store.Bundled.read() }.value
            store = Store(b)
        }
    }
}

/// W0: shown once. No sign-in, nothing to set up; how a puzzle page works (27 Nov 2026, roadmap #278: nothing said
/// that the page scrolls or where Back is). Settings → How it works shows the same.
struct FirstLaunch: View {
    let start: () -> Void
    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 10) {
                Text("Think Ahead").font(.title3.bold())
                Text("Tactics, calculation and blind tactics on your wrist.")
                HowTo()
                Text("Works on its own: your progress stays on this watch. With the iPhone app, it also goes to your iPhone.")
                    .font(.footnote).foregroundStyle(.secondary)
                Button("Start", action: start).buttonStyle(.borderedProminent).tint(Palette.accentSolid)
            }
            .scenePadding(.horizontal)
        }
    }
}

/// How a puzzle page works, in five lines (W0 and Settings → How it works).
struct HowTo: View {
    var heading = true                       // off under Settings → How it works, whose title says it already
    private let rows: [(String, String)] = [
        ("hand.tap", "Tap a piece, then its square."),
        ("text.alignleft", "The line under the board says how it went."),
        ("arrow.down", "Scroll down for the moves and the facts."),
        ("chevron.forward", "Next is at the top, or pinch twice (Double Tap)."),
        ("chevron.backward", "‹ at the top left goes back."),
    ]
    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            if heading { Text("How it works").font(.footnote.weight(.semibold)).foregroundStyle(Palette.accent) }
            ForEach(rows.indices, id: \.self) { i in
                HStack(alignment: .firstTextBaseline, spacing: 6) {
                    Image(systemName: rows[i].0).font(.caption2).foregroundStyle(Palette.accent).frame(width: 16)
                        .accessibilityHidden(true)
                    Text(rows[i].1).font(.footnote)
                }
            }
        }
    }
}

/// Settings → How it works.
struct HowToView: View {
    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 10) {
                HowTo(heading: false)
                Text("Turn the Crown to step through a finished puzzle's moves. Swiping in from the left edge goes back too.")
                    .font(.footnote).foregroundStyle(.secondary)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .scenePadding(.horizontal)
        }
        .navigationTitle("How it works")
    }
}

/// W1: the sets, each with what's waiting in it, Settings, and where progress stands.
struct HomeView: View {
    @EnvironmentObject var store: Store
    @EnvironmentObject var sync: Sync
    @AppStorage(WatchSettings.tacticsRange) private var range = "near"
    @AppStorage(WatchSettings.calcMode) private var calcMode = "play"
    @AppStorage(WatchSettings.blindPlies) private var plies = 4
    @AppStorage(WatchSettings.blindAuto) private var auto = false
    #if DEBUG
    // simulator checks only: `xcrun simctl launch <watch> <bundle id> -open blind` opens a set straight away
    @State private var path: [String] = {
        let a = ProcessInfo.processInfo.arguments
        return a.firstIndex(of: "-open").flatMap { $0 + 1 < a.count ? [a[$0 + 1]] : nil } ?? []
    }()
    #else
    @State private var path: [String] = []
    #endif

    var body: some View {
        NavigationStack(path: $path) {
            List {
                if let err = store.loadError {
                    Text("The puzzles didn't load (\(err)). Reinstall the app.").font(.footnote).foregroundStyle(Palette.error)
                }
                if let note = store.progressNote {
                    Text(note).font(.footnote).foregroundStyle(Palette.warn)
                }
                NavigationLink { TacticSession() } label: {
                    let missed = store.counts.missed, fresh = "\((store.counts.untried[range] ?? 0).formatted()) new"
                    row("Tactics", store.shown.tac.n == 0 ? "Not rated yet" : "Rating \(store.shown.tac.r)",
                        missed > 0 ? "\(missed.formatted()) to try again · " + fresh : fresh)
                }
                NavigationLink { CalcSession() } label: {
                    row("Calculation", (calcMode == "reveal" ? "Think, then reveal" : "Play it") + " · 2200+", "\(store.counts.calc.formatted()) new")
                }
                NavigationLink { BlindSession() } label: {
                    let due = store.counts.due
                    row("Blind tactics", (store.shown.blind.n == 0 ? "Not rated yet" : "Rating \(store.shown.blind.r)") + " · \(auto ? "Auto, " : "")\(plies) hidden",
                        due > 0 ? "\(due.formatted()) due for review" : "\(store.counts.newBlind.formatted()) new")
                }
                NavigationLink { SettingsView() } label: { Text("Settings") }
                Section {
                    Text(footer).font(.footnote).foregroundStyle(.secondary)
                }
            }
            .navigationTitle("Think Ahead")
            // a tap on the complication (roadmap #34): thinkahead://blind or thinkahead://tactics opens that set
            .onOpenURL { url in
                guard url.scheme == "thinkahead", let set = url.host, ["tactics", "calc", "blind"].contains(set) else { return }
                path = [set]
            }
            .navigationDestination(for: String.self) { s in
                switch s { case "calc": CalcSession(); case "blind": BlindSession(); case "settings": SettingsView(); case "about": AboutView(); case "howto": HowToView(); default: TacticSession() }
            }
        }
    }

    /// Where progress stands, in plain words (W1): on this watch only, waiting for the iPhone, or synced.
    private var footer: String {
        let n = store.progress.log.count
        guard sync.companion else { return "Progress on this watch" }
        if n > 0 { return "\(n) result\(n == 1 ? "" : "s") waiting for your iPhone" }
        guard let at = sync.syncedAt else { return "Open Think Ahead on your iPhone to sync" }
        return "Synced with iPhone " + at.formatted(.relative(presentation: .named))
    }

    /// A set: its name, how you stand in it, and what waits (19 Nov 2026: the count had no word beside it).
    private func row(_ title: String, _ sub: String, _ waiting: String) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(title).font(.headline)
            Text(sub).font(.footnote).foregroundStyle(.secondary)
            Text(waiting).font(.footnote.monospacedDigit()).foregroundStyle(Palette.success)
        }
    }
}

/// W5: the watch's own settings.
struct SettingsView: View {
    @AppStorage(WatchSettings.tacticsRange) private var range = "near"
    @AppStorage(WatchSettings.vibration) private var vibration = true
    @AppStorage(WatchSettings.autoNextTactics) private var autoNext = false
    @AppStorage(WatchSettings.autoNextBlind) private var autoNextBlind = false
    @AppStorage(WatchSettings.autoNextCalc) private var autoNextCalc = false
    @AppStorage(WatchSettings.calcMode) private var calcMode = "play"
    @AppStorage(WatchSettings.blindPlies) private var plies = 4
    @AppStorage(WatchSettings.blindAuto) private var auto = false
    @AppStorage(WatchSettings.blindRun) private var run = 0
    @AppStorage(WatchSettings.coords) private var coords = true

    /// 2, 4, 6, 8, and on a 44 mm or larger watch 10, 12 and 16 (roadmap #200: he liked 8 and wanted more; 16 is what
    /// the sets carry and the site's own maximum), plus the number in use when it is another one (from the iPhone, or
    /// where Auto left it): the picker showed nothing for it (roadmap #282).
    private var choices: [Int] {
        Set([2, 4, 6, 8] + (blindMaxPlies > 8 ? [10, 12, 16] : []) + (auto ? [] : [plies])).sorted()
    }

    /// Auto, then the choices (Auto starts from the current number and moves with your streak).
    private var hidden: Binding<Int> {
        Binding(get: { auto ? 0 : plies }, set: { v in
            if v == 0 { auto = true } else { auto = false; plies = v }
            run = 0
        })
    }

    var body: some View {
        List {
            Section("Tactics") {
                Picker("Puzzles", selection: $range) {
                    Text("Easier").tag("easier")
                    Text("Near my rating").tag("near")
                    Text("Harder").tag("harder")
                }
                Toggle("Auto next", isOn: $autoNext)
            }
            Section("Calculation") {
                Picker("Mode", selection: $calcMode) {
                    Text("Play it").tag("play")
                    Text("Think, then reveal").tag("reveal")
                }
                if calcMode == "play" { Toggle("Auto next", isOn: $autoNextCalc) }
            }
            Section("Blind tactics") {
                Picker("Hidden moves", selection: hidden) {
                    Text("Auto").tag(0)
                    ForEach(choices, id: \.self) { Text("\($0)").tag($0) }
                }
                Toggle("Auto next", isOn: $autoNextBlind)
            }
            Section("Board") {
                Toggle("Coordinates", isOn: $coords)
            }
            Section {
                Toggle("Vibration", isOn: $vibration)
            } footer: {
                Text("Auto next: after a puzzle solved first try (Calculation: the whole line), the next one comes up by itself; in Blind tactics once the board has played the line out. Hidden moves, Auto: one more after 3 clean solves in a row, one fewer after 2 misses.")
            }
            NavigationLink { HowToView() } label: { Text("How it works") }
            NavigationLink { AboutView() } label: { Text("About") }
        }
        .navigationTitle("Settings")
    }
}

/// W6: required by the GPL (where the source is) and by the App Store (what happens to your data).
struct AboutView: View {
    @EnvironmentObject var store: Store
    private var version: String {
        let i = Bundle.main.infoDictionary ?? [:]
        return "\(i["CFBundleShortVersionString"] ?? "?") (\(i["CFBundleVersion"] ?? "?"))"
    }
    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 10) {
                Text("Think Ahead \(version)").font(.headline)
                section("Privacy", "Your progress stays on this watch and your iPhone. Nothing is sent anywhere else.")
                section("Puzzles", "Lichess, CC0. Set \(store.sets?.version ?? "not loaded").")
                section("Pieces and board", "Pieces: cburnett (GPLv2+). Board: Lichess maple (AGPLv3+).")
                section("Source", "Free software (GPL-3.0): github.com/suhaasnara/chess-lab-open-app")
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .scenePadding(.horizontal)
        }
        .navigationTitle("About")
    }

    private func section(_ title: String, _ text: String) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(title).font(.footnote.weight(.semibold)).foregroundStyle(Palette.accent)
            Text(text).font(.footnote)
        }
    }
}
