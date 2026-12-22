import XCTest
@testable import Weeks

final class MorningChallengeTests: XCTestCase {
    func testObjectThresholdSitsBetweenTheObjectAndTheRoom() throws {
        XCTAssertEqual(try XCTUnwrap(ObjectMatch.threshold(spread: 0.3, away: 0.7)), 0.5, accuracy: 0.001)
        XCTAssertEqual(ObjectMatch.threshold(spread: 0.6, away: 1.2), ObjectMatch.matchMax)
        XCTAssertNil(ObjectMatch.threshold(spread: 0.5, away: 0.6))
    }

    func testSetupShotsMustBeOfTheSameThing() {
        XCTAssertTrue(ObjectMatch.isSameObject(distances: []))
        XCTAssertTrue(ObjectMatch.isSameObject(distances: [0.9, 0.4]))
        XCTAssertFalse(ObjectMatch.isSameObject(distances: [0.9, 0.8]))
    }

    func testObjectNeedsMatchesInARow() {
        var scan = ObjectScan(goal: 3)
        for distance: Float in [0.4, 0.4, 0.9, 0.4, 0.4] { scan.update(distance: distance, threshold: 0.5) }
        XCTAssertFalse(scan.isComplete)
        scan.update(distance: 0.5, threshold: 0.5)
        XCTAssertTrue(scan.isComplete)
    }

    func testObjectScanKeepsTheStoredNameOfQRScan() {
        XCTAssertEqual(ChallengeKind(rawValue: "qrScan"), .objectScan)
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
