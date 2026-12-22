import Foundation
import SwiftData
import UserNotifications

/// One local notification to schedule.
struct Reminder: Equatable {
    let id: String
    let title: String
    let body: String
    let when: DateComponents
    let repeats: Bool
}

/// Which notifications should exist. Pure, so the date rules can be tested.
enum ReminderPlan {
    static let prefix = "reminder."
    static let reviewHour = 18
    static let nudgeHour = 17
    /// iOS keeps at most 64 pending notifications per app.
    static let plannedLimit = 60

    static func reminders(gateEnabled: Bool, wakeMinutes: Int, weeklyReview: Bool, birthdate: Date?,
                          planned: [(startDay: Int, title: String)], now: Date = Date(),
                          calendar: Calendar = .current) -> [Reminder] {
        // Nothing is scheduled before onboarding is done.
        guard let birthdate else { return [] }
        var result: [Reminder] = []

        if gateEnabled {
            result.append(Reminder(id: prefix + "morning", title: "Morning win", body: "Your challenge is ready.",
                                   when: DateComponents(calendar: calendar, hour: wakeMinutes / 60,
                                                        minute: wakeMinutes % 60),
                                   repeats: true))
        }

        // Life weeks are counted from the birth date, so each new one starts on that weekday.
        if weeklyReview {
            result.append(Reminder(id: prefix + "review", title: "Your week is complete",
                                   body: "Take a minute to look back on it.",
                                   when: DateComponents(calendar: calendar, hour: reviewHour, minute: 0,
                                                        weekday: calendar.component(.weekday, from: birthdate)),
                                   repeats: true))
        }

        // Titles stay out of the notification: it can show on the lock screen.
        var fires = Set<Date>()
        for week in planned {
            guard let fire = nudgeDate(startDay: week.startDay, birthdate: birthdate, calendar: calendar),
                  fire > now else { continue }
            fires.insert(fire)
        }
        for fire in fires.sorted().prefix(plannedLimit) {
            var when = calendar.dateComponents([.year, .month, .day, .hour, .minute], from: fire)
            when.calendar = calendar
            result.append(Reminder(id: prefix + "plan.\(LifeMath.dayKey(fire, calendar: calendar))",
                                   title: "Coming up", body: "You planned something this week.",
                                   when: when, repeats: false))
        }
        return result
    }

    /// The Sunday before the life week a plan is in. A week that starts on a Sunday gets the one a week earlier.
    static func nudgeDate(startDay: Int, birthdate: Date, calendar: Calendar = .current) -> Date? {
        guard let index = LifeMath.weekIndex(dayKey: startDay, birthdate: birthdate, calendar: calendar) else { return nil }
        let start = LifeMath.dateRange(week: index, birthdate: birthdate, calendar: calendar).start
        let sinceSunday = calendar.component(.weekday, from: start) - 1
        guard let sunday = calendar.date(byAdding: .day, value: -(sinceSunday == 0 ? 7 : sinceSunday), to: start)
        else { return nil }
        return calendar.date(bySettingHour: nudgeHour, minute: 0, second: 0, of: sunday)
    }
}

/// Local notifications. `refresh` rebuilds every scheduled one from what is stored,
/// so call it after anything that changes the wake time, planned weeks or reminder switches.
/// It never asks for permission.
enum Reminders {
    static let weeklyReviewKey = "weeklyReviewReminder"

    /// The last scheduling run, so that a later one never overlaps it.
    @MainActor private static var running: Task<Void, Never>?

    static func refresh(context: ModelContext) {
        let defaults = UserDefaults.standard
        let profile = (try? context.fetch(FetchDescriptor<UserProfile>()))?.first { $0.onboardingComplete }
        let settings = (try? context.fetch(FetchDescriptor<UserSettings>()))?.first
        let planned = (try? context.fetch(FetchDescriptor<PlannedWeek>())) ?? []
        let plan = ReminderPlan.reminders(
            gateEnabled: defaults.bool(forKey: "morningGateEnabled"),
            wakeMinutes: settings?.wakeMinutes ?? 7 * 60,
            weeklyReview: defaults.object(forKey: weeklyReviewKey) as? Bool ?? true,
            birthdate: profile?.birthdate,
            planned: planned.map { ($0.startDay, $0.title) })

        Task { @MainActor in
            let previous = running
            running = Task {
                await previous?.value
                await schedule(plan)
            }
        }
    }

    static func authorizationStatus() async -> UNAuthorizationStatus {
        await UNUserNotificationCenter.current().notificationSettings().authorizationStatus
    }

    /// Only for an explicit tap by the user.
    static func requestPermission() async -> Bool {
        (try? await UNUserNotificationCenter.current().requestAuthorization(options: [.alert, .sound])) ?? false
    }

    private static func schedule(_ plan: [Reminder]) async {
        let center = UNUserNotificationCenter.current()
        let old = await center.pendingNotificationRequests().map(\.identifier)
            .filter { $0.hasPrefix(ReminderPlan.prefix) }
        center.removePendingNotificationRequests(withIdentifiers: old)

        let status = await authorizationStatus()
        guard status == .authorized || status == .provisional || status == .ephemeral else { return }
        for reminder in plan {
            let content = UNMutableNotificationContent()
            content.title = reminder.title
            content.body = reminder.body
            content.sound = .default
            let trigger = UNCalendarNotificationTrigger(dateMatching: reminder.when, repeats: reminder.repeats)
            try? await center.add(UNNotificationRequest(identifier: reminder.id, content: content, trigger: trigger))
        }
    }
}
