import XCTest
import SwiftData
@testable import Weeks

final class JournalTests: XCTestCase {
    func testOnlyDeclinedOpensCountAsTimeTakenBack() {
        XCTAssertEqual(PauseStats.minutesTakenBack([.chose, .closed, .opened]), 2 * PauseStats.minutesPerChoice)
    }

    func testGoalProgressCountsItsOwnMomentsAndUnassignedOnesOfItsKind() {
        let moments: [(kind: MomentKind, goal: String?)] = [
            (.reachedOut, "Family"), (.reachedOut, nil), (.moved, nil),
        ]
        XCTAssertEqual(Goals.progress(for: "Family", moments: moments), 2)
        XCTAssertEqual(Goals.progress(for: "Friendships", moments: moments), 1)
        XCTAssertEqual(Goals.progress(for: "Reading", moments: moments), 0)
    }

    func testAnUnreviewedWeekReadsAsAutopilot() {
        XCTAssertEqual(WeekFeel(feeling: nil), .autopilot)
        XCTAssertEqual(WeekFeel(feeling: 3), .okay)
        XCTAssertEqual(WeekFeel(feeling: 5), .full)
    }

    @MainActor
    func testVersionTwoStoreOpensAndTakesNewModels() throws {
        let folder = FileManager.default.temporaryDirectory.appending(path: UUID().uuidString)
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: folder) }
        let url = folder.appending(path: "test.store")
        do {
            let old = try ModelContainer(for: Schema(versionedSchema: SchemaV2.self),
                                         configurations: ModelConfiguration(url: url))
            old.mainContext.insert(WeekEntry(startDay: 20260101, note: "kept"))
            try old.mainContext.save()
        }
        let new = try Store.container(ModelConfiguration(url: url))
        XCTAssertEqual(try new.mainContext.fetch(FetchDescriptor<WeekEntry>()).first?.note, "kept")
        new.mainContext.insert(Moment(kind: .moved, title: "Walk", detail: ""))
        try new.mainContext.save()
        XCTAssertEqual(try new.mainContext.fetchCount(FetchDescriptor<Moment>()), 1)
    }
}

final class WeekKeyTests: XCTestCase {
    func testAWeekKeySurvivesAChangeOfTimeZone() {
        var newYork = Calendar(identifier: .gregorian)
        newYork.timeZone = TimeZone(identifier: "America/New_York")!
        var losAngeles = newYork
        losAngeles.timeZone = TimeZone(identifier: "America/Los_Angeles")!
        let birth = newYork.date(from: DateComponents(year: 2000, month: 3, day: 10))!

        let key = LifeMath.weekKey(week: 100, birthdate: birth, calendar: losAngeles)
        XCTAssertEqual(LifeMath.weekIndex(dayKey: key, birthdate: birth, calendar: newYork), 100)
    }

    func testBestStreakFollowsTheSameGraceRuleAsTheCurrentOne() {
        let start = Date(timeIntervalSince1970: 1_700_000_000)
        let days = [0, 1, 3, 8, 9].map { start.addingTimeInterval(Double($0) * 86_400) }
        XCTAssertEqual(Streak.best(successes: days), 3)
    }
}
