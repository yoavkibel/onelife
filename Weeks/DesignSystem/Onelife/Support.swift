import UIKit

extension Int {
    /// 1043 -> "1,043"
    var grouped: String { self.formatted(.number.grouping(.automatic)) }
}

enum Haptics {
    private static var enabled: Bool { UserDefaults.standard.object(forKey: "hapticsEnabled") as? Bool ?? true }

    static func soft() {
        guard enabled else { return }
        UIImpactFeedbackGenerator(style: .soft).impactOccurred()
    }

    static func settle() {
        guard enabled else { return }
        UIImpactFeedbackGenerator(style: .rigid).impactOccurred(intensity: 0.4)
    }
}

/// What a person can say they want more of.
enum WantMore {
    static let options = ["Friendships", "Movement", "Reading", "Building", "Stillness", "Family"]
}
