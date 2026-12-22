import Foundation

enum Streak {
    /// The longest run there has been, by the same rule as `current`.
    static func best(successes: [Date], graceDays: Int = 1, calendar: Calendar = .current) -> Int {
        var best = 0, run = 0
        var previous: Date?
        for day in Set(successes.map { calendar.startOfDay(for: $0) }).sorted() {
            let gap = previous.flatMap { calendar.dateComponents([.day], from: $0, to: day).day } ?? 1
            run = gap - 1 > graceDays ? 1 : run + 1
            best = max(best, run)
            previous = day
        }
        return best
    }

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
