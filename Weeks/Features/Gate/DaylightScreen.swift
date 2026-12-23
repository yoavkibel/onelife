import SwiftUI

/// Point the camera at daylight and hold it there.
struct DaylightScreen: View {
    let done: () -> Void
    let switchToMath: () -> Void
    let skip: () -> Void

    @State private var meter = DaylightMeter()
    @State private var camera = ChallengeCamera()
    @State private var status = PoseCamera.Status.starting

    var body: some View {
        DarkScreen {
            if status == .running {
                CameraPreview(session: camera.session, gravity: .resizeAspectFill)
            } else {
                backdropPhoto("BgSunrise")
            }
        } content: {
            VStack(spacing: 14) {
                CameraCard(title: "Go find the sky", detail: hint)
                Spacer(minLength: 0)
                if status == .running {
                    HStack(spacing: 8) {
                        if meter.isBright { Icon("check", 14, .white) }
                        Text(meter.isBright ? "Bright enough, hold still" : "Not bright enough yet")
                            .type(.caption, .white)
                    }
                    .padding(.horizontal, 16)
                    .padding(.vertical, 9)
                    .softCard(fill: meter.isBright ? OL.green : OL.ink)
                }
                SkipButton(color: .white, skip: skip)
            }
            .padding(.horizontal, 24)
        } footer: {
            ButtonFooter { PrimaryButton("Still dark? Switch to math", action: switchToMath) }
        }
        .keepsAwake(status == .running)
        .task {
            camera.onBrightness = { brightness in
                guard !meter.isComplete else { return }
                meter.update(brightness: brightness, at: Date())
                if meter.isComplete {
                    Haptics.soft()
                    done()
                }
            }
            status = await camera.start(.brightness)
        }
        .onDisappear { camera.stop() }
    }

    private var hint: String {
        switch status {
        case .starting, .running: "Step outside or open a window, then point the camera at it. Nothing is saved."
        case .denied: "Allow camera access in Settings."
        case .unavailable: "No camera available."
        }
    }
}
