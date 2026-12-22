import Foundation

/// How onboarding answers turn into a starting plan.
enum OnboardingPlan {
    static let retired = "Retired"

    /// Retiring takes work and the commute off the typical day; leaving that answer puts them back.
    static func hours(_ hours: DailyHours, changingSeasonFrom old: String, to new: String) -> DailyHours {
        var day = hours
        if new == retired {
            day.set(.work, to: 0)
            day.set(.commute, to: 0)
        } else if old == retired {
            let usual = DailyHours()
            day.set(.work, to: usual.hours(for: .work))
            day.set(.commute, to: usual.hours(for: .commute))
        }
        return day
    }

    /// Someone who opens apps without thinking gets the longest pause.
    static func pauseDelay(distractions: Set<String>) -> Int {
        distractions.contains("Opening apps on autopilot") ? 10 : 6
    }
}
