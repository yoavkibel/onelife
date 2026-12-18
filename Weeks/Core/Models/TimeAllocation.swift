import Foundation

enum LifeCategory: String, CaseIterable, Identifiable {
    case sleep, work, commute, eating, phone, free
    var id: String { rawValue }

    var label: String {
        switch self {
        case .sleep: return "Sleep"
        case .work: return "Work or school"
        case .commute: return "Commute"
        case .eating: return "Eating"
        case .phone: return "Phone"
        case .free: return "Free"
        }
    }
}

/// Hours per typical day. The five editable categories; "free" is whatever is left of 24.
struct DailyHours: Equatable {
    var sleep = 8.0
    var work = 8.0
    var commute = 1.0
    var eating = 1.5
    var phone = 4.0

    var total: Double { sleep + work + commute + eating + phone }
    var freePerDay: Double { max(0, 24 - total) }

    func hours(for category: LifeCategory) -> Double {
        switch category {
        case .sleep: return sleep
        case .work: return work
        case .commute: return commute
        case .eating: return eating
        case .phone: return phone
        case .free: return freePerDay
        }
    }

    mutating func set(_ category: LifeCategory, to value: Double) {
        switch category {
        case .sleep: sleep = value
        case .work: work = value
        case .commute: commute = value
        case .eating: eating = value
        case .phone: phone = value
        case .free: break
        }
    }
}

struct GridSegment: Equatable, Identifiable {
    let category: LifeCategory
    let weeks: Int
    var id: LifeCategory { category }
}

enum TimeAllocation {
    /// Splits `futureWeeks` between the categories in proportion to daily hours.
    /// Uses largest-remainder rounding so the counts always add up to exactly `futureWeeks`.
    /// If the day is over-booked (> 24h), shares are taken out of the larger total and free is 0.
    /// Segments come back in `LifeCategory.allCases` order, so `.free` is last.
    static func segments(hours: DailyHours, futureWeeks: Int) -> [GridSegment] {
        let categories = LifeCategory.allCases
        let future = max(0, futureWeeks)
        let denominator = max(24.0, hours.total)
        let exact: [Double] = categories.map { category in
            Double(future) * max(0, hours.hours(for: category)) / denominator
        }
        var counts = exact.map { Int($0.rounded(.down)) }
        var leftover = future - counts.reduce(0, +)

        // Hand the leftover weeks to the largest fractional parts (ties: earlier category).
        let order = exact.indices.sorted { a, b in
            let fa = exact[a] - Double(counts[a])
            let fb = exact[b] - Double(counts[b])
            if fa != fb { return fa > fb }
            return a < b
        }
        var i = 0
        while leftover > 0 && !order.isEmpty {
            counts[order[i % order.count]] += 1
            leftover -= 1
            i += 1
        }
        return zip(categories, counts).map { GridSegment(category: $0, weeks: $1) }
    }

    /// Whole weeks of leisure ("free") left, after everything else.
    static func leisureWeeks(hours: DailyHours, futureWeeks: Int) -> Int {
        segments(hours: hours, futureWeeks: futureWeeks).first { $0.category == .free }?.weeks ?? 0
    }
}
