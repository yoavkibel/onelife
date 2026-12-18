import SwiftUI

struct PrimaryButton: View {
    let title: String
    var isEnabled = true
    let action: () -> Void

    var body: some View {
        Button {
            Haptics.soft()
            action()
        } label: {
            Text(title)
                .font(Typography.body)
                .foregroundStyle(Palette.background)
                .frame(maxWidth: .infinity, minHeight: 54)
                .background(Palette.text.opacity(isEnabled ? 1 : 0.3), in: Capsule())
        }
        .disabled(!isEnabled)
    }
}

struct QuietButton: View {
    let title: String
    let action: () -> Void
    var body: some View {
        Button(action: action) {
            Text(title)
                .font(Typography.body)
                .foregroundStyle(Palette.textSecondary)
                .frame(minHeight: 44)
        }
    }
}

/// Circular -/+ control with a 44pt hit area.
struct StepButton: View {
    let systemName: String
    var isEnabled = true
    let action: () -> Void
    var body: some View {
        Button {
            Haptics.soft()
            action()
        } label: {
            Image(systemName: systemName)
                .font(.system(size: 14, weight: .light))
                .foregroundStyle(Palette.text.opacity(isEnabled ? 0.9 : 0.25))
                .frame(width: 36, height: 36)
                .overlay(Circle().stroke(Palette.hairline, lineWidth: 1))
                .frame(width: 44, height: 44)
                .contentShape(Rectangle())
        }
        .disabled(!isEnabled)
    }
}

struct BackButton: View {
    let action: () -> Void
    var body: some View {
        Button(action: action) {
            Image(systemName: "chevron.left")
                .font(.system(size: 16, weight: .light))
                .foregroundStyle(Palette.textSecondary)
                .frame(width: 44, height: 44)
                .contentShape(Rectangle())
        }
        .accessibilityLabel("Back")
    }
}

/// Wraps children onto multiple lines (used for chips).
struct FlowLayout: Layout {
    var spacing: CGFloat = 10

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        let maxWidth = proposal.width ?? .infinity
        var x: CGFloat = 0, y: CGFloat = 0, rowHeight: CGFloat = 0, width: CGFloat = 0
        for sub in subviews {
            let size = sub.sizeThatFits(.unspecified)
            if x + size.width > maxWidth && x > 0 {
                x = 0; y += rowHeight + spacing; rowHeight = 0
            }
            x += size.width + spacing
            rowHeight = max(rowHeight, size.height)
            width = max(width, x - spacing)
        }
        return CGSize(width: width, height: y + rowHeight)
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        var x = bounds.minX, y = bounds.minY, rowHeight: CGFloat = 0
        for sub in subviews {
            let size = sub.sizeThatFits(.unspecified)
            if x + size.width > bounds.maxX && x > bounds.minX {
                x = bounds.minX; y += rowHeight + spacing; rowHeight = 0
            }
            sub.place(at: CGPoint(x: x, y: y), proposal: ProposedViewSize(size))
            x += size.width + spacing
            rowHeight = max(rowHeight, size.height)
        }
    }
}

extension Int {
    /// 1043 -> "1,043"
    var grouped: String { self.formatted(.number.grouping(.automatic)) }
}
