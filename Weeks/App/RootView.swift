import SwiftUI
import SwiftData

struct RootView: View {
    @Environment(\.modelContext) private var context
    @Query private var profiles: [UserProfile]

    var body: some View {
        ZStack {
            Palette.background.ignoresSafeArea()
            if let profile = profiles.first(where: { $0.onboardingComplete }) {
                HomeView(profile: profile).transition(.opacity)
            } else {
                OnboardingFlow().transition(.opacity)
            }
        }
        .animation(Motion.slow, value: profiles.isEmpty)
        #if DEBUG
        .task {
            // Launch arg `-seedProfile 1` creates a sample profile so Home can be inspected. Debug builds only.
            if UserDefaults.standard.bool(forKey: "seedProfile"), profiles.isEmpty {
                let born = Calendar.current.date(byAdding: .year, value: -20, to: Date()) ?? Date()
                context.insert(UserProfile(birthdate: born, lifespanYears: 90, hours: DailyHours(), wantMore: ["time with friends", "exercise"]))
            }
        }
        #endif
    }
}
