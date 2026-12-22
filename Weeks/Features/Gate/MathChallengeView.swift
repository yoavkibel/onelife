import SwiftUI

struct MathChallengeView: View {
    let onDone: () -> Void
    @State private var sprint = MathSprint()
    @State private var answer = ""
    @FocusState private var focused: Bool

    var body: some View {
        VStack(spacing: Spacing.l) {
            Spacer()
            Text("\(sprint.completed) of \(sprint.goal)").labelStyle()
            Text(sprint.problem.text)
                .font(Typography.hero)
                .foregroundStyle(Palette.text)
            TextField("Answer", text: $answer)
                .keyboardType(.numberPad)
                .focused($focused)
                .multilineTextAlignment(.center)
                .font(Typography.number)
                .foregroundStyle(Palette.amber)
            Spacer()
            PrimaryButton(title: "Check", isEnabled: !answer.isEmpty) {
                if let value = Int(answer), sprint.submit(value), sprint.isComplete { onDone() }
                answer = ""
            }
        }
        .onAppear { focused = true }
    }
}
