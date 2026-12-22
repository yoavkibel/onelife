#if DEBUG
import Foundation
import SwiftData

/// The person in the Figma screens: week 1,566, with 12 mornings won. Debug builds only.
enum SampleData {
    static func insert(into context: ModelContext, now: Date = Date()) {
        let calendar = Calendar.current
        func ago(_ days: Int, hour: Int = 12, minute: Int = 0) -> Date {
            let day = calendar.date(byAdding: .day, value: -days, to: now) ?? now
            return calendar.date(bySettingHour: hour, minute: minute, second: 0, of: day) ?? day
        }
        let born = ago(1565 * 7)
        context.insert(UserProfile(birthdate: born, lifespanYears: 90, hours: DailyHours(),
                                   wantMore: ["Friendships", "Movement", "Building"]))
        context.insert(UserSettings())
        for offset in [1, 2, 4, 5, 6, 7, 8, 9, 10, 11, 12, 13] {
            context.insert(ChallengeResult(date: ago(offset, hour: 7, minute: 3), challenge: .mathSprint,
                                           success: true, durationSeconds: 72))
        }

        context.insert(PauseRule(name: "Instagram", dailyLimitMinutes: 45))
        context.insert(PauseRule(name: "TikTok", dailyLimitMinutes: 30))
        context.insert(PauseRule(name: "YouTube", isEnabled: false))
        for day in 0..<14 {
            for index in 0..<(2 + day % 3) {
                let opened = (day + index) % 4 == 0
                context.insert(PauseEvent(date: ago(day, hour: 9 + index * 3), appName: index % 2 == 0 ? "Instagram" : "TikTok",
                                          outcome: opened ? .opened : .chose, minutes: opened ? 5 : 0))
            }
        }

        context.insert(Moment(date: ago(0, hour: 12, minute: 40), kind: .reachedOut, title: "Texted Maya instead",
                              detail: "Chose a friend over Instagram", goal: "Friendships"))
        context.insert(Moment(date: ago(1, hour: 7, minute: 30), kind: .moved, title: "Walked before work",
                              detail: "A walk, a run, the gym", goal: "Movement"))

        let current = LifeMath.weeksLived(birthdate: born, now: now)
        func key(_ week: Int) -> Int { LifeMath.dayKey(LifeMath.dateRange(week: week, birthdate: born).start) }
        for (back, feeling) in [5, 3, 5, 4, 2, 5, 3, 5, 4, 2, 5, 4].enumerated() {
            context.insert(WeekReview(startDay: key(current - 12 + back), feeling: feeling))
        }
        context.insert(PlannedWeek(startDay: key(current + 3), title: "Ski trip with Sam", grows: ["People", "Outdoors"]))
        context.insert(PlannedWeek(startDay: key(current + 6), title: "Visit Grandma", grows: ["People"]))

        for (index, chapter) in [(0, "Childhood", "Home in the hills"), (12, "School years", "School, then college"),
                                 (22, "First city", "New job, small flat"), (26, "Now", "Building something")].enumerated() {
            context.insert(LifeChapter(startDay: key(chapter.0 * LifeSnapshot.columns), name: chapter.1,
                                       detail: chapter.2, colorIndex: index))
        }
    }
}
#endif
