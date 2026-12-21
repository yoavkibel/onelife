import Foundation

enum ChallengeKind: String, CaseIterable, Identifiable, Codable {
    case mathSprint, pushups, qrScan
    var id: String { rawValue }
    var title: String {
        switch self {
        case .mathSprint: return "Mental math"
        case .pushups: return "Pushups"
        case .qrScan: return "QR scan"
        }
    }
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
