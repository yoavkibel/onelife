import SwiftUI
import CoreMotion

/// Walk a hundred steps, counted by the phone.
struct WalkScreen: View {
    private enum Status { case counting, denied, unavailable }

    let done: () -> Void
    let switchToMath: () -> Void
    let skip: () -> Void
    let close: () -> Void

    @State private var walk = StepWalk()
    @State private var status = Status.counting
    @State private var pedometer = CMPedometer()

    var body: some View {
        Screen(photo: "BgMorning", spacing: 18) {
            MorningHeader(close: close)
            Text("Walk it off").type(.title)
            Text(hint).type(.body, OL.sub)
            Ring(progress: Double(walk.completed) / Double(walk.goal), diameter: 260) {
                VStack(spacing: 2) {
                    Text("\(walk.completed)").type(.hero)
                    Text("of \(walk.goal) steps").type(.caption, OL.sub)
                }
                .accessibilityElement(children: .combine)
            }
            .padding(.top, 30)
            .frame(maxWidth: .infinity)
        } footer: {
            ButtonFooter {
                PrimaryButton("Switch to math", action: switchToMath)
                SkipButton(skip: skip)
            }
        }
        .keepsAwake(status == .counting)
        .onAppear(perform: start)
        .onDisappear { pedometer.stopUpdates() }
    }

    private var hint: String {
        switch status {
        case .counting: "\(walk.goal) steps and your day starts. Keep this screen open."
        case .denied: "Allow Motion & Fitness for this app in Settings, or switch to math."
        case .unavailable: "This device can’t count steps. Switch to math."
        }
    }

    private func start() {
        guard CMPedometer.isStepCountingAvailable() else {
            status = .unavailable
            return
        }
        switch CMPedometer.authorizationStatus() {
        case .denied, .restricted:
            status = .denied
            return
        default: break
        }
        // The handler runs on a background queue.
        pedometer.startUpdates(from: Date()) { @Sendable data, error in
            let steps = data?.numberOfSteps.intValue
            let failed = error != nil
            Task { @MainActor in
                if failed { status = .denied }
                if let steps { count(steps) }
            }
        }
    }

    private func count(_ steps: Int) {
        guard !walk.isComplete else { return }
        walk.update(steps: steps)
        if walk.isComplete {
            pedometer.stopUpdates()
            Haptics.soft()
            done()
        }
    }
}
