import Foundation
import CoreGraphics
import Vision

/// Counts pushups from the elbow angle: bend past `downAngle`, then straighten past `upAngle`.
/// The gap between the two stops a wobble near one threshold from counting twice.
struct PushupCounter: ChallengeSession {
    static let downAngle = 100.0
    static let upAngle = 150.0

    let kind = ChallengeKind.pushups
    let goal: Int
    private(set) var completed = 0
    private(set) var isDown = false
    private var hasStartedUp = false

    init(goal: Int = 10) { self.goal = goal }

    /// Feed one camera reading. Pass nil when no pushup position is visible.
    mutating func update(elbowAngle: Double?) {
        guard !isComplete else { return }
        guard let angle = elbowAngle else {
            // Losing sight of the body abandons the rep in progress.
            isDown = false
            hasStartedUp = false
            return
        }
        if angle >= Self.upAngle {
            if isDown { completed += 1 }
            isDown = false
            hasStartedUp = true
        } else if angle <= Self.downAngle, hasStartedUp {
            isDown = true
        }
    }

    /// The elbow angle of whichever side is seen in a pushup position, or nil.
    static func elbowAngle(in joints: [VNHumanBodyPoseObservation.JointName: CGPoint]) -> Double? {
        typealias Joint = VNHumanBodyPoseObservation.JointName
        let sides: [(Joint, Joint, Joint, Joint)] = [
            (.leftShoulder, .leftElbow, .leftWrist, .leftHip),
            (.rightShoulder, .rightElbow, .rightWrist, .rightHip),
        ]
        for (s, e, w, h) in sides {
            guard let shoulder = joints[s], let elbow = joints[e], let wrist = joints[w], let hip = joints[h],
                  isTorsoLevel(shoulder: shoulder, hip: hip) else { continue }
            return angle(shoulder: shoulder, elbow: elbow, wrist: wrist)
        }
        return nil
    }

    /// The angle at `elbow`, in degrees, from three points in the same units on both axes.
    static func angle(shoulder: CGPoint, elbow: CGPoint, wrist: CGPoint) -> Double {
        let a = atan2(shoulder.y - elbow.y, shoulder.x - elbow.x)
        let b = atan2(wrist.y - elbow.y, wrist.x - elbow.x)
        let degrees = abs(a - b) * 180 / .pi
        return degrees > 180 ? 360 - degrees : degrees
    }

    /// Whether the torso is closer to level than upright, so arm curls while standing don't count.
    static func isTorsoLevel(shoulder: CGPoint, hip: CGPoint) -> Bool {
        abs(shoulder.x - hip.x) > abs(shoulder.y - hip.y)
    }
}
