import AppIntents
import SwiftData

/// The one way a pause starts from outside the app: the user adds this to a Shortcuts automation
/// that runs when another app is opened. `openAppWhenRun` stays false so that the action can do
/// nothing while an allowance runs, and only brings Onelife forward when there is a pause to show.
struct PauseBeforeAppIntent: AppIntent {
    static var title: LocalizedStringResource = "Pause before an app"
    static var description = IntentDescription("Shows the Onelife pause for an app on your list.")
    static var openAppWhenRun = false

    @available(iOS 26.0, *)
    static var supportedModes: IntentModes { [.background, .foreground(.dynamic)] }

    @Parameter(title: "App", optionsProvider: PausedAppOptions())
    var app: String

    static var parameterSummary: some ParameterSummary {
        Summary("Pause before \(\.$app)")
    }

    @MainActor
    func perform() async throws -> some IntentResult {
        guard PauseApps.shouldInterrupt(app, rules: PausedAppOptions.rules(), allowances: PauseAllowances()) else {
            return .result()
        }
        let name = app
        if #available(iOS 26.0, *) {
            try await continueInForeground(alwaysConfirm: false)
            Self.request(name)
            return .result()
        }
        // Before iOS 26 the system asks for a tap before it opens the app.
        throw needsToContinueInForegroundError("Pause before \(name)?") { Self.request(name) }
    }

    @MainActor
    private static func request(_ name: String) {
        UserDefaults.standard.set(Date().timeIntervalSince1970, forKey: PauseRequest.stampKey)
        UserDefaults.standard.set(name, forKey: PauseRequest.key)
    }
}

/// Deprecated from iOS 26, where `supportedModes` above replaces it.
@available(iOS, introduced: 16.4, deprecated: 26.0)
extension PauseBeforeAppIntent: ForegroundContinuableIntent {}

extension PauseRequest {
    /// Changes with every request, so a pause screen already open starts over.
    static let stampKey = "pauseRequestStamp"
}

struct PausedAppOptions: DynamicOptionsProvider {
    @MainActor private static var container: ModelContainer?

    @MainActor
    static func rules() -> [PauseRule] {
        if container == nil { container = Store.shared ?? (try? Store.container()) }
        let sort = [SortDescriptor(\PauseRule.createdAt)]
        return (try? container?.mainContext.fetch(FetchDescriptor(sortBy: sort))) ?? []
    }

    @MainActor
    func results() async throws -> [String] {
        Self.rules().map(\.name)
    }
}

struct OnelifeShortcuts: AppShortcutsProvider {
    static var appShortcuts: [AppShortcut] {
        AppShortcut(intent: PauseBeforeAppIntent(),
                    phrases: ["Pause before an app with \(.applicationName)"],
                    shortTitle: "Pause before an app",
                    systemImageName: "pause.circle")
    }
}
