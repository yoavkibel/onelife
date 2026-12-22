import SwiftUI
import UIKit

/// Tokens from the `Onelife v3` variables in Figma.
enum OL {
    static let ink = Color(hex: 0x111412)
    static let sub = Color(hex: 0x383D3B)
    static let muted = Color(hex: 0x757B77)
    static let green = Color(hex: 0x2C7A4B)
    static let greenTint = Color(hex: 0xEEF5F0)
    static let coral = Color(hex: 0xC2735C)
    static let sun = Color(hex: 0xC8A566)
    static let card = Color(hex: 0xF6F7F6)
    static let line = Color(hex: 0xE7E9E7)
}

extension Color {
    init(hex: UInt32) {
        self.init(.sRGB, red: Double((hex >> 16) & 0xFF) / 255, green: Double((hex >> 8) & 0xFF) / 255,
                  blue: Double(hex & 0xFF) / 255)
    }
}

/// A Figma text style: fixed size, line height and tracking in percent of the size.
struct TextStyle {
    let size: CGFloat
    let weight: Font.Weight
    let lineHeight: CGFloat
    var tracking: CGFloat = 0

    static let hero = TextStyle(size: 72, weight: .bold, lineHeight: 76, tracking: -2)
    static let title = TextStyle(size: 30, weight: .bold, lineHeight: 36, tracking: -1.5)
    static let h2 = TextStyle(size: 22, weight: .bold, lineHeight: 28, tracking: -1)
    static let option = TextStyle(size: 17, weight: .semibold, lineHeight: 22)
    static let body = TextStyle(size: 15, weight: .regular, lineHeight: 21)
    static let caption = TextStyle(size: 13, weight: .medium, lineHeight: 17)
    static let small = TextStyle(size: 11, weight: .regular, lineHeight: 14)

    fileprivate var uiWeight: UIFont.Weight {
        switch weight {
        case .bold: .bold
        case .semibold: .semibold
        case .medium: .medium
        default: .regular
        }
    }
}

private struct TextStyleModifier: ViewModifier {
    let style: TextStyle

    func body(content: Content) -> some View {
        // SwiftUI has no line height, so split the difference from the font's own between lines and edges.
        let extra = style.lineHeight - UIFont.systemFont(ofSize: style.size, weight: style.uiWeight).lineHeight
        content
            .font(.system(size: style.size, weight: style.weight))
            .tracking(style.size * style.tracking / 100)
            .lineSpacing(extra)
            .padding(.vertical, extra / 2)
    }
}

extension View {
    func type(_ style: TextStyle, _ color: Color = OL.ink) -> some View {
        modifier(TextStyleModifier(style: style)).foregroundStyle(color)
    }
}
