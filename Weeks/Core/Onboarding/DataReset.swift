import Foundation
import SwiftData

/// Puts the app back to how it was on first launch.
enum DataReset {
    static let pendingKey = "resetPending"

    static func deleteModels(in context: ModelContext) {
        func delete<Model: PersistentModel>(_ type: Model.Type) {
            for object in (try? context.fetch(FetchDescriptor<Model>())) ?? [] { context.delete(object) }
        }
        for type in SchemaV3.models { delete(type) }
    }

    /// Removes one key at a time, so views watching a key hear about it.
    static func clearDefaults(_ defaults: UserDefaults = .standard,
                              domain: String? = Bundle.main.bundleIdentifier) {
        guard let domain, let stored = defaults.persistentDomain(forName: domain) else { return }
        for key in stored.keys { defaults.removeObject(forKey: key) }
    }
}
