import XCTest
import SwiftData
@testable import Weeks

final class ReminderTests: XCTestCase {
    private let calendar: Calendar = {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: "UTC")!
        return calendar
    }()

    private func date(_ year: Int, _ month: Int, _ day: Int) -> Date {
        calendar.date(from: DateComponents(year: year, month: month, day: day, hour: 12))!
    }

    private func plan(gate: Bool = false, review: Bool = false, birthdate: Date?,
                      planned: [(startDay: Int, title: String)] = []) -> [Reminder] {
        ReminderPlan.reminders(gateEnabled: gate, wakeMinutes: 6 * 60 + 30, weeklyReview: review,
                               birthdate: birthdate, planned: planned, now: date(2026, 12, 21), calendar: calendar)
    }

    func testNothingIsScheduledWithoutAProfile() {
        XCTAssertTrue(plan(gate: true, review: true, birthdate: nil).isEmpty)
    }

    func testMorningReminderRepeatsAtTheWakeTimeOnlyWithTheGateOn() {
        let born = date(1996, 12, 14)
        let morning = plan(gate: true, birthdate: born).first
        XCTAssertEqual(morning?.when.hour, 6)
        XCTAssertEqual(morning?.when.minute, 30)
        XCTAssertEqual(morning?.repeats, true)
        XCTAssertTrue(plan(birthdate: born).isEmpty)
    }

    func testReviewReminderFallsOnTheBirthWeekday() {
        // 14 December 1996 was a Saturday.
        XCTAssertEqual(plan(review: true, birthdate: date(1996, 12, 14)).first?.when.weekday, 7)
    }

    func testPlannedWeekIsNudgedTheSundayBefore() {
        // Born on a Saturday, so the week holding 9 January 2027 starts that day. The Sunday before is the 3rd.
        let nudge = plan(birthdate: date(1996, 12, 14), planned: [(20270109, "Ski trip")]).first
        XCTAssertEqual(nudge?.when.month, 1)
        XCTAssertEqual(nudge?.when.day, 3)
        XCTAssertEqual(nudge?.body, "You planned something this week.")
        XCTAssertEqual(nudge?.repeats, false)
    }

    func testAWeekStartingOnSundayIsNudgedAWeekAhead() {
        // 15 December 1996 was a Sunday.
        let nudge = ReminderPlan.nudgeDate(startDay: 20270110, birthdate: date(1996, 12, 15), calendar: calendar)
        XCTAssertEqual(nudge.map { LifeMath.dayKey($0, calendar: calendar) }, 20270103)
    }

    func testPastNudgesAreDroppedAndOneWeekGetsOneNudge() {
        let born = date(1996, 12, 14)
        let result = plan(birthdate: born, planned: [(20261201, "Old"), (20270109, "B"), (20270110, "A")])
        XCTAssertEqual(result.map(\.body), ["You planned something this week."])
    }

    func testRetiringClearsWorkAndLeavingRestoresIt() {
        let retired = OnboardingPlan.hours(DailyHours(), changingSeasonFrom: "Working", to: "Retired")
        XCTAssertEqual(retired.hours(for: .work), 0)
        let back = OnboardingPlan.hours(retired, changingSeasonFrom: "Retired", to: "Working")
        XCTAssertEqual(back.hours(for: .work), DailyHours().hours(for: .work))
    }

    @MainActor
    func testResetDeletesEveryKindOfModel() throws {
        let container = try Store.container(ModelConfiguration(isStoredInMemoryOnly: true))
        let context = container.mainContext
        SampleData.insert(into: context)
        try context.save()
        DataReset.deleteModels(in: context)
        try context.save()
        XCTAssertEqual(try context.fetchCount(FetchDescriptor<UserProfile>()), 0)
        XCTAssertEqual(try context.fetchCount(FetchDescriptor<Moment>()), 0)
        XCTAssertEqual(try context.fetchCount(FetchDescriptor<LifeChapter>()), 0)
    }
}
