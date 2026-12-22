import SwiftUI

/// Scan the code registered earlier.
struct ScanScreen: View {
    let done: () -> Void
    let switchToMath: () -> Void
    let skip: () -> Void

    @State private var camera = ChallengeCamera()
    @State private var status = PoseCamera.Status.starting
    @State private var wrongCode = false
    @State private var found = false
    private let registered = ScanCode.isRegistered()

    var body: some View {
        DarkScreen {
            if status == .running {
                CameraPreview(session: camera.session, gravity: .resizeAspectFill)
            } else {
                backdropPhoto("BgQR")
            }
        } content: {
            VStack(spacing: 14) {
                CameraCard(title: registered ? "Walk to your code" : "No code yet", detail: hint)
                Spacer(minLength: 0)
                if registered { ScanFrame() }
                Spacer(minLength: 0)
                SkipButton(color: .white, skip: skip)
            }
            .padding(.horizontal, 24)
        } footer: {
            ButtonFooter { PrimaryButton("Can’t scan? Switch to math", action: switchToMath) }
        }
        .keepsAwake(status == .running)
        .task {
            guard registered else { return }
            camera.onCode = { code in
                guard !found else { return }
                guard ScanCode.matches(code) else {
                    wrongCode = true
                    return
                }
                found = true
                Haptics.soft()
                done()
            }
            status = await camera.start(.code)
        }
        .onDisappear { camera.stop() }
    }

    private var hint: String {
        guard registered else { return "No code registered yet. Switch to math for today." }
        switch status {
        case .starting, .running:
            return wrongCode ? "That’s a different code." : "Point the camera at the one you registered."
        case .denied: return "Allow camera access in Settings."
        case .unavailable: return "No camera available."
        }
    }
}

/// The first code seen becomes the one to scan in the mornings.
struct RegisterCodeView: View {
    let registered: () -> Void

    @Environment(\.dismiss) private var dismiss
    @State private var camera = ChallengeCamera()
    @State private var status = PoseCamera.Status.starting
    @State private var saved = false

    var body: some View {
        DarkScreen {
            if status == .running {
                CameraPreview(session: camera.session, gravity: .resizeAspectFill)
            } else {
                backdropPhoto("BgQR")
            }
        } content: {
            VStack(spacing: 14) {
                CameraCard(title: saved ? "Code saved" : "Scan your code", detail: hint)
                Spacer(minLength: 0)
                ScanFrame()
                Spacer(minLength: 0)
            }
            .padding(.horizontal, 24)
        } footer: {
            ButtonFooter {
                PrimaryButton(saved ? "Done" : "Cancel") {
                    if saved { registered() }
                    dismiss()
                }
            }
        }
        .task {
            camera.onCode = { code in
                guard !saved else { return }
                ScanCode.register(code)
                saved = true
                Haptics.soft()
                camera.stop()
            }
            status = await camera.start(.code)
        }
        .onDisappear { camera.stop() }
    }

    private var hint: String {
        if saved { return "Scan this same code each morning." }
        switch status {
        case .starting, .running: return "Any QR code that stays put, away from your bed."
        case .denied: return "Allow camera access in Settings."
        case .unavailable: return "No camera available."
        }
    }
}

/// The four corners drawn in Figma.
private struct ScanFrame: View {
    var body: some View {
        Corners()
            .stroke(.white, style: StrokeStyle(lineWidth: 5, lineCap: .round, lineJoin: .round))
            .frame(width: 215, height: 215)
            .accessibilityHidden(true)
    }

    private struct Corners: Shape {
        func path(in rect: CGRect) -> Path {
            let length: CGFloat = 40
            var path = Path()
            for (x, dx) in [(rect.minX, length), (rect.maxX, -length)] {
                for (y, dy) in [(rect.minY, length), (rect.maxY, -length)] {
                    path.move(to: CGPoint(x: x, y: y + dy))
                    path.addLine(to: CGPoint(x: x, y: y))
                    path.addLine(to: CGPoint(x: x + dx, y: y))
                }
            }
            return path
        }
    }
}
