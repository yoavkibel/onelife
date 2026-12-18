import SwiftUI

/// Type scale. SF Pro, light weights for numbers.
enum Typography {
    static let hero = Font.system(size: 64, weight: .ultraLight).monospacedDigit()
    static let display = Font.system(size: 44, weight: .light).monospacedDigit()
    static let title = Font.system(size: 28, weight: .light)
    static let headline = Font.system(size: 20, weight: .light)
    static let body = Font.system(size: 17, weight: .regular)
    static let number = Font.system(size: 34, weight: .light).monospacedDigit()
    static let caption = Font.system(size: 13, weight: .regular)
    static let label = Font.system(size: 11, weight: .medium)
}

extension View {
    /// Small uppercase tracked label.
    func labelStyle(color: Color = Palette.textTertiary) -> some View {
        self.font(Typography.label)
            .tracking(1.6)
            .textCase(.uppercase)
            .foregroundStyle(color)
    }
}
