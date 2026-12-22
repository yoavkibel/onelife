import Foundation

/// A task that is done for a set time, like brushing teeth. The app cannot check that it happened;
/// it only makes you spend the time.
struct TimedTask: ChallengeSession {
    let kind: ChallengeKind
    /// Seconds.
    let goal: Int
    private(set) var completed = 0

    static var brushTeeth: TimedTask { TimedTask(kind: .brushTeeth, goal: 120) }

    var remaining: Int { goal - completed }

    mutating func tick(_ seconds: Int = 1) {
        completed = min(goal, completed + max(0, seconds))
    }
}
