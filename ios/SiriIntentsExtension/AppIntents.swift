import AppIntents
import Foundation

struct StartTimerIntent: AppIntent {
    static var title: LocalizedStringResource = "Tätigkeit starten"
    static var description = IntentDescription("Startet eine Zeitmessung in Time Tracking.")

    // Opens the main app — the app reads the category from the intent via URL.
    static var openAppWhenRun: Bool = true

    @Parameter(title: "Kategorie", description: "Name der Tätigkeit")
    var categoryName: String

    static var parameterSummary: some ParameterSummary {
        Summary("Starte \(\.$categoryName) in Time Tracking")
    }

    func perform() async throws -> some IntentResult & ProvidesDialog {
        return .result(dialog: "Starte \(categoryName) in Time Tracking.")
    }
}

struct StopTimerIntent: AppIntent {
    static var title: LocalizedStringResource = "Zeitmessung stoppen"
    static var description = IntentDescription("Stoppt die laufende Zeitmessung in Time Tracking.")

    static var openAppWhenRun: Bool = true

    func perform() async throws -> some IntentResult & ProvidesDialog {
        return .result(dialog: "Zeitmessung wird gestoppt.")
    }
}

struct TimeTrackingShortcuts: AppShortcutsProvider {
    static var appShortcuts: [AppShortcut] {
        AppShortcut(
            intent: StartTimerIntent(),
            phrases: [
                "Starte \(\.$categoryName) in \(.applicationName)",
                "Starte \(\.$categoryName) in Time Tracking",
                "Start \(\.$categoryName) in \(.applicationName)",
            ],
            shortTitle: "Tätigkeit starten",
            systemImageName: "play.circle"
        )
        AppShortcut(
            intent: StopTimerIntent(),
            phrases: [
                "Stoppe Time Tracking",
                "Stoppe \(.applicationName)",
                "Stop \(.applicationName)",
            ],
            shortTitle: "Stoppen",
            systemImageName: "stop.circle"
        )
    }
}
