import Foundation
import SwiftData

enum ChallengeKind: String, CaseIterable, Identifiable, Codable {
    case mathSprint, pushups, qrScan
    var id: String { rawValue }
    var title: String {
        switch self {
        case .mathSprint: return "Mental math"
        case .pushups: return "Pushups"
        case .qrScan: return "QR scan"
        }
    }
}

@Model
final class UserProfile {
    var birthdate: Date
    var lifespanYears: Int
    var sleepHours: Double
    var workHours: Double
    var commuteHours: Double
    var eatingHours: Double
    var phoneHours: Double
    /// "What do you want more of?" Shown on the home screen as one line. Not used anywhere else yet.
    var wantMore: [String]
    var onboardingComplete: Bool
    var createdAt: Date

    init(birthdate: Date, lifespanYears: Int, hours: DailyHours, wantMore: [String]) {
        self.birthdate = birthdate
        self.lifespanYears = lifespanYears
        self.sleepHours = hours.sleep
        self.workHours = hours.work
        self.commuteHours = hours.commute
        self.eatingHours = hours.eating
        self.phoneHours = hours.phone
        self.wantMore = wantMore
        self.onboardingComplete = true
        self.createdAt = Date()
    }

    var dailyHours: DailyHours {
        DailyHours(sleep: sleepHours, work: workHours, commute: commuteHours, eating: eatingHours, phone: phoneHours)
    }
}

/// Morning gate settings. Wired up in Stage 3; created with defaults at the end of onboarding.
@Model
final class UserSettings {
    /// Minutes after midnight. Default 07:00.
    var wakeMinutes: Int
    var challengeRaw: String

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
    var date: Date
    var challengeRaw: String
    var success: Bool
    var durationSeconds: Double

    init(date: Date = Date(), challenge: ChallengeKind, success: Bool, durationSeconds: Double) {
        self.date = date
        self.challengeRaw = challenge.rawValue
        self.success = success
        self.durationSeconds = durationSeconds
    }
}
