import SwiftData
import XCTest
@testable import Weeks

final class PauseRulesTests: XCTestCase {
    private let calendar = Calendar.current
    private let off = WindDown(isEnabled: false)

    private func at(_ hour: Int, _ minute: Int = 0) -> Date {
        calendar.date(from: DateComponents(year: 2026, month: 6, day: 10, hour: hour, minute: minute))!
    }

    private func defaults() -> UserDefaults {
        let name = "PauseRulesTests-\(UUID().uuidString)"
        addTeardownBlock { UserDefaults.standard.removePersistentDomain(forName: name) }
        return UserDefaults(suiteName: name)!
    }

    func testWindDownRunsPastMidnight() {
        let quiet = WindDown(start: 22 * 60 + 30, end: 7 * 60)
        for date in [at(22, 30), at(23, 59), at(0), at(6, 59)] { XCTAssertTrue(quiet.contains(date)) }
        for date in [at(22, 29), at(7), at(12)] { XCTAssertFalse(quiet.contains(date)) }
        XCTAssertFalse(off.contains(at(23)))
        XCTAssertEqual(quiet.minutesUntilStart(from: at(22, 20)), 10)
    }

    func testStandingFollowsTheLimitAndWindDown() {
        func standing(limit: Int, used: Int, ask: Bool = true, windDown: WindDown? = nil, now: Date) -> PauseStanding {
            .current(limit: limit, used: used, askToOwnIt: ask, windDown: windDown ?? off, now: now)
        }
        XCTAssertEqual(standing(limit: 0, used: 500, now: at(12)), .open(maxMinutes: 20))
        XCTAssertEqual(standing(limit: 45, used: 40, now: at(12)), .open(maxMinutes: 5))
        XCTAssertEqual(standing(limit: 45, used: 45, now: at(12)), .ownIt(minutes: 5))
        XCTAssertEqual(standing(limit: 45, used: 45, ask: false, now: at(12)), .closedForToday)
        XCTAssertEqual(standing(limit: 0, used: 0, windDown: WindDown(), now: at(22, 22)), .open(maxMinutes: 8))
        XCTAssertEqual(standing(limit: 0, used: 0, windDown: WindDown(), now: at(23)), .windDown)
    }

    func testAnAllowanceStopsTheNextInterruptionUntilItRunsOut() {
        let allowances = PauseAllowances(defaults: defaults())
        let rules = [PauseRule(name: "Instagram"), PauseRule(name: "YouTube", isEnabled: false)]
        func interrupts(_ app: String, _ now: Date) -> Bool {
            PauseApps.shouldInterrupt(app, rules: rules, allowances: allowances, now: now)
        }
        XCTAssertTrue(interrupts(" instagram ", at(12)))
        XCTAssertFalse(interrupts("YouTube", at(12)))
        XCTAssertFalse(interrupts("Reddit", at(12)))

        allowances.grant("Instagram", minutes: 5, now: at(12))
        XCTAssertFalse(interrupts("instagram", at(12, 4)))
        XCTAssertTrue(interrupts("Instagram", at(12, 5)))

        allowances.grant("Instagram", minutes: 5, now: at(13))
        allowances.revoke("Instagram")
        XCTAssertTrue(interrupts("Instagram", at(13, 1)))
    }

    @MainActor
    func testAddingAppsIgnoresBlanksAndRepeats() throws {
        let container = try Store.container(ModelConfiguration(isStoredInMemoryOnly: true))
        let context = container.mainContext
        XCTAssertTrue(PauseApps.add(" instagram ", to: context))
        XCTAssertFalse(PauseApps.add("Instagram", to: context))
        XCTAssertFalse(PauseApps.add("  ", to: context))
        XCTAssertEqual(try context.fetch(FetchDescriptor<PauseRule>()).map(\.name), ["Instagram"])
    }

    func testCountsComeFromTodaysEvents() {
        let yesterday = calendar.date(byAdding: .day, value: -1, to: at(12))!
        let events = [PauseEvent(date: at(9), appName: "Instagram", outcome: .opened, minutes: 5),
                      PauseEvent(date: at(10), appName: "TikTok", outcome: .opened, minutes: 7),
                      PauseEvent(date: yesterday, appName: "Instagram", outcome: .opened, minutes: 30)]
        XCTAssertEqual(PauseHistory.minutesAllowed("instagram", events: events, now: at(12)), 5)
        XCTAssertEqual(PauseHistory.daily(events.map(\.date), days: 3, now: at(12)), [0, 1, 2])
    }

    func testIdeasFollowWhatTheUserWantsMoreOf() {
        XCTAssertEqual(PauseIdea.ideas(for: ["Family", "Movement"]).map(\.goal), ["Family", "Movement"])
        XCTAssertEqual(PauseIdea.ideas(for: []).count, 3)
        XCTAssertEqual(PauseIdea.ideas(for: WantMore.options).count, 3)
    }
}
