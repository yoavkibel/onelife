import Foundation
import SwiftData

/// The models as first built. Frozen: never edit these, add a new version instead.
enum SchemaV1: VersionedSchema {
    static let versionIdentifier = Schema.Version(1, 0, 0)
    static var models: [any PersistentModel.Type] { [UserProfile.self, UserSettings.self, ChallengeResult.self] }

    @Model
    final class UserProfile {
        var birthdate: Date
        var lifespanYears: Int
        var sleepHours: Double
        var workHours: Double
        var commuteHours: Double
        var eatingHours: Double
        var phoneHours: Double
        var wantMore: [String]
        var onboardingComplete: Bool
        var createdAt: Date

        init(birthdate: Date, lifespanYears: Int, sleepHours: Double, workHours: Double, commuteHours: Double,
             eatingHours: Double, phoneHours: Double, wantMore: [String]) {
            self.birthdate = birthdate
            self.lifespanYears = lifespanYears
            self.sleepHours = sleepHours
            self.workHours = workHours
            self.commuteHours = commuteHours
            self.eatingHours = eatingHours
            self.phoneHours = phoneHours
            self.wantMore = wantMore
            self.onboardingComplete = true
            self.createdAt = Date()
        }
    }

    @Model
    final class UserSettings {
        var wakeMinutes: Int
        var challengeRaw: String

        init(wakeMinutes: Int, challengeRaw: String) {
            self.wakeMinutes = wakeMinutes
            self.challengeRaw = challengeRaw
        }
    }

    @Model
    final class ChallengeResult {
        var date: Date
        var challengeRaw: String
        var success: Bool
        var durationSeconds: Double

        init(date: Date, challengeRaw: String, success: Bool, durationSeconds: Double) {
            self.date = date
            self.challengeRaw = challengeRaw
            self.success = success
            self.durationSeconds = durationSeconds
        }
    }
}

/// Adds the time plan and per-week notes. Every attribute has a default or is optional,
/// which CloudKit sync will require later.
enum SchemaV2: VersionedSchema {
    static let versionIdentifier = Schema.Version(2, 0, 0)
    static var models: [any PersistentModel.Type] {
        [UserProfile.self, UserSettings.self, ChallengeResult.self, WeekEntry.self]
    }

    @Model
    final class UserProfile {
        var birthdate: Date = Date()
        var lifespanYears: Int = 90
        // Mirrors of the current weekday. `planData` is the source of truth once set.
        var sleepHours: Double = 8
        var workHours: Double = 8
        var commuteHours: Double = 1
        var eatingHours: Double = 1.5
        var phoneHours: Double = 4
        /// "What do you want more of?"
        var wantMore: [String] = []
        var onboardingComplete: Bool = false
        var createdAt: Date = Date()
        /// An encoded `TimePlan`. Nil for profiles that only ever had a single day.
        var planData: Data?

        init(birthdate: Date, lifespanYears: Int, hours: DailyHours, wantMore: [String]) {
            self.birthdate = birthdate
            self.lifespanYears = lifespanYears
            self.wantMore = wantMore
            self.onboardingComplete = true
            self.createdAt = Date()
            mirror(hours)
        }

        var plan: TimePlan {
            get {
                if let planData, let plan = try? JSONDecoder().decode(TimePlan.self, from: planData) {
                    return plan
                }
                let day = DailyHours(sleep: sleepHours, work: workHours, commute: commuteHours,
                                     eating: eatingHours, phone: phoneHours)
                return TimePlan(base: WeekPlan(weekday: day))
            }
            set {
                planData = try? JSONEncoder().encode(newValue)
                mirror(newValue.base.weekday)
            }
        }

        private func mirror(_ day: DailyHours) {
            sleepHours = day.hours(for: .sleep)
            workHours = day.hours(for: .work)
            commuteHours = day.hours(for: .commute)
            eatingHours = day.hours(for: .eating)
            phoneHours = day.hours(for: .phone)
        }
    }

    /// Morning gate settings. Created with defaults at the end of onboarding; no UI yet.
    @Model
    final class UserSettings {
        /// Minutes after midnight. Default 07:00.
        var wakeMinutes: Int = 420
        var challengeRaw: String = ChallengeKind.mathSprint.rawValue

        init(wakeMinutes: Int = 7 * 60, challenge: ChallengeKind = .mathSprint) {
            self.wakeMinutes = wakeMinutes
            self.challengeRaw = challenge.rawValue
        }

        var challenge: ChallengeKind {
            get { ChallengeKind(rawValue: challengeRaw) ?? .mathSprint }
            set { challengeRaw = newValue.rawValue }
        }
    }

    @Model
    final class ChallengeResult {
        var date: Date = Date()
        var challengeRaw: String = ChallengeKind.mathSprint.rawValue
        var success: Bool = false
        var durationSeconds: Double = 0

        init(date: Date = Date(), challenge: ChallengeKind, success: Bool, durationSeconds: Double) {
            self.date = date
            self.challengeRaw = challenge.rawValue
            self.success = success
            self.durationSeconds = durationSeconds
        }
    }

    /// What the user wrote about one life week.
    @Model
    final class WeekEntry {
        /// First day of the week, as `LifeMath.dayKey`.
        var startDay: Int = 0
        var note: String = ""

        init(startDay: Int, note: String) {
            self.startDay = startDay
            self.note = note
        }
    }
}
