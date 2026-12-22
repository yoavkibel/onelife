import Foundation
import SwiftData

/// Turning the gate on, or moving the wake time, after it has passed should not lock the app on the spot.
/// The new rule starts tomorrow.
enum GateGrace {
    /// Records today as skipped if the gate would lock right now. Call it only while the app is unlocked.
    static func skipTodayIfLocked(context: ModelContext, wakeMinutes: Int, challenge: ChallengeKind,
                                  now: Date = Date(), calendar: Calendar = .current) {
        let attempts = ((try? context.fetch(FetchDescriptor<ChallengeResult>())) ?? []).map(\.date)
        guard MorningGate.isLocked(wakeMinutes: wakeMinutes, attempts: attempts, now: now, calendar: calendar)
        else { return }
        context.insert(ChallengeResult(date: now, challenge: challenge, success: false, durationSeconds: 0))
    }
}
