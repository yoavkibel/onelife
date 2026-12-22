import Foundation
import Observation
import OSLog
import SwiftData

@Observable
final class OnboardingViewModel {
    enum Step: Int, CaseIterable {
        // TODO(Stage 3): add wake time + challenge choice, then Screen Time permission, after wantMore.
        case birth, day, reveal, wantMore
    }

    var step: Step = .birth

    init() {
        #if DEBUG
        // Launch arg `-startStep 2` jumps to a step (0-based). Debug builds only.
        if UserDefaults.standard.object(forKey: "startStep") != nil, let s = Step(rawValue: UserDefaults.standard.integer(forKey: "startStep")) { step = s }
        #endif
    }
    var birthdate: Date = Calendar.current.date(byAdding: .year, value: -30, to: Date()) ?? Date()
    var lifespanYears = 90
    var hours = DailyHours()
    var wantMore: Set<String> = []

    var snapshot: LifeSnapshot {
        LifeMath.snapshot(birthdate: birthdate, lifespanYears: lifespanYears)
    }

    var segments: [GridSegment] {
        TimeAllocation.segments(hours: hours, futureWeeks: snapshot.weeksLeft)
    }

    var leisureWeeks: Int {
        TimeAllocation.leisureWeeks(hours: hours, futureWeeks: snapshot.weeksLeft)
    }

    var canGoBack: Bool { step != .birth }

    func next() {
        guard let n = Step(rawValue: step.rawValue + 1) else { return }
        step = n
    }

    func back() {
        guard let p = Step(rawValue: step.rawValue - 1) else { return }
        step = p
    }

    func adjustLifespan(by delta: Int) {
        lifespanYears = min(120, max(50, lifespanYears + delta))
    }

    func finish(in context: ModelContext) {
        let ordered = WantMoreChips.options.filter { wantMore.contains($0) }
        context.insert(UserProfile(birthdate: birthdate, lifespanYears: lifespanYears,
                                   hours: hours, wantMore: ordered))
        context.insert(UserSettings())
        do {
            try context.save()
        } catch {
            // SwiftData's autosave will try again; the inserted objects stay in the context.
            Logger(subsystem: "weeks", category: "store").error("Saving onboarding failed: \(error)")
        }
    }
}
