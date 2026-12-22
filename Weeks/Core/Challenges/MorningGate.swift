import Foundation

/// Decides whether the morning challenge still has to be done. This is the one place that rule lives,
/// so app blocking can ask the same question later.
enum MorningGate {
    /// Locked from the wake time until a challenge is finished (or skipped) that day.
    /// `attempts` are the dates of stored `ChallengeResult`s.
    static func isLocked(wakeMinutes: Int, attempts: [Date], now: Date = Date(), calendar: Calendar = .current) -> Bool {
        guard let wake = calendar.date(bySettingHour: wakeMinutes / 60, minute: wakeMinutes % 60, second: 0, of: now),
              now >= wake else { return false }
        return !attempts.contains { calendar.isDate($0, inSameDayAs: now) }
    }
}
