import XCTest
@testable import Weeks

final class LifeHistoryTests: XCTestCase {
    func testPastAndFutureWeeks() {
        XCTAssertEqual(LifeHistory.weeks(before: 100, count: 12), 88..<100)
        XCTAssertEqual(LifeHistory.weeks(before: 3, count: 12), 0..<3)
        XCTAssertEqual(LifeHistory.weeks(after: 100, count: 12, total: 4680), 101..<113)
        XCTAssertTrue(LifeHistory.weeks(after: 4679, count: 12, total: 4680).isEmpty)
    }

    func testNextOpenWeek() {
        XCTAssertEqual(LifeHistory.nextOpenWeek(after: 10, total: 100, planned: [11, 12]), 13)
        XCTAssertNil(LifeHistory.nextOpenWeek(after: 99, total: 100, planned: []))
    }

    func testChapters() {
        let starts = [10, 30, 60]
        XCTAssertNil(LifeHistory.chapter(forWeek: 9, starts: starts))
        XCTAssertEqual(LifeHistory.chapter(forWeek: 30, starts: starts), 1)
        XCTAssertEqual(LifeHistory.chapter(forWeek: 500, starts: starts), 2)
        XCTAssertEqual(LifeHistory.chapterWeeks(starts: starts, lived: 40), [20, 10, 0])
        XCTAssertEqual(LifeHistory.chapterWeeks(starts: [], lived: 40), [])
    }

    func testDayKeys() {
        let calendar = Calendar(identifier: .gregorian)
        let date = LifeHistory.date(dayKey: 20260307, calendar: calendar)!
        XCTAssertEqual(LifeMath.dayKey(date, calendar: calendar), 20260307)
        let birth = LifeHistory.date(dayKey: 20000101, calendar: calendar)!
        XCTAssertEqual(LifeHistory.startWeek(dayKey: 19990101, birthdate: birth, calendar: calendar), 0)
        XCTAssertEqual(LifeHistory.startWeek(dayKey: 20000115, birthdate: birth, calendar: calendar), 2)
    }

    func testCuttingPhone() {
        let day = DailyHours(phone: 3)
        var plan = TimePlan(base: WeekPlan(weekday: day, weekend: DailyHours(phone: 5)))
        XCTAssertEqual(plan.mostPhoneHours, 5)
        plan = plan.cuttingPhone(by: 4)
        XCTAssertEqual(plan.base.weekday.hours(for: .phone), 0)
        XCTAssertEqual(plan.base.weekend?.hours(for: .phone), 1)

        let snapshot = LifeSnapshot(lifespanYears: 90, weeksLived: 1000)
        let original = TimePlan()
        XCTAssertEqual(original.freeWeeksGained(cuttingPhone: 0, snapshot: snapshot), 0)
        XCTAssertGreaterThan(original.freeWeeksGained(cuttingPhone: 2, snapshot: snapshot),
                             original.freeWeeksGained(cuttingPhone: 1, snapshot: snapshot))
    }
}
