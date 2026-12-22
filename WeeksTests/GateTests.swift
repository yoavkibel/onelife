import XCTest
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

final class TimedTaskTests: XCTestCase {
    func testCompletesAtTheGoalAndStops() {
        var task = TimedTask.brushTeeth
        task.tick(119)
        XCTAssertFalse(task.isComplete)
        task.tick(5)
        XCTAssertTrue(task.isComplete)
        XCTAssertEqual(task.remaining, 0)
    }
}
