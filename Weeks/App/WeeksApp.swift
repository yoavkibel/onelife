import SwiftUI
import SwiftData

@main
struct WeeksApp: App {
    var body: some Scene {
        WindowGroup {
            RootView()
                .preferredColorScheme(.dark)
        }
        .modelContainer(for: [UserProfile.self, UserSettings.self, ChallengeResult.self])
    }
}
