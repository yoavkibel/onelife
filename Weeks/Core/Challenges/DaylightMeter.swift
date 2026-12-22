import Foundation

/// Passes once the camera has seen bright light for a few seconds without a break.
struct DaylightMeter: ChallengeSession {
    /// EXIF brightness, which allows for the camera's exposure. Lit rooms mostly read below this,
    /// and the sky or an open window above it.
    static let threshold = 4.0

    let kind = ChallengeKind.daylight
    /// Seconds.
    let goal: Int
    private(set) var completed = 0
    private(set) var isBright = false
    private var brightSince: Date?

    init(goal: Int = 3) { self.goal = goal }

    mutating func update(brightness: Double, at time: Date) {
        guard !isComplete else { return }
        isBright = brightness >= Self.threshold
        guard isBright else {
            brightSince = nil
            completed = 0
            return
        }
        let start = brightSince ?? time
        brightSince = start
        completed = min(goal, max(0, Int(time.timeIntervalSince(start))))
    }
}
