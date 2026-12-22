import Foundation

/// One way of spending time. A value type rather than an enum so custom categories can be added
/// without touching the storage schema.
struct LifeCategory: Codable, Hashable, Identifiable {
    let id: String
    var label: String

    static let sleep = LifeCategory(id: "sleep", label: "Sleep")
    static let work = LifeCategory(id: "work", label: "Work or school")
    static let commute = LifeCategory(id: "commute", label: "Commute")
    static let eating = LifeCategory(id: "eating", label: "Eating")
    static let phone = LifeCategory(id: "phone", label: "Phone")
    /// Derived: whatever is left of 24 hours. Never stored.
    static let free = LifeCategory(id: "free", label: "Free")

    /// The built-in categories a user can set hours for, in display order.
    static let editable: [LifeCategory] = [.sleep, .work, .commute, .eating, .phone]
}

/// Hours in one typical day, keyed by category id.
struct DailyHours: Codable, Equatable {
    private var values: [String: Double]

    init(sleep: Double = 8, work: Double = 8, commute: Double = 1, eating: Double = 1.5, phone: Double = 4) {
        values = ["sleep": sleep, "work": work, "commute": commute, "eating": eating, "phone": phone]
    }

    var total: Double { values.values.reduce(0, +) }
    var freePerDay: Double { max(0, 24 - total) }

    func hours(for category: LifeCategory) -> Double {
        category == .free ? freePerDay : values[category.id, default: 0]
    }

    mutating func set(_ category: LifeCategory, to value: Double) {
        guard category != .free else { return }
        values[category.id] = max(0, value)
    }

    /// Changes one category by `delta` hours. Increases stop when the day reaches 24h.
    mutating func adjust(_ category: LifeCategory, by delta: Double) {
        let current = hours(for: category)
        set(category, to: current + (delta > 0 ? min(delta, freePerDay) : delta))
    }
}

struct GridSegment: Equatable, Identifiable {
    let category: LifeCategory
    let weeks: Int
    var id: String { category.id }
}

enum TimeAllocation {
    /// Splits `futureWeeks` between the categories in proportion to one unchanging day.
    static func segments(hours: DailyHours, futureWeeks: Int, custom: [LifeCategory] = []) -> [GridSegment] {
        segments(days: [(hours, max(0, futureWeeks))], custom: custom)
    }

    /// Splits the weeks after the current one, using whichever day applies at each age.
    static func segments(plan: TimePlan, snapshot: LifeSnapshot) -> [GridSegment] {
        var groups: [(hours: DailyHours, weeks: Int)] = []
        let firstFuture = snapshot.currentIndex + 1
        let columns = LifeSnapshot.columns

        // One grid row is one year of age.
        for age in 0..<snapshot.lifespanYears {
            let weeks = min(columns, (age + 1) * columns - firstFuture)
            guard weeks > 0 else { continue }
            let day = plan.week(atAge: age).average
            if let i = groups.firstIndex(where: { $0.hours == day }) {
                groups[i].weeks += weeks
            } else {
                groups.append((day, weeks))
            }
        }
        return segments(days: groups, custom: plan.customCategories)
    }

    /// Whole weeks of leisure ("free") left, after everything else.
    static func leisureWeeks(hours: DailyHours, futureWeeks: Int) -> Int {
        segments(hours: hours, futureWeeks: futureWeeks).freeWeeks
    }

    /// Uses largest-remainder rounding so the counts always add up to the number of weeks given.
    /// If a day is over-booked (> 24h), shares are taken out of the larger total and free is 0.
    /// `.free` is always the last segment.
    private static func segments(days: [(hours: DailyHours, weeks: Int)], custom: [LifeCategory]) -> [GridSegment] {
        let categories = LifeCategory.editable + custom + [.free]
        let exact: [Double] = categories.map { category in
            days.reduce(0) { sum, day in
                sum + Double(day.weeks) * day.hours.hours(for: category) / max(24, day.hours.total)
            }
        }
        var counts = exact.map { Int($0.rounded(.down)) }
        var leftover = days.reduce(0) { $0 + $1.weeks } - counts.reduce(0, +)

        // Hand the leftover weeks to the largest fractional parts (ties: earlier category).
        let order = exact.indices.sorted { a, b in
            let fa = exact[a] - Double(counts[a])
            let fb = exact[b] - Double(counts[b])
            if fa != fb { return fa > fb }
            return a < b
        }
        var i = 0
        while leftover > 0 {
            counts[order[i % order.count]] += 1
            leftover -= 1
            i += 1
        }
        return zip(categories, counts).map { GridSegment(category: $0, weeks: $1) }
    }
}

extension [GridSegment] {
    var freeWeeks: Int { first { $0.category == .free }?.weeks ?? 0 }
}
