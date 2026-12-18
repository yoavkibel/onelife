import SwiftUI

enum Spacing {
    static let xs: CGFloat = 4
    static let s: CGFloat = 8
    static let m: CGFloat = 16
    static let l: CGFloat = 24
    static let xl: CGFloat = 40
    static let xxl: CGFloat = 64
}

enum Motion {
    static let fade = Animation.easeOut(duration: 0.5)
    static let slow = Animation.easeInOut(duration: 0.7)
    static let grid = Animation.easeOut(duration: 3.0)
    static let reveal = Animation.easeInOut(duration: 4.0)
}

enum Haptics {
    static func soft() {
        UIImpactFeedbackGenerator(style: .soft).impactOccurred()
    }
    static func settle() {
        UIImpactFeedbackGenerator(style: .rigid).impactOccurred(intensity: 0.4)
    }
}
