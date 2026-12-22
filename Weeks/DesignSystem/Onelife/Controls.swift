import SwiftUI

/// The 50x30 switch drawn in Figma.
struct SwitchStyle: ToggleStyle {
    func makeBody(configuration: Configuration) -> some View {
        Button { configuration.isOn.toggle() } label: {
            HStack(spacing: 12) {
                configuration.label
                Capsule()
                    .fill(configuration.isOn ? OL.green : OL.line)
                    .frame(width: 50, height: 30)
                    .overlay(alignment: configuration.isOn ? .trailing : .leading) {
                        Circle().fill(.white).frame(width: 24, height: 24).padding(3)
                    }
                    .animation(.snappy, value: configuration.isOn)
            }
        }
        .buttonStyle(PressStyle())
        .accessibilityAddTraits(.isToggle)
        .accessibilityValue(configuration.isOn ? "On" : "Off")
    }
}

/// A thin track with a round white knob.
struct OLSlider: View {
    @Binding var value: Double
    let range: ClosedRange<Double>
    var step: Double = 1
    var color: Color = OL.ink
    var trackHeight: CGFloat = 6
    var knob: CGFloat = 22
    var knobBorder: Color = .clear
    let label: String

    var body: some View {
        GeometryReader { proxy in
            let travel = proxy.size.width - knob
            let fraction = CGFloat((value - range.lowerBound) / (range.upperBound - range.lowerBound))
            let x = travel * min(1, max(0, fraction))
            ZStack(alignment: .leading) {
                Capsule().fill(OL.line).frame(height: trackHeight)
                Capsule().fill(color).frame(width: x + knob / 2, height: trackHeight)
                Circle()
                    .fill(.white)
                    .strokeBorder(knobBorder, lineWidth: 3)
                    .shadow(color: .black.opacity(0.15), radius: 4, y: 2)
                    .frame(width: knob, height: knob)
                    .offset(x: x)
            }
            .frame(maxHeight: .infinity)
            .contentShape(Rectangle())
            .gesture(DragGesture(minimumDistance: 0).onChanged { drag in
                let raw = Double((drag.location.x - knob / 2) / max(1, travel))
                let span = range.upperBound - range.lowerBound
                let stepped = (min(1, max(0, raw)) * span / step).rounded() * step
                value = range.lowerBound + stepped
            })
        }
        .frame(height: knob)
        .accessibilityElement()
        .accessibilityLabel(label)
        .accessibilityValue(value.formatted())
        .accessibilityAdjustableAction { direction in
            let delta = direction == .increment ? step : -step
            value = min(range.upperBound, max(range.lowerBound, value + delta))
        }
    }
}

/// Grey capsule holding two or three choices, the selected one white.
struct Segments<Value: Hashable>: View {
    let options: [(Value, String)]
    @Binding var selection: Value
    var height: CGFloat = 35

    var body: some View {
        HStack(spacing: 0) {
            ForEach(options, id: \.0) { value, title in
                let selected = selection == value
                Button { selection = value } label: {
                    Text(title).type(.caption, selected ? OL.ink : OL.muted)
                        .frame(maxWidth: .infinity)
                        .frame(height: height)
                        .softCard(radius: 11, fill: selected ? .white : .clear)
                }
                .buttonStyle(PressStyle())
                .accessibilityAddTraits(selected ? .isSelected : [])
            }
        }
        .padding(4)
        .softCard(radius: 14)
    }
}

/// Back button, centered title and the blank circle Figma keeps on the right.
struct TitleBar: View {
    let title: String
    var icon = "left"
    var trailing = true
    var back: () -> Void

    var body: some View {
        HStack {
            CloseButton(icon: icon, action: back)
            Spacer()
            if trailing { Circle().fill(.white).frame(width: 36, height: 36) } else { Color.clear.frame(width: 36, height: 36) }
        }
        .overlay { Text(title).type(.option) }
    }
}
