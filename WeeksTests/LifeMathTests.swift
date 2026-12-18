import XCTest
@testable import Weeks

final class LifeMathTests: XCTestCase {
    private func calendar(_ tz: String = "UTC") -> Calendar {
        var c = Calendar(identifier: .gregorian)
        c.timeZone = TimeZone(identifier: tz)!
        return c
    }

    private func date(_ y: Int, _ m: Int, _ d: Int, _ h: Int = 12, _ min: Int = 0, cal: Calendar) -> Date {
        cal.date(from: DateComponents(year: y, month: m, day: d, hour: h, minute: min))!
    }

    // MARK: current week

    func testBirthDayIsWeekOne() {
        let cal = calendar()
        let d = date(2000, 1, 1, cal: cal)
        XCTAssertEqual(LifeMath.weeksLived(birthdate: d, now: d, calendar: cal), 0)
        XCTAssertEqual(LifeMath.snapshot(birthdate: d, lifespanYears: 90, now: d, calendar: cal).currentWeekNumber, 1)
    }

    func testSixDaysIsStillWeekOneSevenDaysIsWeekTwo() {
        let cal = calendar()
        let b = date(2000, 1, 1, cal: cal)
        XCTAssertEqual(LifeMath.weeksLived(birthdate: b, now: date(2000, 1, 7, cal: cal), calendar: cal), 0)
        XCTAssertEqual(LifeMath.weeksLived(birthdate: b, now: date(2000, 1, 8, cal: cal), calendar: cal), 1)
    }

    func testTimeOfDayIsIgnored() {
        let cal = calendar()
        let b = date(2000, 1, 1, 23, 59, cal: cal)
        let n = date(2000, 1, 8, 0, 1, cal: cal)
        XCTAssertEqual(LifeMath.weeksLived(birthdate: b, now: n, calendar: cal), 1)
    }

    func testWeek1043() {
        let cal = calendar()
        let b = date(2000, 1, 1, cal: cal)
        let n = cal.date(byAdding: .day, value: 1042 * 7 + 3, to: b)!
        let s = LifeMath.snapshot(birthdate: b, lifespanYears: 90, now: n, calendar: cal)
        XCTAssertEqual(s.weeksLived, 1042)
        XCTAssertEqual(s.currentWeekNumber, 1043)
        XCTAssertEqual(s.livedCells, 1042)
    }

    func testLeapDayCountsAsADay() {
        let cal = calendar()
        // 2000 is a leap year: Feb 28 -> Mar 6 is 7 days. 2001 is not: 6 days.
        XCTAssertEqual(LifeMath.weeksLived(birthdate: date(2000, 2, 28, cal: cal), now: date(2000, 3, 6, cal: cal), calendar: cal), 1)
        XCTAssertEqual(LifeMath.weeksLived(birthdate: date(2001, 2, 28, cal: cal), now: date(2001, 3, 6, cal: cal), calendar: cal), 0)
    }

    func testAcrossDaylightSavingChange() {
        let cal = calendar("America/New_York")
        // DST starts 2024-03-10; the 7 calendar days are only 167 hours long.
        let b = date(2024, 3, 5, cal: cal)
        XCTAssertEqual(LifeMath.weeksLived(birthdate: b, now: date(2024, 3, 12, 0, 30, cal: cal), calendar: cal), 1)
    }

    func testFutureBirthdateIsZero() {
        let cal = calendar()
        XCTAssertEqual(LifeMath.weeksLived(birthdate: date(2030, 1, 1, cal: cal), now: date(2020, 1, 1, cal: cal), calendar: cal), 0)
    }

    // MARK: weeks remaining

    func testWeeksRemaining() {
        let s = LifeSnapshot(lifespanYears: 90, weeksLived: 1042)
        XCTAssertEqual(s.totalWeeks, 4680)
        XCTAssertEqual(s.weeksLeft, 4680 - 1043)
        XCTAssertEqual(s.livedCells + 1 + s.weeksLeft, s.totalWeeks)
    }

    func testOutlivingTheEstimateClampsToLastCell() {
        let s = LifeSnapshot(lifespanYears: 90, weeksLived: 9999)
        XCTAssertEqual(s.currentWeekNumber, 4680)
        XCTAssertEqual(s.weeksLeft, 0)
        XCTAssertEqual(s.currentIndex, 4679)
    }

    func testFirstWeekHasAlmostEverythingLeft() {
        let s = LifeSnapshot(lifespanYears: 80, weeksLived: 0)
        XCTAssertEqual(s.weeksLeft, 80 * 52 - 1)
    }
}
