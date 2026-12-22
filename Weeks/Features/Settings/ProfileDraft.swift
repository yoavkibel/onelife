import Foundation

/// An editable copy of a profile, so nothing changes until the user saves.
struct ProfileDraft: Equatable {
    var birthdate: Date
    var lifespanYears: Int
    var weekday: DailyHours
    var weekendDiffers: Bool
    var weekend: DailyHours
    var retires: Bool
    var retirementAge: Int
    var wantMore: Set<String>
    /// Kept so parts of the plan this screen does not edit survive a save.
    private let original: TimePlan

    init(profile: UserProfile) {
        let plan = profile.plan
        birthdate = profile.birthdate
        lifespanYears = profile.lifespanYears
        weekday = plan.base.weekday
        weekendDiffers = plan.base.weekend != nil
        weekend = plan.base.weekend ?? plan.base.weekday
        retires = plan.retirementAge != nil
        retirementAge = plan.retirementAge ?? 67
        wantMore = Set(profile.wantMore)
        original = plan
    }

    var plan: TimePlan {
        var plan = original
        plan.base = WeekPlan(weekday: weekday, weekend: weekendDiffers ? weekend : nil)
        plan.retirementAge = retires ? retirementAge : nil
        return plan
    }

    func apply(to profile: UserProfile) {
        profile.birthdate = birthdate
        profile.lifespanYears = lifespanYears
        profile.plan = plan
        // Keep the chip order, and any entry this screen does not offer.
        let offered = WantMoreChips.options
        profile.wantMore = offered.filter(wantMore.contains) + wantMore.subtracting(offered).sorted()
    }
}
