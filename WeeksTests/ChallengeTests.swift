import XCTest
@testable import Weeks

private let utc: Calendar = {
    var c = Calendar(identifier: .gregorian)
    c.timeZone = TimeZone(identifier: "UTC")!
    return c
}()

private func date(_ y: Int, _ m: Int, _ d: Int) -> Date {
    utc.date(from: DateComponents(year: y, month: m, day: d, hour: 12))!
}

final class ChallengeTests: XCTestCase {
    func testSprintCountsOnlyRightAnswers() {
        var sprint = MathSprint(difficulty: .easy, goal: 2)
        XCTAssertFalse(sprint.submit(sprint.problem.answer + 1))
        XCTAssertEqual(sprint.completed, 0)
        XCTAssertTrue(sprint.submit(sprint.problem.answer))
        XCTAssertTrue(sprint.submit(sprint.problem.answer))
        XCTAssertTrue(sprint.isComplete)
        XCTAssertFalse(sprint.submit(sprint.problem.answer))
    }

    func testAnswersAreNeverNegative() {
        var random = SystemRandomNumberGenerator()
        for difficulty in MathSprint.Difficulty.allCases {
            for _ in 0..<200 {
                XCTAssertGreaterThanOrEqual(MathSprint.problem(difficulty, using: &random).answer, 0)
            }
        }
    }

    func testStreakForgivesOneMissedDayButNotTwo() {
        let days = [20, 19, 17, 14].map { date(2026, 6, $0) }
        XCTAssertEqual(Streak.current(successes: days, now: date(2026, 6, 20), calendar: utc), 3)
        XCTAssertEqual(Streak.current(successes: days, now: date(2026, 6, 23), calendar: utc), 0)
    }

    func testSameDayCountsOnce() {
        let days = [date(2026, 6, 20), date(2026, 6, 20)]
        XCTAssertEqual(Streak.current(successes: days, now: date(2026, 6, 21), calendar: utc), 1)
    }
}
