import Foundation
import Observation
import OSLog
import SwiftData

@Observable
final class OnboardingViewModel {
    /// One case per numbered Figma screen, except 08–12, which are one zooming screen.
    enum Step: Int, CaseIterable {
        case splash, welcome, season, birthday, horizon, phone, day, zoom, grow, winBack, forecast, pulls,
             intervention, tryBreathe, tryChoose, goodHands, screenTime, wake, challenge, notifications,
             growing, planReady, save, paywall
    }

    var step = Step.splash

    init() {
        #if DEBUG
        // Launch arg `-startStep 2` jumps to a step (0-based). Debug builds only.
        if UserDefaults.standard.object(forKey: "startStep") != nil,
           let requested = Step(rawValue: UserDefaults.standard.integer(forKey: "startStep")) {
            step = requested
        }
        #endif
    }

    var season = "Working"
    var birthdate = Calendar.current.date(from: DateComponents(year: 1996, month: 12, day: 14)) ?? Date()
    var lifespanYears = 90
    var hours = DailyHours()
    var wantMore: Set<String> = ["Friendships", "Movement"]
    var minutesBack = 60
    var distractions: Set<String> = ["Scrolling in bed", "Opening apps on autopilot"]
    /// Apps picked to pause.
    var pausedApps: Set<String> = []
    var wakeHour = 7
    var challenge = ChallengeKind.mathSprint

    var snapshot: LifeSnapshot {
        LifeMath.snapshot(birthdate: birthdate, lifespanYears: lifespanYears)
    }

    /// Whole weeks of free time left on the current typical day.
    var freeWeeks: Int {
        TimeAllocation.leisureWeeks(hours: hours, futureWeeks: snapshot.weeksLeft)
    }

    /// Extra free weeks from taking `minutesBack` a day off the phone.
    var weeksWon: Int {
        var better = hours
        better.adjust(.phone, by: -Double(minutesBack) / 60)
        return TimeAllocation.leisureWeeks(hours: better, futureWeeks: snapshot.weeksLeft) - freeWeeks
    }

    func choose(season new: String) {
        hours = OnboardingPlan.hours(hours, changingSeasonFrom: season, to: new)
        season = new
    }

    func next() {
        guard let following = Step(rawValue: step.rawValue + 1) else { return }
        step = following
    }

    func back() {
        // The progress screen advances by itself, so skip over it on the way back.
        var previous = step.rawValue - 1
        if previous == Step.growing.rawValue { previous -= 1 }
        guard let target = Step(rawValue: previous) else { return }
        step = target
    }

    func finish(in context: ModelContext) {
        let ordered = WantMore.options.filter(wantMore.contains)
        // Clears anything a reset that was cut short left behind.
        DataReset.deleteModels(in: context)
        for app in pausedApps.sorted() {
            context.insert(PauseRule(name: app, delaySeconds: OnboardingPlan.pauseDelay(distractions: distractions)))
        }
        UserDefaults.standard.set(minutesBack, forKey: "dailyGoalMinutes")
        context.insert(UserProfile(birthdate: birthdate, lifespanYears: lifespanYears,
                                   hours: hours, wantMore: ordered))
        let wakeMinutes = wakeHour * 60
        context.insert(UserSettings(wakeMinutes: wakeMinutes, challenge: challenge))
        // The plan starts tomorrow: if today's wake time has passed, mark today as skipped.
        if MorningGate.isLocked(wakeMinutes: wakeMinutes, attempts: []) {
            context.insert(ChallengeResult(challenge: challenge, success: false, durationSeconds: 0))
        }
        UserDefaults.standard.set(true, forKey: "morningGateEnabled")
        do {
            try context.save()
        } catch {
            // SwiftData's autosave will try again; the inserted objects stay in the context.
            Logger(subsystem: "weeks", category: "store").error("Saving onboarding failed: \(error)")
        }
        Reminders.refresh(context: context)
    }
}
