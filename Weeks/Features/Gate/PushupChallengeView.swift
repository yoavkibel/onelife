import SwiftUI
import AVFoundation

struct PushupChallengeView: View {
    let onDone: () -> Void
    @State private var counter = PushupCounter()
    @State private var camera = PoseCamera()
    @State private var status = PoseCamera.Status.starting

    var body: some View {
        VStack(spacing: Spacing.m) {
            Text("Prop the phone on the floor to your side, far enough to see your whole upper body.")
                .font(Typography.caption)
                .foregroundStyle(Palette.textSecondary)
                .multilineTextAlignment(.center)

            switch status {
            case .starting, .running:
                CameraPreview(session: camera.session)
                    .clipShape(RoundedRectangle(cornerRadius: 16))
            case .denied:
                message("Allow camera access in Settings to count pushups.")
            case .unavailable:
                message("No camera available.")
            }

            Text("\(counter.completed) / \(counter.goal)")
                .font(Typography.hero)
                .foregroundStyle(Palette.amber)
        }
        .task {
            camera.onReading = { angle in
                let before = counter.completed
                counter.update(elbowAngle: angle)
                guard counter.completed > before else { return }
                Haptics.soft()
                if counter.isComplete { onDone() }
            }
            status = await camera.start()
            UIApplication.shared.isIdleTimerDisabled = status == .running
        }
        .onDisappear {
            camera.stop()
            UIApplication.shared.isIdleTimerDisabled = false
        }
    }

    private func message(_ text: String) -> some View {
        Text(text)
            .font(Typography.body)
            .foregroundStyle(Palette.text)
            .multilineTextAlignment(.center)
            .frame(maxWidth: .infinity, maxHeight: .infinity)
    }
}
