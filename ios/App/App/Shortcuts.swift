import AppIntents

/*
 App Shortcuts (roadmap #480): "Start today's session", "Tactics" and "Blind tactics" in Siri, Spotlight, the Shortcuts
 app and on the Action button, with nothing for him to set up (App Intents, iOS 16+). Each opens the app on its page
 through the same route as the widget's links (Incoming: a page name the page takes when it starts or at once if it
 runs), so the page needs no new code.
*/
private func openPage(_ hash: String) {
    Incoming.shared.open(hash)
}

struct OpenTodayIntent: AppIntent {
    static let title: LocalizedStringResource = "Start today's session"
    static let description = IntentDescription("Opens Think Ahead on Today: your reviews and puzzles due.")
    static let openAppWhenRun = true
    @MainActor func perform() async throws -> some IntentResult { openPage("#today"); return .result() }
}

struct OpenTacticsIntent: AppIntent {
    static let title: LocalizedStringResource = "Tactics"
    static let description = IntentDescription("Opens Think Ahead on Tactics.")
    static let openAppWhenRun = true
    @MainActor func perform() async throws -> some IntentResult { openPage("#tactics"); return .result() }
}

struct OpenBlindIntent: AppIntent {
    static let title: LocalizedStringResource = "Blind tactics"
    static let description = IntentDescription("Opens Think Ahead on Blind tactics.")
    static let openAppWhenRun = true
    @MainActor func perform() async throws -> some IntentResult { openPage("#blind"); return .result() }
}

struct ThinkAheadShortcuts: AppShortcutsProvider {
    static var appShortcuts: [AppShortcut] {
        AppShortcut(intent: OpenTodayIntent(),
                    phrases: ["Start today's session in \(.applicationName)", "Open today in \(.applicationName)",
                              "\(.applicationName) today"],
                    shortTitle: "Today", systemImageName: "sun.max")
        AppShortcut(intent: OpenTacticsIntent(),
                    phrases: ["Tactics in \(.applicationName)", "Open tactics in \(.applicationName)"],
                    shortTitle: "Tactics", systemImageName: "bolt")
        AppShortcut(intent: OpenBlindIntent(),
                    phrases: ["Blind tactics in \(.applicationName)", "Open blind tactics in \(.applicationName)"],
                    shortTitle: "Blind tactics", systemImageName: "eye.slash")
    }
}
