import SwiftUI
import SwiftData

@main
struct WeeksApp: App {
    private let container: ModelContainer

    init() {
        do {
            container = try Store.container()
        } catch {
            // Stop rather than delete or replace a store we cannot read.
            fatalError("Could not open the data store: \(error)")
        }
    }

    var body: some Scene {
        WindowGroup {
            RootView()
                .preferredColorScheme(.light)
        }
        .modelContainer(container)
    }
}
