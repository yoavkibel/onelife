import XCTest
@testable import Weeks

final class TimeAllocationTests: XCTestCase {
    func testFreeHoursAreWhatIsLeftOfTwentyFour() {
        XCTAssertEqual(DailyHours().freePerDay, 1.5, accuracy: 1e-9) // 8 + 8 + 1 + 1.5 + 4
    }

    func testLeisureWeeksKnownExample() {
        // 1000 weeks, sleep 8 work 8 commute 1 eating 1 phone 4 => 2 free hours of 24.
        let h = DailyHours(sleep: 8, work: 8, commute: 1, eating: 1, phone: 4)
        XCTAssertEqual(TimeAllocation.leisureWeeks(hours: h, futureWeeks: 1000), 83) // 83.33
    }

    func testSegmentsAlwaysSumToFutureWeeks() {
        for future in [0, 1, 7, 999, 3637, 4679] {
            let segs = TimeAllocation.segments(hours: DailyHours(), futureWeeks: future)
            XCTAssertEqual(segs.map(\.weeks).reduce(0, +), future, "future = \(future)")
        }
    }

    func testLargestRemainderGivesLeftoverToBiggestFractions() {
        let h = DailyHours(sleep: 8, work: 8, commute: 1, eating: 1, phone: 4)
        let weeks = Dictionary(uniqueKeysWithValues: TimeAllocation.segments(hours: h, futureWeeks: 1000).map { ($0.category, $0.weeks) })
        XCTAssertEqual(weeks[.sleep], 333)
        XCTAssertEqual(weeks[.work], 333)
        XCTAssertEqual(weeks[.commute], 42)
        XCTAssertEqual(weeks[.eating], 42)
        XCTAssertEqual(weeks[.phone], 167)
        XCTAssertEqual(weeks[.free], 83)
    }

    func testFullDayLeavesNoLeisure() {
        let h = DailyHours(sleep: 8, work: 8, commute: 0, eating: 0, phone: 8)
        XCTAssertEqual(TimeAllocation.leisureWeeks(hours: h, futureWeeks: 2000), 0)
    }

    func testOverbookedDayStillSumsAndHasNoLeisure() {
        let h = DailyHours(sleep: 10, work: 10, commute: 2, eating: 2, phone: 6) // 30h
        let segs = TimeAllocation.segments(hours: h, futureWeeks: 1000)
        XCTAssertEqual(segs.map(\.weeks).reduce(0, +), 1000)
        XCTAssertEqual(segs.first { $0.category == .free }?.weeks, 0)
    }

    func testNoFutureWeeks() {
        XCTAssertEqual(TimeAllocation.leisureWeeks(hours: DailyHours(), futureWeeks: 0), 0)
    }
}
