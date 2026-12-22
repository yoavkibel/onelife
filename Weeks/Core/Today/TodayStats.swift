import Foundation

/// The parts of a pause event the Today screens count.
struct PauseSample {
    let date: Date
    let appName: String
    let outcome: PauseOutcome
}

/// One calendar day of pauses.
struct PauseDay: Equatable {
    let date: Date
    var chose = 0
    var opened = 0
    var total: Int { chose + opened }

    /// The `count` days ending with the day of `end`, oldest first.
    static func days(_ samples: [PauseSample], count: Int = 7, ending end: Date,
                     calendar: Calendar = .current) -> [PauseDay] {
        let last = calendar.startOfDay(for: end)
        return (0..<count).reversed().map { back in
            let date = calendar.date(byAdding: .day, value: -back, to: last) ?? last
            var day = PauseDay(date: date)
            for sample in samples where calendar.isDate(sample.date, inSameDayAs: date) {
                if sample.outcome.choseLife { day.chose += 1 } else { day.opened += 1 }
            }
            return day
        }
    }
}

/// The last seven days of pauses, set against the seven before.
struct PauseRecap {
    let days: [PauseDay]
    let previous: [PauseDay]
    private let samples: [PauseSample]
    private let calendar: Calendar

    init(_ samples: [PauseSample], now: Date, calendar: Calendar = .current) {
        self.samples = samples
        self.calendar = calendar
        days = PauseDay.days(samples, ending: now, calendar: calendar)
        let before = calendar.date(byAdding: .day, value: -7, to: now) ?? now
        previous = PauseDay.days(samples, ending: before, calendar: calendar)
    }

    /// The app opened anyway most often on the hardest day. Ties go to the first by name.
    var hardestApp: String? {
        guard let hardest else { return nil }
        let opens = samples.filter { !$0.outcome.choseLife && calendar.isDate($0.date, inSameDayAs: hardest.date) }
        return Dictionary(grouping: opens, by: \.appName)
            .max { ($0.value.count, $1.key) < ($1.value.count, $0.key) }?.key
    }

    var chose: Int { days.map(\.chose).reduce(0, +) }
    var total: Int { days.map(\.total).reduce(0, +) }
    /// Change in chosen pauses, or nil if the week before had none to compare with.
    var change: Int? {
        previous.contains { $0.total > 0 } ? chose - previous.map(\.chose).reduce(0, +) : nil
    }
    /// Most chosen pauses. Ties go to the one with fewer opened, then the later one.
    var strongest: PauseDay? {
        days.filter { $0.chose > 0 }.max { ($0.chose, -$0.opened, $0.date) < ($1.chose, -$1.opened, $1.date) }
    }
    var hardest: PauseDay? {
        days.filter { $0.opened > 0 }.max { ($0.opened, $0.date) < ($1.opened, $1.date) }
    }
}

enum TimeBack {
    /// 47 -> "47m", 60 -> "1h", 72 -> "1h 12m".
    static func text(minutes: Int) -> String {
        if minutes < 60 { return "\(minutes)m" }
        return minutes % 60 == 0 ? "\(minutes / 60)h" : "\(minutes / 60)h \(minutes % 60)m"
    }
}

/// The one small thing suggested on Grow more.
enum SmallStep {
    /// Marks the moment logged from the suggestion, so it reads as done for the rest of the day.
    static let detail = "Today's small step"

    static func suggestions(for option: String) -> [String] {
        switch option {
        case "Friendships": ["Text a friend about this weekend", "Call someone you miss", "Ask a friend how they are"]
        case "Family": ["Call someone in your family", "Send a family member a photo", "Eat one meal together"]
        case "Movement": ["Take a ten minute walk", "Stretch for five minutes", "Take the stairs today"]
        case "Reading": ["Read ten pages", "Read before reaching for your phone", "Pick your next book"]
        case "Building": ["Give your project 30 minutes", "Finish one small piece", "Write down the next step"]
        case "Stillness": ["Sit quietly for five minutes", "Eat without a screen", "Look out the window a while"]
        default: ["Give \(option.lowercased()) 15 minutes"]
        }
    }

    /// The goal furthest from its target, with a suggestion that changes daily. Nil with no goals.
    static func pick(_ goals: [(option: String, done: Int, target: Int)], day: Int) -> (option: String, title: String)? {
        let share = { (goal: (option: String, done: Int, target: Int)) in Double(goal.done) / Double(max(1, goal.target)) }
        guard let goal = goals.min(by: { share($0) < share($1) }) else { return nil }
        let titles = suggestions(for: goal.option)
        return (goal.option, titles[abs(day) % titles.count])
    }
}
