import Foundation
import SwiftData

typealias UserProfile = SchemaV2.UserProfile
typealias UserSettings = SchemaV2.UserSettings
typealias ChallengeResult = SchemaV2.ChallengeResult
typealias WeekEntry = SchemaV2.WeekEntry

/// Each new schema version adds a stage here.
enum Migrations: SchemaMigrationPlan {
    static var schemas: [any VersionedSchema.Type] { [SchemaV1.self, SchemaV2.self] }
    static var stages: [MigrationStage] {
        [.lightweight(fromVersion: SchemaV1.self, toVersion: SchemaV2.self)]
    }
}

enum Store {
    static func container(_ configuration: ModelConfiguration = ModelConfiguration()) throws -> ModelContainer {
        try ModelContainer(for: Schema(versionedSchema: SchemaV2.self),
                           migrationPlan: Migrations.self,
                           configurations: configuration)
    }
}
