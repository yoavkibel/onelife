import Foundation

enum MomentKind: String, CaseIterable {
    case reachedOut, moved, learned, outside, rested

    var title: String {
        switch self {
        case .reachedOut: "Reached out"
        case .moved: "Moved"
        case .learned: "Learned or made"
        case .outside: "Got outside"
        case .rested: "Truly rested"
        }
    }

    var detail: String {
        switch self {
        case .reachedOut: "A call, a text, a visit"
        case .moved: "A walk, a run, the gym"
        case .learned: "Read, practiced, built"
        case .outside: "Daylight and fresh air"
        case .rested: "On purpose, no scrolling"
        }
    }

    var icon: String {
        switch self {
        case .reachedOut: "chat"
        case .moved: "walk"
        case .learned: "book"
        case .outside: "sun"
        case .rested: "pause"
        }
    }
}

enum PauseOutcome: String {
    /// Did something else, closed the app, or opened it anyway.
    case chose, closed, opened

    var choseLife: Bool { self != .opened }
}

/// Numbers worked out from pause events.
enum PauseStats {
    /// An estimate of the scrolling one declined open would have cost. Nothing measures real use.
    static let minutesPerChoice = 12

    static func minutesTakenBack(_ outcomes: [PauseOutcome]) -> Int {
        outcomes.filter(\.choseLife).count * minutesPerChoice
    }
}

/// Weekly targets for the things the user wants more of.
enum Goals {
    static func kind(for option: String) -> MomentKind {
        switch option {
        case "Friendships", "Family": .reachedOut
        case "Movement": .moved
        case "Stillness": .rested
        default: .learned
        }
    }

    static func weeklyTarget(for option: String) -> Int {
        switch option {
        case "Movement", "Reading", "Stillness": 4
        default: 2
        }
    }

    /// Moments counted toward `option`. One logged without a goal counts for every goal of its kind.
    static func progress(for option: String, moments: [(kind: MomentKind, goal: String?)]) -> Int {
        moments.filter { $0.goal == option || ($0.goal == nil && $0.kind == kind(for: option)) }.count
    }
}

/// How a reviewed week is shown.
enum WeekFeel: Int {
    case autopilot, okay, full

    init(feeling: Int?) {
        switch feeling ?? 0 {
        case 4...: self = .full
        case 3: self = .okay
        default: self = .autopilot
        }
    }
}
