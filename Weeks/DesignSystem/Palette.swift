import SwiftUI

/// All colors in one place. Restyle the app by editing this file.
/// Rule: amber is used ONLY for "time left" and the current week.
enum Palette {
    static let background = Color(red: 0.043, green: 0.043, blue: 0.047)
    static let text = Color(red: 0.949, green: 0.937, blue: 0.914)
    static let textSecondary = text.opacity(0.55)
    static let textTertiary = text.opacity(0.32)
    static let hairline = text.opacity(0.14)
    static let amber = Color(red: 0.910, green: 0.640, blue: 0.235)

    // Grid cell colors
    static let lived = text.opacity(0.36)
    static let remainingOutline = amber.opacity(0.55)

    /// Fill for each way of spending a remaining week. Free time is amber.
    static func fill(for category: LifeCategory) -> Color {
        switch category {
        case .sleep: return text.opacity(0.11)
        case .work: return text.opacity(0.15)
        case .commute: return text.opacity(0.22)
        case .eating: return text.opacity(0.29)
        case .phone: return text.opacity(0.62)
        case .free: return amber
        default: return text.opacity(0.42) // custom categories
        }
    }
}
