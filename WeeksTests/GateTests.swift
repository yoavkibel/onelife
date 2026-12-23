import XCTest
import Vision
@testable import Weeks

private let utc: Calendar = {
    var c = Calendar(identifier: .gregorian)
    c.timeZone = TimeZone(identifier: "UTC")!
    return c
}()

private func date(_ d: Int, _ h: Int, _ min: Int = 0) -> Date {
    utc.date(from: DateComponents(year: 2026, month: 6, day: d, hour: h, minute: min))!
}

final class MorningGateTests: XCTestCase {
    private func locked(_ now: Date, attempts: [Date] = []) -> Bool {
        MorningGate.isLocked(wakeMinutes: 7 * 60 + 30, attempts: attempts, now: now, calendar: utc)
    }

    func testLocksAtWakeTime() {
        XCTAssertFalse(locked(date(10, 7, 29)))
        XCTAssertTrue(locked(date(10, 7, 30)))
    }

    func testAnAttemptTodayUnlocksButYesterdaysDoesNot() {
        XCTAssertFalse(locked(date(10, 9), attempts: [date(10, 8)]))
        XCTAssertTrue(locked(date(10, 9), attempts: [date(9, 8)]))
    }
}

final class PushupCounterTests: XCTestCase {
    private func count(_ angles: [Double?]) -> Int {
        var counter = PushupCounter(goal: 10)
        angles.forEach { counter.update(elbowAngle: $0) }
        return counter.completed
    }

    func testFullRepsCount() {
        XCTAssertEqual(count([170, 80, 170, 90, 160]), 2)
    }

    func testHalfRepsAndWobblesDoNotCount() {
        XCTAssertEqual(count([170, 120, 170, 130, 170]), 0)
        XCTAssertEqual(count([170, 95, 105, 95, 120, 95]), 0)
    }

    func testStartingAtTheBottomDoesNotCount() {
        XCTAssertEqual(count([80, 170]), 0)
    }

    func testLosingTheBodyDropsTheRep() {
        XCTAssertEqual(count([170, 80, nil, 170]), 0)
    }

    func testAngleAndTorso() {
        XCTAssertEqual(PushupCounter.angle(shoulder: CGPoint(x: 0, y: 1), elbow: .zero, wrist: CGPoint(x: 1, y: 0)), 90, accuracy: 1e-9)
        XCTAssertEqual(PushupCounter.angle(shoulder: CGPoint(x: -1, y: 0), elbow: .zero, wrist: CGPoint(x: 1, y: 0)), 180, accuracy: 1e-9)
        XCTAssertTrue(PushupCounter.isTorsoLevel(shoulder: .zero, hip: CGPoint(x: 5, y: 1)))
        XCTAssertFalse(PushupCounter.isTorsoLevel(shoulder: .zero, hip: CGPoint(x: 1, y: 5)))
    }
}

final class BrushDetectorTests: XCTestCase {
    private let start = Date(timeIntervalSince1970: 0)

    /// Half a second apart. `x` is where the wrist is from the nose.
    private func run(_ detector: inout BrushDetector, _ xs: [CGFloat?], from first: Int = 0, isLeft: Bool = false) {
        for (index, x) in xs.enumerated() {
            let reading = x.map {
                BrushDetector.Reading(isLeft: isLeft, wrist: CGPoint(x: $0, y: -0.4), mouthDistance: 0.3)
            }
            detector.update(reading, at: start + Double(first + index) * 0.5)
        }
    }

    private func strokes(_ count: Int) -> [CGFloat?] { (0..<count).map { $0.isMultiple(of: 2) ? 0.1 : 0.2 } }

    func testMovingHandEarnsTimeAndAStillOneDoesNot() {
        var moving = BrushDetector(goal: 10), still = BrushDetector(goal: 10)
        run(&moving, strokes(9))
        run(&still, Array(repeating: 0.1, count: 9))
        XCTAssertEqual(moving.completed, 4)
        XCTAssertEqual(still.completed, 0)
    }

    func testElectricBrushNeedsNoMovement() {
        var detector = BrushDetector(electric: true, goal: 2)
        run(&detector, Array(repeating: 0.1, count: 5))
        XCTAssertTrue(detector.isComplete)
    }

    func testAPauseKeepsWhatWasEarned() {
        var detector = BrushDetector(goal: 60)
        run(&detector, strokes(9))
        run(&detector, [nil, nil], from: 9)
        XCTAssertEqual(detector.completed, 4)
        XCTAssertFalse(detector.isBrushing)
    }

    func testAStallAddsAtMostHalfASecond() {
        var detector = BrushDetector(electric: true, goal: 60)
        run(&detector, [0.1])
        run(&detector, [0.1], from: 100)
        XCTAssertEqual(detector.completed, 0)
    }

    func testChangingHandsIsNotAStroke() {
        var detector = BrushDetector(goal: 60)
        run(&detector, [0.1])
        run(&detector, [-0.1], from: 1, isLeft: true)
        XCTAssertFalse(detector.isBrushing)
    }

    func testReadsTheHandByTheMouth() throws {
        let joints: [VNHumanBodyPoseObservation.JointName: CGPoint] = [
            .nose: CGPoint(x: 500, y: 1000), .leftShoulder: CGPoint(x: 700, y: 600),
            .rightShoulder: CGPoint(x: 300, y: 600), .rightWrist: CGPoint(x: 500, y: 900),
            .leftWrist: CGPoint(x: 800, y: 200),
        ]
        let reading = try XCTUnwrap(BrushDetector.reading(from: joints))
        XCTAssertFalse(reading.isLeft)
        XCTAssertEqual(reading.mouthDistance, 0.1, accuracy: 0.001)
        XCTAssertNil(BrushDetector.reading(from: joints.filter { $0.key != .nose }))
    }
}
