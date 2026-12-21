import SwiftUI

/// One row per editable category, with -/+ half-hour steps. Used by onboarding and settings.
struct HourRows: View {
    @Binding var hours: DailyHours

    var body: some View {
        ForEach(LifeCategory.editable) { category in
            let value = hours.hours(for: category)
            HStack {
                Text(category.label)
                    .font(Typography.body)
                    .foregroundStyle(Palette.text)
                Spacer()
                StepButton(systemName: "minus", isEnabled: value > 0) { hours.adjust(category, by: -0.5) }
                    .accessibilityLabel("Less \(category.label)")
                Text(value.hoursText)
                    .font(Typography.number)
                    .foregroundStyle(Palette.text)
                    .frame(minWidth: 56)
                StepButton(systemName: "plus", isEnabled: hours.freePerDay > 0) { hours.adjust(category, by: 0.5) }
                    .accessibilityLabel("More \(category.label)")
            }
        }
    }
}

/// The "more of" chips.
struct WantMoreChips: View {
    static let options = ["time with friends", "exercise", "reading", "building something", "family"]

    @Binding var selection: Set<String>

    var body: some View {
        FlowLayout(spacing: 10) {
            ForEach(Self.options, id: \.self) { option in
                let on = selection.contains(option)
                Button {
                    Haptics.soft()
                    withAnimation(Motion.fade) { _ = selection.formSymmetricDifference([option]) }
                } label: {
                    Text(option)
                        .font(Typography.body)
                        .foregroundStyle(on ? Palette.background : Palette.text)
                        .padding(.horizontal, 18)
                        .frame(minHeight: 44)
                        .background(on ? Palette.text : .clear, in: Capsule())
                        .overlay(Capsule().stroke(Palette.hairline, lineWidth: on ? 0 : 1))
                }
                .accessibilityAddTraits(on ? .isSelected : [])
            }
        }
    }
}

extension Double {
    /// 1.5 -> "1.5", 8.0 -> "8"
    var hoursText: String { formatted(.number.precision(.fractionLength(0...1))) }
}
