import SwiftUI
import SwiftData

/// Shown instead of Home until the morning challenge is done.
struct GateView: View {
    let challenge: ChallengeKind
    @Environment(\.modelContext) private var context
    @State private var started = Date()
    @State private var confirmSkip = false

    var body: some View {
        VStack(spacing: Spacing.l) {
            Text("Before the day starts.")
                .font(Typography.title)
                .foregroundStyle(Palette.text)

            switch challenge {
            case .pushups: PushupChallengeView { finish(success: true) }
            case .brushTeeth: TimedChallengeView(task: .brushTeeth) { finish(success: true) }
            case .mathSprint, .qrScan: MathChallengeView { finish(success: true) }
            }

            // There must always be a way out: injuries, no camera, a bad morning.
            QuietButton(title: "Skip today") { confirmSkip = true }
        }
        .padding(Spacing.l)
        .confirmationDialog("Skip today's challenge?", isPresented: $confirmSkip, titleVisibility: .visible) {
            Button("Skip") { finish(success: false) }
        }
    }

    private func finish(success: Bool) {
        Haptics.settle()
        context.insert(ChallengeResult(challenge: challenge, success: success,
                                       durationSeconds: Date().timeIntervalSince(started)))
        try? context.save() // On failure the result stays in the context, so the gate still opens.
    }
}
