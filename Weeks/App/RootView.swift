import SwiftUI
import SwiftData

struct RootView: View {
    @Environment(\.modelContext) private var context
    @Query private var profiles: [UserProfile]
    @Query private var settings: [UserSettings]
    @Query private var results: [ChallengeResult]
    @AppStorage("morningGateEnabled") private var gateEnabled = false
    @AppStorage(Blocklist.storageKey) private var blockedSites = ""
    @AppStorage(Blocklist.enabledKey) private var blockingEnabled = false
    @AppStorage(Blocklist.modeKey) private var blockingMode = Blocklist.Mode.untilChallenge
    @Environment(\.scenePhase) private var scenePhase
    @State private var now = Date()
    @State private var celebrating = false

    private var isLocked: Bool {
        gateEnabled && MorningGate.isLocked(wakeMinutes: settings.first?.wakeMinutes ?? 7 * 60,
                                            attempts: results.map(\.date), now: now)
    }
    private var activeBlocks: [String] {
        Blocklist(stored: blockedSites).active(enabled: blockingEnabled, mode: blockingMode, gateLocked: isLocked)
    }
    private var challenge: ChallengeKind {
        #if DEBUG
        // Launch arg `-challenge pushups` overrides the saved choice. Debug builds only.
        if let raw = UserDefaults.standard.string(forKey: "challenge"), let kind = ChallengeKind(rawValue: raw) {
            return kind
        }
        #endif
        return settings.first?.challenge ?? .mathSprint
    }

    var body: some View {
        ZStack {
            Color.white.ignoresSafeArea()
            if let profile = profiles.first(where: { $0.onboardingComplete }) {
                if isLocked || celebrating {
                    GateView(challenge: challenge, wakeMinutes: settings.first?.wakeMinutes ?? 7 * 60,
                             profile: profile, celebrating: $celebrating)
                        .transition(.opacity)
                } else {
                    AppShell(profile: profile).transition(.opacity)
                }
            } else {
                OnboardingFlow().transition(.opacity)
            }
        }
        .animation(.easeInOut(duration: 0.7), value: profiles.isEmpty)
        .animation(.easeInOut(duration: 0.7), value: isLocked)
        .onChange(of: activeBlocks, initial: true) { _, domains in WebBlocker.apply(domains) }
        .onChange(of: scenePhase) { _, phase in
            // Access may have been granted since the last time.
            if phase == .active { WebBlocker.apply(activeBlocks) }
            if phase == .active {
                now = Date()
                Reminders.refresh(context: context)
            }
        }
        // Locks on time if the app is already open at the wake time.
        .onReceive(Timer.publish(every: 30, on: .main, in: .common).autoconnect()) { now = $0 }
        .task {
            guard UserDefaults.standard.bool(forKey: DataReset.pendingKey) else { return }
            DataReset.deleteModels(in: context)
            try? context.save()
            DataReset.clearDefaults()
            WebBlocker.apply([])
        }
        #if DEBUG
        .task {
            // Launch arg `-seedProfile 1` creates a sample profile so Home can be inspected. Debug builds only.
            if UserDefaults.standard.bool(forKey: "seedProfile"), profiles.isEmpty {
                SampleData.insert(into: context)
            }
        }
        #endif
    }
}
