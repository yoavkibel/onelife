import Foundation
import CryptoKit

/// The code the user has to scan to get up. Only its hash is kept, since a code can hold anything.
enum ScanCode {
    static let key = "qrCodeHash"

    static func hash(_ payload: String) -> String {
        SHA256.hash(data: Data(payload.utf8)).map { String(format: "%02x", $0) }.joined()
    }

    static func isRegistered(in defaults: UserDefaults = .standard) -> Bool {
        defaults.string(forKey: key) != nil
    }

    static func register(_ payload: String, in defaults: UserDefaults = .standard) {
        defaults.set(hash(payload), forKey: key)
    }

    static func matches(_ payload: String, in defaults: UserDefaults = .standard) -> Bool {
        defaults.string(forKey: key) == hash(payload)
    }
}
