import XCTest
@testable import Weeks

final class TodayStatsTests: XCTestCase {
    private var calendar: Calendar {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: "UTC")!
        return calendar
    }

    private let now = Date(timeIntervalSince1970: 1_800_000_000)

    private func sample(_ daysAgo: Int, _ outcome: PauseOutcome, _ app: String = "Instagram") -> PauseSample {
        PauseSample(date: calendar.date(byAdding: .day, value: -daysAgo, to: now)!, appName: app, outcome: outcome)
    }

    func testRecapComparesTheLastSevenDaysWithTheSevenBefore() {
        let recap = PauseRecap([sample(0, .chose), sample(0, .closed), sample(6, .opened), sample(7, .chose),
                                sample(14, .chose)], now: now, calendar: calendar)
        XCTAssertEqual(recap.chose, 2)
        XCTAssertEqual(recap.total, 3)
        XCTAssertEqual(recap.change, 1)
        XCTAssertEqual(recap.days.count, 7)
        XCTAssertEqual(recap.strongest, recap.days.last)
        XCTAssertEqual(recap.hardest, recap.days.first)
    }

    func testRecapWithNothingBeforeHasNoComparison() {
        let recap = PauseRecap([sample(1, .chose)], now: now, calendar: calendar)
        XCTAssertNil(recap.change)
        XCTAssertNil(recap.hardest)
        XCTAssertNil(recap.hardestApp)
    }

    func testHardestAppIsTheOneOpenedMostOnTheHardestDay() {
        let recap = PauseRecap([sample(2, .opened, "TikTok"), sample(2, .opened, "TikTok"),
                                sample(2, .opened), sample(1, .opened)], now: now, calendar: calendar)
        XCTAssertEqual(recap.hardestApp, "TikTok")
    }

    func testTimeText() {
        XCTAssertEqual(TimeBack.text(minutes: 0), "0m")
        XCTAssertEqual(TimeBack.text(minutes: 60), "1h")
        XCTAssertEqual(TimeBack.text(minutes: 72), "1h 12m")
    }

    func testSmallStepPicksTheGoalFurthestBehind() {
        let step = SmallStep.pick([("Friendships", 1, 2), ("Movement", 1, 4)], day: 0)
        XCTAssertEqual(step?.option, "Movement")
        XCTAssertNil(SmallStep.pick([], day: 0))
    }
}
