import FamilyControls
import ManagedSettings

/// Applies the block through Screen Time. Needs the Family Controls capability; without it
/// authorization fails and nothing is blocked.
enum WebBlocker {
    private static let store = ManagedSettingsStore()

    static var isAuthorized: Bool { AuthorizationCenter.shared.authorizationStatus == .approved }

    static func requestAccess() async throws {
        try await AuthorizationCenter.shared.requestAuthorization(for: .individual)
    }

    /// Replaces whatever was blocked before. An empty list removes the block.
    /// The setting stays in force while the app is closed.
    static func apply(_ domains: [String]) {
        guard isAuthorized else { return }
        store.webContent.blockedByFilter = domains.isEmpty
            ? nil
            : .specific(Set(domains.map { WebDomain(domain: $0) }))
    }
}
