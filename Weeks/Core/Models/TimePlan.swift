import Foundation

/// A typical week: a weekday, and optionally a different weekend day.
struct WeekPlan: Codable, Equatable {
    var weekday: DailyHours
    /// `nil` means weekends look like weekdays.
    var weekend: DailyHours?

    init(weekday: DailyHours = DailyHours(), weekend: DailyHours? = nil) {
        self.weekday = weekday
        self.weekend = weekend
    }

    /// The average day: five weekdays and two weekend days.
    var average: DailyHours {
        guard let weekend else { return weekday }
        var day = weekday
        for category in LifeCategory.editable {
            day.set(category, to: (5 * weekday.hours(for: category) + 2 * weekend.hours(for: category)) / 7)
        }
        return day
    }

    /// The same week with work and commute removed.
    var retired: WeekPlan {
        func stop(_ day: DailyHours) -> DailyHours {
            var day = day
            day.set(.work, to: 0)
            day.set(.commute, to: 0)
            return day
        }
        return WeekPlan(weekday: stop(weekday), weekend: weekend.map(stop))
    }
}

/// A stretch of life, from `startAge` until the next stage, with its own typical week.
struct LifeStage: Codable, Equatable {
    var startAge: Int
    var week: WeekPlan
}

/// Everything the app assumes about how future time will be spent. Stored as one encoded value,
/// so new fields can be added here (as optionals) without a schema migration.
struct TimePlan: Codable, Equatable {
    /// What life looks like now.
    var base: WeekPlan
    /// Later changes (school to work, for example). Order does not matter.
    var stages: [LifeStage] = []
    var retirementAge: Int?
    /// Categories beyond the built-in ones. No UI for these yet, and `WeekPlan.average`
    /// only averages the built-in ones.
    var customCategories: [LifeCategory] = []

    init(base: WeekPlan = WeekPlan(), stages: [LifeStage] = [], retirementAge: Int? = nil) {
        self.base = base
        self.stages = stages
        self.retirementAge = retirementAge
    }

    func week(atAge age: Int) -> WeekPlan {
        let stage = stages.filter { $0.startAge <= age }.max { $0.startAge < $1.startAge }
        let week = stage?.week ?? base
        if let retirementAge, age >= retirementAge { return week.retired }
        return week
    }
}
