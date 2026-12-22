import SwiftUI

struct TimedChallengeView: View {
    @State var task: TimedTask
    let onDone: () -> Void
    @Environment(\.scenePhase) private var scenePhase
    @State private var running = false

    private let clock = Timer.publish(every: 1, on: .main, in: .common).autoconnect()

    var body: some View {
        VStack(spacing: Spacing.l) {
            Spacer()
            Text("Go brush your teeth.")
                .font(Typography.headline)
                .foregroundStyle(Palette.textSecondary)
            Text(Duration.seconds(task.remaining).formatted(.time(pattern: .minuteSecond)))
                .font(Typography.hero)
                .foregroundStyle(Palette.amber)
            Spacer()
            PrimaryButton(title: running ? "Keep going" : "Start", isEnabled: !running) { running = true }
        }
        .onReceive(clock) { _ in
            // The clock only runs while the app is on screen.
            guard running, scenePhase == .active, !task.isComplete else { return }
            task.tick()
            if task.isComplete { onDone() }
        }
        .onChange(of: running) { _, on in UIApplication.shared.isIdleTimerDisabled = on }
        .onDisappear { UIApplication.shared.isIdleTimerDisabled = false }
    }
}
