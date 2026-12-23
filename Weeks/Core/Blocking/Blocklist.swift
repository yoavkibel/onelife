import Foundation

/// The websites to block. Stored as one newline-separated string so `@AppStorage` can hold it.
struct Blocklist: Equatable {
    enum Mode: String, CaseIterable, Identifiable {
        case untilChallenge, always
        var id: String { rawValue }
        var title: String { self == .always ? "Always" : "Until challenge" }
    }

    static let storageKey = "blockedDomains"
    static let enabledKey = "websiteBlockingEnabled"
    static let modeKey = "websiteBlockingMode"

    static let suggestions = ["instagram.com", "tiktok.com", "youtube.com", "x.com", "reddit.com", "facebook.com"]
    /// Screen Time accepts at most this many domains in a web filter.
    static let limit = 50

    private(set) var domains: [String]

    init(stored: String = "") {
        domains = stored.split(separator: "\n").map(String.init)
    }

    var stored: String { domains.joined(separator: "\n") }

    /// Adds what the user typed. Returns false if it is not a website address or the list is full.
    @discardableResult
    mutating func add(_ input: String) -> Bool {
        guard let domain = Self.domain(from: input) else { return false }
        if domains.contains(domain) { return true }
        guard domains.count < Self.limit else { return false }
        domains.append(domain)
        return true
    }

    mutating func remove(_ domain: String) {
        domains.removeAll { $0 == domain }
    }

    /// "https://www.Instagram.com/reels?x=1" -> "instagram.com"
    static func domain(from input: String) -> String? {
        var text = input.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        if !text.contains("://") { text = "https://" + text }
        guard var host = URLComponents(string: text)?.host else { return nil }
        if host.hasPrefix("www.") { host.removeFirst(4) }

        let labels = host.split(separator: ".", omittingEmptySubsequences: false)
        let allowed = CharacterSet(charactersIn: "abcdefghijklmnopqrstuvwxyz0123456789-")
        guard labels.count >= 2,
              labels.allSatisfy({ !$0.isEmpty && $0.unicodeScalars.allSatisfy(allowed.contains) }),
              labels.last?.contains(where: \.isLetter) == true else { return nil }
        return host
    }

    /// What a listed site's row says. It must not claim a block that isn't in force.
    static func status(enabled: Bool, authorized: Bool, mode: Mode, gateEnabled: Bool) -> String {
        if !authorized { return "Not blocked · needs Screen Time" }
        if !enabled { return "Not blocked · switched off" }
        if mode == .always { return "Always blocked" }
        return gateEnabled ? "Blocked until your challenge" : "Not blocked · morning gate is off"
    }

    /// The domains that should be blocked right now.
    func active(enabled: Bool, mode: Mode, gateLocked: Bool) -> [String] {
        enabled && (mode == .always || gateLocked) ? domains : []
    }
}
