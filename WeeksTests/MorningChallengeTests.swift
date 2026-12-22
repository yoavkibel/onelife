import XCTest
@testable import Weeks

final class MorningChallengeTests: XCTestCase {
    func testOnlyTheRegisteredCodeMatches() {
        let defaults = UserDefaults(suiteName: #function)!
        defaults.removePersistentDomain(forName: #function)
        XCTAssertFalse(ScanCode.isRegistered(in: defaults))
        XCTAssertFalse(ScanCode.matches("bathroom", in: defaults))

        ScanCode.register("bathroom", in: defaults)
        XCTAssertTrue(ScanCode.matches("bathroom", in: defaults))
        XCTAssertFalse(ScanCode.matches("bedroom", in: defaults))
        XCTAssertNotEqual(defaults.string(forKey: ScanCode.key), "bathroom")
        defaults.removePersistentDomain(forName: #function)
    }

    func testWalkCountsUpToItsGoal() {
        var walk = StepWalk(goal: 100)
        walk.update(steps: 40)
        walk.update(steps: 30)
        XCTAssertEqual(walk.completed, 40)
        walk.update(steps: 130)
        XCTAssertEqual(walk.completed, 100)
        XCTAssertTrue(walk.isComplete)
    }

    func testDaylightNeedsUnbrokenSeconds() {
        let start = Date(timeIntervalSince1970: 0)
        var meter = DaylightMeter(goal: 3)
        meter.update(brightness: 8, at: start)
        meter.update(brightness: 8, at: start + 2)
        XCTAssertFalse(meter.isComplete)
        meter.update(brightness: 1, at: start + 2.5)
        meter.update(brightness: 8, at: start + 3)
        meter.update(brightness: 8, at: start + 5)
        XCTAssertFalse(meter.isComplete)
        meter.update(brightness: 8, at: start + 6)
        XCTAssertTrue(meter.isComplete)
    }

    func testSentenceNeedsThreeWords() {
        XCTAssertFalse(DaySentence.isEnough("  call mum "))
        XCTAssertFalse(DaySentence.isEnough("1 2 3"))
        XCTAssertTrue(DaySentence.isEnough("Call Mum today"))
        XCTAssertEqual(DaySentence.cleaned(" Call\nMum   today "), "Call Mum today")
    }

    func testDifficultyFallsBackToMedium() {
        XCTAssertEqual(MathSprint.Difficulty(stored: "easy"), .easy)
        XCTAssertEqual(MathSprint.Difficulty(stored: "hard"), .hard)
        XCTAssertEqual(MathSprint.Difficulty(stored: nil), .medium)
    }

    func testEveryChallengeCanBeChosen() {
        XCTAssertEqual(Set(ChallengeKind.available), Set(ChallengeKind.allCases))
    }
}
