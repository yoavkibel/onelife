import XCTest
import SwiftData
@testable import Weeks

private let utc: Calendar = {
    var c = Calendar(identifier: .gregorian)
    c.timeZone = TimeZone(identifier: "UTC")!
    return c
}()

private func date(_ y: Int, _ m: Int, _ d: Int) -> Date {
    utc.date(from: DateComponents(year: y, month: m, day: d, hour: 12))!
}

@MainActor
final class MigrationTests: XCTestCase {
    func testVersionOneStoreOpensWithItsData() throws {
        let folder = FileManager.default.temporaryDirectory.appending(path: UUID().uuidString)
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: folder) }
        let url = folder.appending(path: "test.store")

        do {
            let old = try ModelContainer(for: Schema(versionedSchema: SchemaV1.self),
                                         configurations: ModelConfiguration(url: url))
            old.mainContext.insert(SchemaV1.UserProfile(birthdate: date(2000, 1, 1), lifespanYears: 85,
                                                        sleepHours: 7, workHours: 9, commuteHours: 2,
                                                        eatingHours: 1, phoneHours: 3, wantMore: ["reading"]))
            try old.mainContext.save()
        }

        let new = try Store.container(ModelConfiguration(url: url))
        let profile = try XCTUnwrap(new.mainContext.fetch(FetchDescriptor<UserProfile>()).first)
        XCTAssertEqual(profile.lifespanYears, 85)
        XCTAssertEqual(profile.wantMore, ["reading"])
        XCTAssertNil(profile.planData)
        XCTAssertEqual(profile.plan.base.weekday.hours(for: .work), 9)
    }
}
