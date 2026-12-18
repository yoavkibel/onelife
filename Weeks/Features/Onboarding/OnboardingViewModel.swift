import Foundation
import Observation
import SwiftData

@Observable
final class OnboardingViewModel {
    enum Step: Int, CaseIterable {
        // TODO(Stage 3): add wake time + challenge choice, then Screen Time permission, after wantMore.
        case birth, day, reveal, wantMore
    }

    static let wantMoreOptions = [
        "time with friends", "exercise", "reading", "building something", "family"
    ]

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

    /// Changes one category by `delta` hours, keeping the whole day within 24h.
    func adjust(_ category: LifeCategory, by delta: Double) {
        var next = hours.hours(for: category) + delta
        next = max(0, next)
        if delta > 0 {
            let room = 24 - hours.total
            next = min(next, hours.hours(for: category) + max(0, room))
        }
        hours.set(category, to: next)
    }

    func toggleWantMore(_ item: String) {
        if wantMore.contains(item) { wantMore.remove(item) } else { wantMore.insert(item) }
    }

    func finish(in context: ModelContext) {
        let ordered = Self.wantMoreOptions.filter { wantMore.contains($0) }
        context.insert(UserProfile(birthdate: birthdate, lifespanYears: lifespanYears,
                                   hours: hours, wantMore: ordered))
        context.insert(UserSettings())
        try? context.save()
    }
}
