import Foundation

/// A point-in-time view of someone's life in weeks.
///
/// Conventions (all hand-rolled, no library helpers):
/// - Weeks are *life weeks*, counted from the birthday in 7-day blocks, not calendar weeks.
/// - `weeksLived` is the number of completed 7-day blocks since birth.
/// - The current week is the block in progress: number = weeksLived + 1.
/// - `weeksLeft` counts whole weeks AFTER the current one.
///   So lived cells + current cell + weeksLeft == totalWeeks.
/// - The grid has 52 columns; each row is one year of life (the 52-week "year"
///   drifts about a day per row from the true calendar year, which is fine for a poster).
struct LifeSnapshot: Equatable {
    static let columns = 52

    let lifespanYears: Int
    /// Raw completed weeks since birth. May exceed totalWeeks if the user outlived their estimate.
    let weeksLived: Int

    var totalWeeks: Int { lifespanYears * Self.columns }
    /// 0-based grid index of the current week, clamped to the grid.
    var currentIndex: Int { max(0, min(weeksLived, totalWeeks - 1)) }
    /// 1-based, what the header shows ("Week 1,043").
    var currentWeekNumber: Int { currentIndex + 1 }
    /// Filled cells before the current one.
    var livedCells: Int { currentIndex }
    var weeksLeft: Int { max(0, totalWeeks - currentWeekNumber) }
}

enum LifeMath {
    /// Completed 7-day blocks between the birth date and `now`, ignoring time of day.
    static func weeksLived(birthdate: Date, now: Date, calendar: Calendar = .current) -> Int {
        let start = calendar.startOfDay(for: birthdate)
        let end = calendar.startOfDay(for: now)
        guard end > start else { return 0 }
        let days = calendar.dateComponents([.day], from: start, to: end).day ?? 0
        return max(0, days / 7)
    }

    static func snapshot(birthdate: Date, lifespanYears: Int, now: Date = Date(), calendar: Calendar = .current) -> LifeSnapshot {
        LifeSnapshot(
            lifespanYears: max(1, lifespanYears),
            weeksLived: weeksLived(birthdate: birthdate, now: now, calendar: calendar)
        )
    }
}
