import Foundation
import CoreGraphics
import Vision

/// Counts the time spent brushing: a hand by the mouth and, with a manual brush, moving.
/// It sees the motion, not the toothbrush.
struct BrushDetector: ChallengeSession {
    /// Where Settings keeps the kind of brush.
    static let electricKey = "electricToothbrush"
    /// Distances are in shoulder widths, so how far away the phone stands does not matter.
    /// All three are starting values and still need tuning on real phones.
    static let mouthBelowNose: CGFloat = 0.15
    static let near: CGFloat = 0.6
    static let minMove: CGFloat = 0.03
    /// How far back to look for movement, in seconds.
    static let window: TimeInterval = 1.5

    /// The hand closest to the mouth in one frame.
    struct Reading: Equatable {
        let isLeft: Bool
        /// The wrist measured from the nose, so that swaying is not movement.
        let wrist: CGPoint
        let mouthDistance: CGFloat
    }

    let kind = ChallengeKind.brushTeeth
    let electric: Bool
    let goal: Int
    private(set) var isBrushing = false
    /// The last two are for the debug readout.
    private(set) var movement: CGFloat = 0
    private(set) var mouthDistance: CGFloat?
    private var earned: TimeInterval = 0
    private var recent: [(time: Date, reading: Reading)] = []
    private var lastTime: Date?

    var completed: Int { min(goal, Int(earned)) }
    var isNearMouth: Bool { !recent.isEmpty }

    init(electric: Bool = false, goal: Int = 120) {
        self.electric = electric
        self.goal = goal
    }

    /// Feed one camera frame. A pause stops the clock and keeps what was earned.
    mutating func update(_ reading: Reading?, at time: Date) {
        guard !isComplete else { return }
        // A stall in the camera cannot add a big jump.
        let elapsed = lastTime.map { min(max(time.timeIntervalSince($0), 0), 0.5) } ?? 0
        lastTime = time
        mouthDistance = reading?.mouthDistance
        guard let reading, reading.mouthDistance <= Self.near else {
            recent = []
            movement = 0
            isBrushing = false
            return
        }
        // Changing hands is a jump, not a brush stroke.
        if recent.last?.reading.isLeft != reading.isLeft { recent = [] }
        recent.append((time, reading))
        recent.removeAll { time.timeIntervalSince($0.time) > Self.window }
        let xs = recent.map(\.reading.wrist.x), ys = recent.map(\.reading.wrist.y)
        movement = hypot(xs.max()! - xs.min()!, ys.max()! - ys.min()!)
        isBrushing = electric || movement >= Self.minMove
        if isBrushing { earned += elapsed }
    }

    /// Joints are in the same units on both axes. Nil without a nose, both shoulders and a wrist.
    static func reading(from joints: [VNHumanBodyPoseObservation.JointName: CGPoint]) -> Reading? {
        guard let nose = joints[.nose],
              let left = joints[.leftShoulder], let right = joints[.rightShoulder] else { return nil }
        let scale = hypot(left.x - right.x, left.y - right.y)
        let middle = CGPoint(x: (left.x + right.x) / 2, y: (left.y + right.y) / 2)
        let neck = hypot(middle.x - nose.x, middle.y - nose.y)
        guard scale > 0, neck > 0 else { return nil }
        // Body pose has no mouth, so it is taken to be just below the nose, toward the shoulders.
        let down = mouthBelowNose * scale / neck
        let mouth = CGPoint(x: nose.x + (middle.x - nose.x) * down, y: nose.y + (middle.y - nose.y) * down)
        let wrists: [(Bool, CGPoint?)] = [(true, joints[.leftWrist]), (false, joints[.rightWrist])]
        return wrists.compactMap { isLeft, wrist in
            wrist.map {
                Reading(isLeft: isLeft, wrist: CGPoint(x: ($0.x - nose.x) / scale, y: ($0.y - nose.y) / scale),
                        mouthDistance: hypot($0.x - mouth.x, $0.y - mouth.y) / scale)
            }
        }
        .min { $0.mouthDistance < $1.mouthDistance }
    }
}
