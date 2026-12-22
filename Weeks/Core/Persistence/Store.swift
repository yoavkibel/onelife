import Foundation
import SwiftData

typealias UserProfile = SchemaV2.UserProfile
typealias UserSettings = SchemaV2.UserSettings
typealias ChallengeResult = SchemaV2.ChallengeResult
typealias WeekEntry = SchemaV2.WeekEntry
typealias Moment = SchemaV3.Moment
typealias PauseRule = SchemaV3.PauseRule
typealias PauseEvent = SchemaV3.PauseEvent
typealias PlannedWeek = SchemaV3.PlannedWeek
typealias WeekReview = SchemaV3.WeekReview
typealias LifeChapter = SchemaV3.LifeChapter

/// Each new schema version adds a stage here.
enum Migrations: SchemaMigrationPlan {
    static var schemas: [any VersionedSchema.Type] { [SchemaV1.self, SchemaV2.self, SchemaV3.self] }
    static var stages: [MigrationStage] {
        [.lightweight(fromVersion: SchemaV1.self, toVersion: SchemaV2.self),
         .lightweight(fromVersion: SchemaV2.self, toVersion: SchemaV3.self)]
    }
}

enum Store {
    /// The app's container, so a Shortcuts action reads the same data as the screens.
    @MainActor static var shared: ModelContainer?

    static func container(_ configuration: ModelConfiguration = ModelConfiguration()) throws -> ModelContainer {
        try ModelContainer(for: Schema(versionedSchema: SchemaV3.self),
                           migrationPlan: Migrations.self,
                           configurations: configuration)
    }
}
