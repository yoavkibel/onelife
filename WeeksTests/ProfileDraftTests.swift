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

@MainActor
final class ProfileDraftTests: XCTestCase {
    func testDraftSavesPlanAndKeepsWhatItDoesNotEdit() {
        let profile = UserProfile(birthdate: date(2000, 1, 1), lifespanYears: 90, hours: DailyHours(), wantMore: [])
        var plan = profile.plan
        plan.stages = [LifeStage(startAge: 40, week: WeekPlan())]
        profile.plan = plan

        var draft = ProfileDraft(profile: profile)
        draft.weekday.set(.phone, to: 2)
        draft.retires = true
        draft.apply(to: profile)

        XCTAssertEqual(profile.phoneHours, 2)
        XCTAssertEqual(profile.plan.retirementAge, 67)
        XCTAssertEqual(profile.plan.stages.count, 1)
    }
}
