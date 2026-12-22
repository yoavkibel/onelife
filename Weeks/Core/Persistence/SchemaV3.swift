import Foundation
import SwiftData

/// Adds what the Onelife screens record: moments, app pauses, planned and reviewed weeks, chapters.
/// The earlier models are unchanged, so they are listed from V2. Weeks are keyed by `LifeMath.dayKey`.
enum SchemaV3: VersionedSchema {
    static let versionIdentifier = Schema.Version(3, 0, 0)
    static var models: [any PersistentModel.Type] {
        SchemaV2.models + [Moment.self, PauseRule.self, PauseEvent.self, PlannedWeek.self,
                           WeekReview.self, LifeChapter.self]
    }

    /// Something the user chose to do.
    @Model
    final class Moment {
        var date: Date = Date()
        var kindRaw: String = MomentKind.reachedOut.rawValue
        var title: String = ""
        var detail: String = ""
        /// The `WantMore` option it was logged against, if any.
        var goal: String?

        init(date: Date = Date(), kind: MomentKind, title: String, detail: String, goal: String? = nil) {
            self.date = date
            self.kindRaw = kind.rawValue
            self.title = title
            self.detail = detail
            self.goal = goal
        }

        var kind: MomentKind { MomentKind(rawValue: kindRaw) ?? .reachedOut }
    }

    /// An app the user asked Onelife to pause.
    @Model
    final class PauseRule {
        var name: String = ""
        var isEnabled: Bool = true
        /// 0 means no limit.
        var dailyLimitMinutes: Int = 0
        var delaySeconds: Int = 6
        /// When the time is used up: ask for a reason, or close until tomorrow.
        var askToOwnIt: Bool = true
        var createdAt: Date = Date()

        init(name: String, isEnabled: Bool = true, dailyLimitMinutes: Int = 0, delaySeconds: Int = 6,
             askToOwnIt: Bool = true) {
            self.name = name
            self.isEnabled = isEnabled
            self.dailyLimitMinutes = dailyLimitMinutes
            self.delaySeconds = delaySeconds
            self.askToOwnIt = askToOwnIt
        }
    }

    /// One run through the pause screen.
    @Model
    final class PauseEvent {
        var date: Date = Date()
        var appName: String = ""
        var reason: String = ""
        var outcomeRaw: String = PauseOutcome.chose.rawValue
        /// Minutes allowed when opened anyway.
        var minutes: Int = 0

        init(date: Date = Date(), appName: String, reason: String = "", outcome: PauseOutcome, minutes: Int = 0) {
            self.date = date
            self.appName = appName
            self.reason = reason
            self.outcomeRaw = outcome.rawValue
            self.minutes = minutes
        }

        var outcome: PauseOutcome { PauseOutcome(rawValue: outcomeRaw) ?? .chose }
    }

    /// Something put into a week ahead.
    @Model
    final class PlannedWeek {
        /// First day of the life week, as `LifeMath.dayKey`.
        var startDay: Int = 0
        var title: String = ""
        var grows: [String] = []

        init(startDay: Int, title: String, grows: [String] = []) {
            self.startDay = startDay
            self.title = title
            self.grows = grows
        }
    }

    /// How a finished week felt. Its written line is in `WeekEntry`.
    @Model
    final class WeekReview {
        var startDay: Int = 0
        /// 1 (autopilot) to 5 (fully awake).
        var feeling: Int = 3
        var tags: [String] = []

        init(startDay: Int, feeling: Int, tags: [String] = []) {
            self.startDay = startDay
            self.feeling = feeling
            self.tags = tags
        }
    }

    /// A season of life, running until the next one starts.
    @Model
    final class LifeChapter {
        var startDay: Int = 0
        var name: String = ""
        var detail: String = ""
        var colorIndex: Int = 0

        init(startDay: Int, name: String, detail: String = "", colorIndex: Int = 0) {
            self.startDay = startDay
            self.name = name
            self.detail = detail
            self.colorIndex = colorIndex
        }
    }
}
