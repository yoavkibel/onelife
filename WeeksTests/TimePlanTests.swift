import XCTest
@testable import Weeks

final class TimePlanTests: XCTestCase {
    private let day = DailyHours(sleep: 8, work: 8, commute: 1, eating: 1, phone: 4)

    func testSingleStagePlanMatchesSimpleSplit() {
        let snapshot = LifeSnapshot(lifespanYears: 90, weeksLived: 1042)
        XCTAssertEqual(TimeAllocation.segments(plan: TimePlan(base: WeekPlan(weekday: day)), snapshot: snapshot),
                       TimeAllocation.segments(hours: day, futureWeeks: snapshot.weeksLeft))
    }

    func testWeekendIsAveragedFiveToTwo() {
        var weekend = day
        weekend.set(.work, to: 1)
        let average = WeekPlan(weekday: day, weekend: weekend).average
        XCTAssertEqual(average.hours(for: .work), 6, accuracy: 1e-9)
        XCTAssertEqual(average.hours(for: .sleep), 8, accuracy: 1e-9)
    }

    func testRetirementAddsFreeWeeksAndStillSums() {
        let snapshot = LifeSnapshot(lifespanYears: 90, weeksLived: 1042)
        let working = TimePlan(base: WeekPlan(weekday: day))
        var retiring = working
        retiring.retirementAge = 65
        let before = TimeAllocation.segments(plan: working, snapshot: snapshot)
        let after = TimeAllocation.segments(plan: retiring, snapshot: snapshot)
        XCTAssertGreaterThan(after.freeWeeks, before.freeWeeks)
        XCTAssertEqual(after.map(\.weeks).reduce(0, +), snapshot.weeksLeft)
        // 25 retired years, each freeing 9 of 24 hours.
        XCTAssertEqual(Double(after.freeWeeks - before.freeWeeks), 25 * 52 * 9 / 24.0, accuracy: 1)
    }

    func testLatestStartedStageApplies() {
        var later = day
        later.set(.work, to: 4)
        let plan = TimePlan(base: WeekPlan(weekday: day),
                            stages: [LifeStage(startAge: 30, week: WeekPlan(weekday: later))])
        XCTAssertEqual(plan.week(atAge: 29).weekday.hours(for: .work), 8)
        XCTAssertEqual(plan.week(atAge: 30).weekday.hours(for: .work), 4)
    }

    func testAdjustStopsAtTwentyFourHours() {
        var hours = day // 22h
        hours.adjust(.sleep, by: 5)
        XCTAssertEqual(hours.total, 24)
        hours.adjust(.phone, by: -10)
        XCTAssertEqual(hours.hours(for: .phone), 0)
    }
}
