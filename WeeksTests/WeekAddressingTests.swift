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

final class WeekAddressingTests: XCTestCase {
    func testDateRangeAndDayKeyRoundTrip() {
        let birth = date(2000, 1, 1)
        let range = LifeMath.dateRange(week: 1042, birthdate: birth, calendar: utc)
        let key = LifeMath.dayKey(range.start, calendar: utc)
        XCTAssertEqual(LifeMath.weekIndex(dayKey: key, birthdate: birth, calendar: utc), 1042)
    }

    func testDayBeforeBirthHasNoWeek() {
        XCTAssertNil(LifeMath.weekIndex(dayKey: 19991231, birthdate: date(2000, 1, 1), calendar: utc))
    }

    func testPointToWeek() {
        let snapshot = LifeSnapshot(lifespanYears: 90, weeksLived: 0)
        XCTAssertEqual(snapshot.index(at: CGPoint(x: 15, y: 25), width: 520), 105)
        XCTAssertNil(snapshot.index(at: CGPoint(x: 5, y: 901), width: 520))
        XCTAssertNil(snapshot.index(at: CGPoint(x: 520, y: 5), width: 520))
    }
}
