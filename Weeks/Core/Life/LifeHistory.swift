import Foundation

/// Rules for the Life tab: which weeks to show, and which chapter each week belongs to.
enum LifeHistory {
    /// Up to `count` finished weeks before `current`, oldest first.
    static func weeks(before current: Int, count: Int) -> Range<Int> {
        max(0, current - count)..<max(0, current)
    }

    /// Up to `count` weeks after `current`, stopping at the end of the grid.
    static func weeks(after current: Int, count: Int, total: Int) -> Range<Int> {
        let first = current + 1
        return first..<max(first, min(total, first + count))
    }

    /// The first week ahead with nothing planned. Nil when there is no week ahead.
    static func nextOpenWeek(after current: Int, total: Int, planned: Set<Int>) -> Int? {
        let ahead = weeks(after: current, count: total, total: total)
        return ahead.first { !planned.contains($0) } ?? ahead.first
    }

    /// The week a chapter starts in. One dated before birth starts at week 0.
    static func startWeek(dayKey: Int, birthdate: Date, calendar: Calendar = .current) -> Int {
        LifeMath.weekIndex(dayKey: dayKey, birthdate: birthdate, calendar: calendar) ?? 0
    }

    /// The chapter covering `week`. `starts` are the chapters' first weeks, ascending.
    static func chapter(forWeek week: Int, starts: [Int]) -> Int? {
        starts.lastIndex { $0 <= week }
    }

    /// Completed weeks in each chapter, given their first weeks in ascending order.
    static func chapterWeeks(starts: [Int], lived: Int) -> [Int] {
        starts.indices.map { index in
            let start = min(lived, starts[index])
            let end = index + 1 < starts.count ? min(lived, starts[index + 1]) : lived
            return max(0, end - start)
        }
    }

    /// The date a `LifeMath.dayKey` stands for.
    static func date(dayKey key: Int, calendar: Calendar = .current) -> Date? {
        calendar.date(from: DateComponents(year: key / 10_000, month: key / 100 % 100, day: key % 100))
    }
}

extension TimePlan {
    /// The same plan with `hours` less phone on every day, at every age.
    func cuttingPhone(by hours: Double) -> TimePlan {
        var plan = self
        func cut(_ week: inout WeekPlan) {
            week.weekday.adjust(.phone, by: -hours)
            week.weekend?.adjust(.phone, by: -hours)
        }
        cut(&plan.base)
        for index in plan.stages.indices { cut(&plan.stages[index].week) }
        return plan
    }

    /// The most phone time in any day of the plan.
    var mostPhoneHours: Double {
        ([base] + stages.map(\.week))
            .flatMap { [$0.weekday, $0.weekend].compactMap { $0 } }
            .map { $0.hours(for: .phone) }
            .max() ?? 0
    }

    /// How many more free weeks there would be with `hours` less phone a day.
    func freeWeeksGained(cuttingPhone hours: Double, snapshot: LifeSnapshot) -> Int {
        TimeAllocation.segments(plan: cuttingPhone(by: hours), snapshot: snapshot).freeWeeks
            - TimeAllocation.segments(plan: self, snapshot: snapshot).freeWeeks
    }
}
