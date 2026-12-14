import AppIntents
import Foundation

// Shared in-process store — no App Groups needed since intents run in the main app process.
actor PendingIntentStore {
    static let shared = PendingIntentStore()
    private(set) var pendingAction: String?

    func set(_ action: String) { pendingAction = action }
    func clear() { pendingAction = nil }
}

struct StartTimerIntent: AppIntent {
    static var title: LocalizedStringResource = "Time Tracking starten"
    static var description = IntentDescription("Öffnet Time Tracking zum Starten einer Zeitmessung.")

    static var openAppWhenRun: Bool = true

    func perform() async throws -> some IntentResult & ProvidesDialog {
        await PendingIntentStore.shared.set("start")
        return .result(dialog: "Time Tracking wird geöffnet.")
    }
}

struct StopTimerIntent: AppIntent {
    static var title: LocalizedStringResource = "Time Tracking stoppen"
    static var description = IntentDescription("Stoppt die laufende Zeitmessung in Time Tracking.")

    static var openAppWhenRun: Bool = true

    func perform() async throws -> some IntentResult & ProvidesDialog {
        await PendingIntentStore.shared.set("stop")
        return .result(dialog: "Zeitmessung wird gestoppt.")
    }
}

struct TimeTrackingShortcuts: AppShortcutsProvider {
    static var appShortcuts: [AppShortcut] {
        AppShortcut(
            intent: StartTimerIntent(),
            phrases: [
                "Öffne \(.applicationName)",
                "Starte \(.applicationName)",
                "Start \(.applicationName)",
            ],
            shortTitle: "Starten",
            systemImageName: "play.circle"
        )
        AppShortcut(
            intent: StopTimerIntent(),
            phrases: [
                "Stoppe \(.applicationName)",
                "Stop \(.applicationName)",
                "Zeitmessung stoppen in \(.applicationName)",
            ],
            shortTitle: "Stoppen",
            systemImageName: "stop.circle"
        )
    }
}
