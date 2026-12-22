import Foundation

enum ChallengeKind: String, CaseIterable, Identifiable, Codable {
    case mathSprint, pushups, brushTeeth, walk, daylight, sentence
    /// Stored under the name of the QR scan it replaced.
    case objectScan = "qrScan"
    var id: String { rawValue }
    var title: String {
        switch self {
        case .mathSprint: return "Mental math"
        case .pushups: return "Pushups"
        case .brushTeeth: return "Brush teeth"
        case .objectScan: return "Object scan"
        case .walk: return "Walk"
        case .daylight: return "Daylight"
        case .sentence: return "One sentence"
        }
    }

    /// The ones that have a screen.
    static let available: [ChallengeKind] = allCases
}

/// The state of one morning challenge. Each kind provides its own way of making progress.
protocol ChallengeSession {
    var kind: ChallengeKind { get }
    var completed: Int { get }
    var goal: Int { get }
}

extension ChallengeSession {
    var isComplete: Bool { completed >= goal }
}
