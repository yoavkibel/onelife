import Foundation

enum Streak {
    /// Number of successful days in the run that reaches today.
    /// Up to `graceDays` missed days in a row do not break it, and today not being done yet never does.
    static func current(successes: [Date], now: Date = Date(), graceDays: Int = 1, calendar: Calendar = .current) -> Int {
        let today = calendar.startOfDay(for: now)
        let days = Set(successes.map { calendar.startOfDay(for: $0) }.filter { $0 <= today })
            .sorted(by: >)

        var count = 0
        var previous = today
        for day in days {
            let gap = calendar.dateComponents([.day], from: day, to: previous).day ?? 0
            if gap - 1 > graceDays { break }
            count += 1
            previous = day
        }
        return count
    }
}
