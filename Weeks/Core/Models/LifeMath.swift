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

    /// The week index under a point in a grid drawn `width` points wide.
    func index(at point: CGPoint, width: CGFloat) -> Int? {
        let pitch = width / CGFloat(Self.columns)
        guard pitch > 0, point.x >= 0, point.y >= 0, point.x < width else { return nil }
        let index = Int(point.y / pitch) * Self.columns + Int(point.x / pitch)
        return index < totalWeeks ? index : nil
    }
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

    /// 1 to 7: which day of the life week `now` is.
    static func dayOfWeek(birthdate: Date, now: Date = Date(), calendar: Calendar = .current) -> Int {
        let days = calendar.dateComponents([.day], from: calendar.startOfDay(for: birthdate),
                                           to: calendar.startOfDay(for: now)).day ?? 0
        return max(0, days) % 7 + 1
    }

    static func snapshot(birthdate: Date, lifespanYears: Int, now: Date = Date(), calendar: Calendar = .current) -> LifeSnapshot {
        LifeSnapshot(
            lifespanYears: max(1, lifespanYears),
            weeksLived: weeksLived(birthdate: birthdate, now: now, calendar: calendar)
        )
    }

    /// The days covered by a 0-based life week: from its first day up to the next week's first day.
    static func dateRange(week index: Int, birthdate: Date, calendar: Calendar = .current) -> DateInterval {
        let birth = calendar.startOfDay(for: birthdate)
        let start = calendar.date(byAdding: .day, value: index * 7, to: birth) ?? birth
        let end = calendar.date(byAdding: .day, value: 7, to: start) ?? start
        return DateInterval(start: start, end: end)
    }

    /// The key a record about a life week is stored under: its middle day, so that a change of
    /// time zone, which can move the week's first day by one, leaves the record in the same week.
    static func weekKey(week index: Int, birthdate: Date, calendar: Calendar = .current) -> Int {
        let start = dateRange(week: index, birthdate: birthdate, calendar: calendar).start
        return dayKey(calendar.date(byAdding: .day, value: 3, to: start) ?? start, calendar: calendar)
    }

    /// A date as yyyymmdd. Used to store per-week data by date, so it stays put if the birthdate is edited.
    static func dayKey(_ date: Date, calendar: Calendar = .current) -> Int {
        let c = calendar.dateComponents([.year, .month, .day], from: date)
        return (c.year ?? 0) * 10_000 + (c.month ?? 0) * 100 + (c.day ?? 0)
    }

    /// The life week a stored day key falls in, or nil if it is before birth.
    static func weekIndex(dayKey key: Int, birthdate: Date, calendar: Calendar = .current) -> Int? {
        let parts = DateComponents(year: key / 10_000, month: key / 100 % 100, day: key % 100)
        guard let date = calendar.date(from: parts),
              date >= calendar.startOfDay(for: birthdate) else { return nil }
        return weeksLived(birthdate: birthdate, now: date, calendar: calendar)
    }
}
