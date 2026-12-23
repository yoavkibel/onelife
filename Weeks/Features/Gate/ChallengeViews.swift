import SwiftUI
import UIKit

extension EnvironmentValues {
    /// True while a challenge is only being tried out, so nothing is recorded or saved.
    @Entry var isTrial = false
}

/// The screen for one challenge. Used by the morning gate and by "Try it now".
struct ChallengeRunner: View {
    let kind: ChallengeKind
    let wakeMinutes: Int
    /// Given the challenge that was on screen, which is math after switching.
    let done: (ChallengeKind) -> Void
    let skip: (ChallengeKind) -> Void
    let close: () -> Void

    @State private var switched = false

    private var current: ChallengeKind { switched ? .mathSprint : kind }

    var body: some View {
        switch current {
        case .mathSprint:
            MathScreen(wakeMinutes: wakeMinutes, done: finish, skip: giveUp)
        case .pushups:
            PushupScreen(done: finish, switchToMath: switchToMath, skip: giveUp)
        case .brushTeeth:
            BrushScreen(done: finish, switchToMath: switchToMath, skip: giveUp)
        case .objectScan:
            ObjectScanScreen(done: finish, switchToMath: switchToMath, skip: giveUp)
        case .walk:
            WalkScreen(done: finish, switchToMath: switchToMath, skip: giveUp, close: close)
        case .daylight:
            DaylightScreen(done: finish, switchToMath: switchToMath, skip: giveUp)
        case .sentence:
            SentenceScreen(done: finish, switchToMath: switchToMath, skip: giveUp, close: close)
        }
    }

    private func finish() { done(current) }
    private func giveUp() { skip(current) }
    private func switchToMath() { switched = true }
}

/// "Skip today", or a way out of a trial.
struct SkipButton: View {
    var color = OL.sub
    let skip: () -> Void
    @Environment(\.isTrial) private var isTrial
    @State private var confirming = false

    var body: some View {
        Button {
            if isTrial { skip() } else { confirming = true }
        } label: {
            Text(isTrial ? "Stop trying" : "Skip today").type(.caption, color)
                .frame(minWidth: 120, minHeight: 44)
                .contentShape(Rectangle())
        }
        .buttonStyle(PressStyle())
        .confirmationDialog("Skip today's challenge?", isPresented: $confirming, titleVisibility: .visible) {
            Button("Skip", action: skip)
        }
    }
}

/// A full-bleed photo or camera, darkened, behind white text. The status bar turns white,
/// which needs a navigation stack around it.
struct DarkScreen<Backdrop: View, Content: View, Footer: View>: View {
    @ViewBuilder var backdrop: Backdrop
    @ViewBuilder var content: Content
    @ViewBuilder var footer: Footer

    var body: some View {
        VStack(spacing: 14) {
            content
            Spacer(minLength: 0)
            footer
        }
        // Takes back the height of the empty navigation bar.
        .padding(.top, -36)
        .background {
            Color.black
                .overlay { backdrop }
                .overlay { Color.black.opacity(0.35) }
                .clipped()
                .ignoresSafeArea()
        }
        .navigationBarTitleDisplayMode(.inline)
        .navigationBarBackButtonHidden()
        .toolbar(.visible, for: .navigationBar)
        .toolbarBackground(Color.clear, for: .navigationBar)
        .toolbarBackground(.visible, for: .navigationBar)
        .toolbarColorScheme(.dark, for: .navigationBar)
    }
}

func backdropPhoto(_ name: String) -> some View {
    Image("Photos/\(name)").resizable().scaledToFill().accessibilityHidden(true)
}

/// The white card at the top of a camera screen.
struct CameraCard: View {
    let title: String
    let detail: String

    var body: some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(title).type(.option)
            Text(detail).type(.caption, OL.muted)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(18)
        .card(radius: 20, shadow: 0)
        .accessibilityElement(children: .combine)
    }
}

/// Close button and "Good morning", on the light challenge screens.
struct MorningHeader: View {
    let close: () -> Void

    var body: some View {
        HStack {
            CloseButton(action: close)
            Spacer()
        }
        .overlay { Text("Good morning").type(.option) }
    }
}

/// Keeps the phone awake while `awake` is true and the view is up.
extension View {
    func keepsAwake(_ awake: Bool = true) -> some View {
        onChange(of: awake, initial: true) { _, on in UIApplication.shared.isIdleTimerDisabled = on }
            .onDisappear { UIApplication.shared.isIdleTimerDisabled = false }
    }
}
