import Foundation

/// A walk of a set number of steps.
struct StepWalk: ChallengeSession {
    let kind = ChallengeKind.walk
    let goal: Int
    private(set) var completed = 0

    init(goal: Int = 100) { self.goal = goal }

    /// `steps` is the total since the walk began.
    mutating func update(steps: Int) {
        completed = min(goal, max(completed, steps))
    }
}
