import Foundation

struct MathProblem: Equatable {
    enum Operation: String { case add = "+", subtract = "−", multiply = "×" }

    let a: Int
    let b: Int
    let operation: Operation

    var answer: Int {
        switch operation {
        case .add: return a + b
        case .subtract: return a - b
        case .multiply: return a * b
        }
    }

    var text: String { "\(a) \(operation.rawValue) \(b)" }
}

struct MathSprint: ChallengeSession {
    enum Difficulty: CaseIterable {
        case easy, medium, hard

        /// Where Settings keeps the choice.
        static let key = "mathDifficulty"

        init(stored: String?) {
            switch stored {
            case "easy": self = .easy
            case "hard": self = .hard
            default: self = .medium
            }
        }
    }

    let kind = ChallengeKind.mathSprint
    let difficulty: Difficulty
    let goal: Int
    private(set) var completed = 0
    private(set) var problem: MathProblem

    init(difficulty: Difficulty = .medium, goal: Int = 5) {
        var random = SystemRandomNumberGenerator()
        self.difficulty = difficulty
        self.goal = goal
        self.problem = Self.problem(difficulty, using: &random)
    }

    /// A right answer counts and moves on. A wrong one leaves the same problem up.
    @discardableResult
    mutating func submit(_ answer: Int) -> Bool {
        guard !isComplete, answer == problem.answer else { return false }
        completed += 1
        if !isComplete {
            var random = SystemRandomNumberGenerator()
            problem = Self.problem(difficulty, using: &random)
        }
        return true
    }

    /// Answers are never negative.
    static func problem(_ difficulty: Difficulty, using random: inout some RandomNumberGenerator) -> MathProblem {
        switch difficulty {
        case .easy:
            return MathProblem(a: .random(in: 2...9, using: &random), b: .random(in: 2...9, using: &random), operation: .add)
        case .medium:
            let a = Int.random(in: 20...99, using: &random)
            let b = Int.random(in: 11...a, using: &random)
            return MathProblem(a: a, b: b, operation: Bool.random(using: &random) ? .add : .subtract)
        case .hard:
            return MathProblem(a: .random(in: 12...29, using: &random), b: .random(in: 3...9, using: &random), operation: .multiply)
        }
    }
}
