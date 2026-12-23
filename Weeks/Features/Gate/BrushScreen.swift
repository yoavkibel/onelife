import SwiftUI

/// Brush in front of the camera for two minutes. Figma has no screen for this.
struct BrushScreen: View {
    let done: () -> Void
    let switchToMath: () -> Void
    let skip: () -> Void

    @State private var detector = BrushDetector(electric: UserDefaults.standard.bool(forKey: BrushDetector.electricKey))
    @State private var camera = PoseCamera()
    @State private var status = PoseCamera.Status.starting

    var body: some View {
        DarkScreen {
            if status == .running {
                CameraPreview(session: camera.session, gravity: .resizeAspectFill)
            } else {
                backdropPhoto("BgMorning")
            }
        } content: {
            VStack(spacing: 14) {
                CameraCard(title: "Brush your teeth", detail: hint)
                Spacer(minLength: 0)
                Ring(progress: Double(detector.completed) / Double(detector.goal),
                     track: .white.opacity(0.35), diameter: 180) {
                    Text(Duration.seconds(detector.goal - detector.completed).formatted(.time(pattern: .minuteSecond)))
                        .type(.title, .white)
                }
                #if DEBUG
                // For tuning the limits in `BrushDetector`.
                if let distance = detector.mouthDistance {
                    Text(String(format: "%.2f near · %.3f moved", distance, detector.movement)).type(.caption, .white)
                }
                #endif
                SkipButton(color: .white, skip: skip)
            }
            .padding(.horizontal, 24)
        } footer: {
            ButtonFooter { PrimaryButton("Can’t today? Switch to math", action: switchToMath) }
        }
        .keepsAwake(status == .running)
        .task {
            camera.onJoints = { joints in
                guard !detector.isComplete else { return }
                detector.update(BrushDetector.reading(from: joints), at: Date())
                if detector.isComplete {
                    Haptics.soft()
                    done()
                }
            }
            status = await camera.start()
        }
        .onDisappear { camera.stop() }
    }

    private var hint: String {
        switch status {
        case .starting, .running:
            if detector.isBrushing { return "Keep brushing." }
            return detector.isNearMouth
                ? "Keep the brush moving."
                : "Stand the phone by the sink with your head and shoulders in view."
        case .denied: return "Allow camera access in Settings."
        case .unavailable: return "No camera available."
        }
    }
}

/// An electric brush barely moves the hand, so movement is not asked of it.
struct BrushPicker: View {
    @Binding var electric: Bool

    var body: some View {
        Segments(options: [(false, "Manual brush"), (true, "Electric brush")], selection: $electric)
    }
}
