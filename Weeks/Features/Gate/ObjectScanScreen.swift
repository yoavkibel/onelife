import SwiftUI
import Vision

/// Point the camera at the object picked earlier.
struct ObjectScanScreen: View {
    let done: () -> Void
    let switchToMath: () -> Void
    let skip: () -> Void

    @State private var camera = ChallengeCamera()
    @State private var status = PoseCamera.Status.starting
    @State private var scan = ObjectScan()
    @State private var distance: Float?
    private let object = RegisteredObject.load()

    var body: some View {
        DarkScreen {
            if status == .running {
                CameraPreview(session: camera.session, gravity: .resizeAspectFill)
            } else {
                backdropPhoto("BgQR")
            }
        } content: {
            VStack(spacing: 14) {
                CameraCard(title: title, detail: hint)
                Spacer(minLength: 0)
                if object != nil { ScanFrame() }
                Spacer(minLength: 0)
                #if DEBUG
                // For tuning the limits in `ObjectMatch`.
                if let distance, let object {
                    Text(String(format: "%.2f / %.2f", distance, object.threshold)).type(.caption, .white)
                }
                #endif
                SkipButton(color: .white, skip: skip)
            }
            .padding(.horizontal, 24)
        } footer: {
            ButtonFooter { PrimaryButton("Can’t scan? Switch to math", action: switchToMath) }
        }
        .keepsAwake(status == .running)
        .task {
            guard let object else { return }
            let references = object.observations
            camera.onPrint = { print in
                guard !scan.isComplete, let nearest = references.compactMap(print.distance).min() else { return }
                distance = nearest
                scan.update(distance: nearest, threshold: object.threshold)
                if scan.isComplete {
                    Haptics.soft()
                    done()
                }
            }
            status = await camera.start(.object)
        }
        .onDisappear { camera.stop() }
    }

    private var title: String {
        object.map { "Find your \($0.name.lowercased())" } ?? "No object yet"
    }

    private var hint: String {
        guard object != nil else { return "Nothing is set up to scan. Switch to math for today." }
        switch status {
        case .starting, .running:
            return scan.completed > 0 ? "That looks right. Hold still." : "Point the camera at it, as you did at setup."
        case .denied: return "Allow camera access in Settings."
        case .unavailable: return "No camera available."
        }
    }
}

/// Name an object, photograph it a few times, then the room, so the two can be told apart.
struct ObjectSetupView: View {
    var cancelTitle = "Cancel"
    let saved: () -> Void

    @Environment(\.dismiss) private var dismiss
    @State private var name = ""
    @State private var named = false
    @State private var camera = ChallengeCamera()
    @State private var status = PoseCamera.Status.starting
    /// The newest frame's print. Cleared after each shot, so two shots never share a frame.
    @State private var latest: VNFeaturePrintObservation?
    @State private var setup = ObjectSetup()
    @State private var message: String?
    @State private var failed = false
    @State private var finished = false

    private static let suggestions = ["Faucet", "Toilet", "Coffee maker", "Kettle", "Toothbrush", "Pencil"]

    var body: some View {
        if named { shooting } else { naming }
    }

    private var trimmed: String { name.trimmingCharacters(in: .whitespaces) }

    private var naming: some View {
        Screen(photo: "BgMorning", spacing: 16) {
            Text("What will you find?").type(.title).minimumScaleFactor(0.8).lineLimit(1)
            Text("Pick something that stays put, away from your bed.").type(.body, OL.sub)
            Chips(options: Self.suggestions, selection: Binding(
                get: { [name] },
                set: { name = $0.subtracting([name]).first ?? "" }
            ))
            TextField("Or name your own", text: $name)
                .type(.option)
                .padding(18)
                .softCard()
                .accessibilityLabel("Object name")
        } footer: {
            ButtonFooter {
                PrimaryButton("Next", fill: trimmed.isEmpty ? OL.line : OL.ink,
                              color: trimmed.isEmpty ? OL.muted : .white) { named = true }
                    .disabled(trimmed.isEmpty)
                Button { dismiss() } label: { Text(cancelTitle).type(.caption, OL.sub).padding(.vertical, 8) }
                    .buttonStyle(PressStyle())
            }
        }
        .toolbar(.hidden, for: .navigationBar)
    }

    private var shooting: some View {
        DarkScreen {
            if status == .running {
                CameraPreview(session: camera.session, gravity: .resizeAspectFill)
            } else {
                backdropPhoto("BgQR")
            }
        } content: {
            VStack(spacing: 14) {
                CameraCard(title: title, detail: hint)
                Spacer(minLength: 0)
                if !finished && !failed { ScanFrame() }
                Spacer(minLength: 0)
            }
            .padding(.horizontal, 24)
        } footer: {
            ButtonFooter {
                PrimaryButton(button, action: act)
                    .disabled(!finished && !failed && status != .running)
                    .opacity(!finished && !failed && status != .running ? 0.4 : 1)
                // A bad first shot would turn down every good one after it.
                if message != nil && !failed && !finished {
                    Button(action: restart) { Text("Start again").type(.caption, .white).padding(.vertical, 8) }
                        .buttonStyle(PressStyle())
                }
                if !finished {
                    Button { dismiss() } label: { Text(cancelTitle).type(.caption, .white).padding(.vertical, 8) }
                        .buttonStyle(PressStyle())
                }
            }
        }
        .keepsAwake(status == .running)
        .task {
            camera.onPrint = { latest = $0 }
            status = await camera.start(.object)
        }
        .onDisappear { camera.stop() }
    }

    private var title: String {
        if finished { return "\(trimmed) saved" }
        if failed { return "Too hard to tell apart" }
        return setup.needsRoomShot ? "Now the room" : "Fill the frame"
    }

    private var hint: String {
        if finished { return "Find it each morning. No photos are kept." }
        if failed { return "Move closer to it, or pick something else." }
        switch status {
        case .denied: return "Allow camera access in Settings."
        case .unavailable: return "No camera available."
        case .starting, .running: break
        }
        if let message { return message }
        return setup.needsRoomShot
            ? "Point the camera away from it, at the rest of the room."
            : "Move a little between shots."
    }

    private var button: String {
        if finished { return "Done" }
        if failed { return "Start again" }
        if setup.needsRoomShot { return "Take the room shot" }
        return "Take shot \(setup.references.count + 1) of \(ObjectMatch.shots)"
    }

    private func restart() {
        setup = ObjectSetup()
        failed = false
        message = nil
        latest = nil
    }

    private func act() {
        if finished {
            saved()
            dismiss()
        } else if failed {
            restart()
        } else if let print = latest {
            latest = nil
            if setup.needsRoomShot {
                if let object = setup.finish(name: trimmed, room: print) {
                    object.save()
                    finished = true
                    camera.stop()
                } else {
                    failed = true
                }
            } else {
                message = setup.add(print) ? nil : "That looks different. Stay on the same thing."
            }
            Haptics.soft()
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
