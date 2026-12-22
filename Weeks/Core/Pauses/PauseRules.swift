import Foundation
import SwiftData

/// The quiet hours, as minutes after midnight. They may run past midnight.
struct WindDown: Equatable {
    static let enabledKey = "windDownEnabled"
    static let startKey = "windDownStart"
    static let endKey = "windDownEnd"
    static let defaultStart = 22 * 60 + 30
    static let defaultEnd = 7 * 60

    var isEnabled = true
    var start = defaultStart
    var end = defaultEnd

    static func stored(in defaults: UserDefaults = .standard) -> WindDown {
        WindDown(isEnabled: defaults.object(forKey: enabledKey) as? Bool ?? true,
                 start: defaults.object(forKey: startKey) as? Int ?? defaultStart,
                 end: defaults.object(forKey: endKey) as? Int ?? defaultEnd)
    }

    static func clock(_ minutes: Int) -> String {
        String(format: "%d:%02d", minutes / 60, minutes % 60)
    }

    func contains(_ date: Date, calendar: Calendar = .current) -> Bool {
        guard isEnabled, start != end else { return false }
        let now = Self.minuteOfDay(date, calendar)
        return start < end ? (start..<end).contains(now) : now >= start || now < end
    }

    /// Nil when wind down is off.
    func minutesUntilStart(from date: Date, calendar: Calendar = .current) -> Int? {
        guard isEnabled, start != end else { return nil }
        return (start - Self.minuteOfDay(date, calendar) + 24 * 60) % (24 * 60)
    }

    private static func minuteOfDay(_ date: Date, _ calendar: Calendar) -> Int {
        calendar.component(.hour, from: date) * 60 + calendar.component(.minute, from: date)
    }
}

/// What the pause screen may offer right now.
enum PauseStanding: Equatable {
    static let longestOpening = 20
    static let ownedMinutes = 5

    /// Opening is allowed, for up to this many minutes.
    case open(maxMinutes: Int)
    /// The day's time is used up. A written line buys a few more minutes.
    case ownIt(minutes: Int)
    case closedForToday
    case windDown

    /// `limit` is minutes a day, 0 for none. `used` is what has been allowed today.
    static func current(limit: Int, used: Int, askToOwnIt: Bool, windDown: WindDown,
                        now: Date = Date(), calendar: Calendar = .current) -> PauseStanding {
        if windDown.contains(now, calendar: calendar) { return .windDown }
        // An opening must not run into wind down.
        let beforeQuiet = max(1, windDown.minutesUntilStart(from: now, calendar: calendar) ?? .max)
        if limit > 0, used >= limit {
            return askToOwnIt ? .ownIt(minutes: min(ownedMinutes, beforeQuiet)) : .closedForToday
        }
        let left = limit > 0 ? limit - used : longestOpening
        return .open(maxMinutes: min(longestOpening, left, beforeQuiet))
    }

    var allowsOpening: Bool {
        switch self {
        case .open, .ownIt: true
        case .closedForToday, .windDown: false
        }
    }
}

/// The minutes a person has just allowed themselves. While one runs, the Shortcuts action stays
/// out of the way, so opening the app again doesn't pause it again.
struct PauseAllowances {
    static let key = "pauseAllowances"
    var defaults: UserDefaults = .standard

    private var all: [String: Double] { defaults.dictionary(forKey: Self.key) as? [String: Double] ?? [:] }

    func grant(_ app: String, minutes: Int, now: Date = Date()) {
        var copy = all.filter { $0.value > now.timeIntervalSince1970 }
        copy[PauseApps.id(app)] = now.addingTimeInterval(Double(minutes) * 60).timeIntervalSince1970
        defaults.set(copy, forKey: Self.key)
    }

    func revoke(_ app: String) {
        var copy = all
        copy[PauseApps.id(app)] = nil
        defaults.set(copy, forKey: Self.key)
    }

    func isActive(_ app: String, now: Date = Date()) -> Bool {
        (all[PauseApps.id(app)] ?? 0) > now.timeIntervalSince1970
    }
}

enum PauseApps {
    static let suggestions = ["Instagram", "TikTok", "YouTube", "X", "Reddit", "Facebook",
                              "Snapchat", "Threads", "Twitch", "Netflix"]
    static let nameLimit = 30

    /// Names match regardless of case and outer spaces.
    static func id(_ name: String) -> String {
        name.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
    }

    static func rule(named name: String, in rules: [PauseRule]) -> PauseRule? {
        rules.first { id($0.name) == id(name) }
    }

    /// Adds an app unless it is blank or listed already.
    @discardableResult
    static func add(_ input: String, to context: ModelContext) -> Bool {
        let name = String(input.trimmingCharacters(in: .whitespacesAndNewlines).prefix(nameLimit))
        let rules = (try? context.fetch(FetchDescriptor<PauseRule>())) ?? []
        guard !name.isEmpty, rule(named: name, in: rules) == nil else { return false }
        context.insert(PauseRule(name: suggestions.first { id($0) == id(name) } ?? name))
        try? context.save()
        return true
    }

    /// Only apps that are on the list and switched on are interrupted.
    static func shouldInterrupt(_ app: String, rules: [PauseRule], allowances: PauseAllowances,
                                now: Date = Date()) -> Bool {
        rule(named: app, in: rules)?.isEnabled == true && !allowances.isActive(app, now: now)
    }

    /// Opens the app itself, where its URL scheme is known.
    static func url(for app: String) -> URL? {
        let schemes = ["instagram": "instagram", "tiktok": "tiktok", "youtube": "youtube", "x": "twitter",
                       "reddit": "reddit", "facebook": "fb", "snapchat": "snapchat", "threads": "barcelona",
                       "twitch": "twitch", "netflix": "nflx"]
        return schemes[id(app)].flatMap { URL(string: "\($0)://") }
    }
}

/// Counts for the pause screen, from the recorded events.
enum PauseHistory {
    /// Minutes allowed today for one app. Real use isn't measured.
    static func minutesAllowed(_ app: String, events: [PauseEvent], now: Date = Date(),
                               calendar: Calendar = .current) -> Int {
        events.filter {
            PauseApps.id($0.appName) == PauseApps.id(app) && calendar.isDate($0.date, inSameDayAs: now)
        }
        .reduce(0) { $0 + $1.minutes }
    }

    /// Pauses per day for the last `days` days, oldest first, today last.
    static func daily(_ dates: [Date], days: Int = 7, now: Date = Date(), calendar: Calendar = .current) -> [Int] {
        (0..<days).reversed().map { back in
            guard let day = calendar.date(byAdding: .day, value: -back, to: now) else { return 0 }
            return dates.filter { calendar.isDate($0, inSameDayAs: day) }.count
        }
    }
}

/// Something to do instead, tied to one of the things the user wants more of.
struct PauseIdea: Equatable {
    let goal: String
    let icon: String
    let title: String
    let minutes: Int

    var kind: MomentKind { Goals.kind(for: goal) }
    var detail: String { "\(goal) · \(minutes) min" }

    private static let all = [
        PauseIdea(goal: "Friendships", icon: "msg", title: "Text a friend", minutes: 2),
        PauseIdea(goal: "Movement", icon: "move", title: "Walk around the block", minutes: 5),
        PauseIdea(goal: "Reading", icon: "book", title: "Read one page", minutes: 3),
        PauseIdea(goal: "Building", icon: "tool", title: "Work on your own thing", minutes: 10),
        PauseIdea(goal: "Stillness", icon: "moon", title: "Sit quietly", minutes: 3),
        PauseIdea(goal: "Family", icon: "phone", title: "Call someone at home", minutes: 5),
    ]

    /// Up to three, in the user's order. Without any choices, a general three.
    static func ideas(for wantMore: [String]) -> [PauseIdea] {
        let chosen = wantMore.compactMap { goal in all.first { $0.goal == goal } }
        return Array((chosen.isEmpty ? all : chosen).prefix(3))
    }
}
