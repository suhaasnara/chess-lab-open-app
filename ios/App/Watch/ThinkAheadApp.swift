import SwiftUI
import ThinkAheadKit

/*
 Think Ahead on the Apple Watch (docs/02-screens.md): a complete trainer on its own, with its own puzzle sets and its
 own progress. W0 first launch, W1 Home, W2 Tactics, W5 Settings, W6 About. Calculation and Blind tactics come in PR 11,
 the sync with the iPhone in PR 12.
*/
@main
struct ThinkAheadApp: App {
    @StateObject private var store = Store.shared
    @AppStorage(WatchSettings.welcomed) private var welcomed = false

    var body: some Scene {
        WindowGroup {
            if welcomed { HomeView().environmentObject(store) } else { FirstLaunch { welcomed = true } }
        }
    }
}

/// W0: shown once. No sign-in, nothing to set up.
struct FirstLaunch: View {
    let start: () -> Void
    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 10) {
                Text("Think Ahead").font(.title3.bold())
                Text("Tactics, calculation and blind tactics on your wrist.")
                Text("Works on its own: your progress stays on this watch. With the iPhone app, it also goes to your iPhone.")
                    .font(.footnote).foregroundStyle(.secondary)
                Button("Start", action: start).buttonStyle(.borderedProminent).tint(Palette.accentSolid)
            }
            .padding(.horizontal, 6)
        }
    }
}

/// W1: the sets, each with what's waiting in it, Settings, and where progress stands.
struct HomeView: View {
    @EnvironmentObject var store: Store
    @AppStorage(WatchSettings.tacticsRange) private var range = "near"
    #if DEBUG
    // simulator checks only: `xcrun simctl launch <watch> <bundle id> -openTactics` opens Tactics straight away
    @State private var path = ProcessInfo.processInfo.arguments.contains("-openTactics") ? ["tactics"] : []
    #else
    @State private var path: [String] = []
    #endif

    var body: some View {
        NavigationStack(path: $path) {
            List {
                if let err = store.loadError {
                    Text("The puzzles didn't load (\(err)). Reinstall the app.").font(.footnote).foregroundStyle(Palette.error)
                }
                NavigationLink { TacticSession() } label: {
                    row("Tactics", "\(store.untriedTactics(range).count)", "Rating \(store.shown.tac.r)")
                }
                NavigationLink { SettingsView() } label: { Text("Settings") }
                Section {
                    Text(footer).font(.footnote).foregroundStyle(.secondary)
                }
            }
            .navigationTitle("Think Ahead")
            .navigationDestination(for: String.self) { _ in TacticSession() }
        }
    }

    /// Where progress stands, in plain words. Until the iPhone sync (PR 12) it is always on this watch.
    private var footer: String {
        let n = store.progress.log.count
        return n == 0 ? "Progress on this watch" : "Progress on this watch · \(n) result\(n == 1 ? "" : "s")"
    }

    private func row(_ title: String, _ count: String, _ sub: String?) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            HStack {
                Text(title).font(.headline)
                Spacer()
                Text(count).font(.headline.monospacedDigit()).foregroundStyle(Palette.success)
            }
            if let sub { Text(sub).font(.footnote).foregroundStyle(.secondary) }
        }
    }
}

/// W5: the watch's own settings.
struct SettingsView: View {
    @AppStorage(WatchSettings.tacticsRange) private var range = "near"
    @AppStorage(WatchSettings.vibration) private var vibration = true
    @AppStorage(WatchSettings.autoNextTactics) private var autoNext = false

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
            Section {
                Toggle("Vibration", isOn: $vibration)
            } footer: {
                Text("Auto next: after a puzzle solved first try, the next one comes up by itself.")
            }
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
            VStack(alignment: .leading, spacing: 8) {
                Text("Think Ahead \(version)").font(.headline)
                Text("Puzzles: Lichess, CC0 (\(store.sets?.version ?? "no sets")).")
                Text("Pieces: cburnett (GPLv2+). Board: Lichess maple (AGPLv3+).")
                Text("This app is free software (GPL-3.0). Source: github.com/suhaasnara/chess-lab-open-app")
                Text("Your progress stays on this watch and your iPhone. Nothing is sent anywhere else.")
            }
            .font(.footnote)
        }
        .navigationTitle("About")
    }
}
