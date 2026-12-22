import Foundation
import Vision

/// The rules for telling the user's object apart from everything else.
/// Distances are between Vision feature prints of two pictures, where 0 is identical.
/// The limits are starting values and still need tuning on real phones.
enum ObjectMatch {
    static let shots = 5
    /// A setup shot further than this from all the earlier ones is of something else.
    static let sameMax: Float = 0.6
    /// How much further the room has to be than the object's own shots are from each other.
    static let margin: Float = 0.15
    /// No morning match is ever looser than this.
    static let matchMax: Float = 0.65

    static func isSameObject(distances: [Float]) -> Bool {
        distances.min().map { $0 <= sameMax } ?? true
    }

    /// Halfway between the object's own variation and the room. Nil when the two are too close to tell apart.
    static func threshold(spread: Float, away: Float) -> Float? {
        guard away - spread >= margin else { return nil }
        return min(matchMax, spread + (away - spread) / 2)
    }
}

/// Passes after several matching frames in a row, so one lucky frame is not enough.
struct ObjectScan: ChallengeSession {
    let kind = ChallengeKind.objectScan
    let goal: Int
    private(set) var completed = 0

    init(goal: Int = 4) { self.goal = goal }

    mutating func update(distance: Float, threshold: Float) {
        guard !isComplete else { return }
        completed = distance <= threshold ? completed + 1 : 0
    }
}

extension VNFeaturePrintObservation {
    /// Pinned, since prints from different revisions cannot be compared.
    static let revision = VNGenerateImageFeaturePrintRequestRevision2

    func distance(to other: VNFeaturePrintObservation) -> Float? {
        var result: Float = 0
        guard (try? computeDistance(&result, to: other)) != nil else { return nil }
        return result
    }
}

/// The object to find in the morning. Only the prints are kept, never a picture.
struct RegisteredObject: Codable {
    static let key = "scanObject"

    let name: String
    let prints: [Data]
    let threshold: Float
    let revision: Int

    var observations: [VNFeaturePrintObservation] {
        prints.compactMap { try? NSKeyedUnarchiver.unarchivedObject(ofClass: VNFeaturePrintObservation.self, from: $0) }
    }

    static func load(from defaults: UserDefaults = .standard) -> RegisteredObject? {
        guard let data = defaults.data(forKey: key),
              let object = try? JSONDecoder().decode(RegisteredObject.self, from: data),
              object.revision == VNFeaturePrintObservation.revision else { return nil }
        return object
    }

    func save(to defaults: UserDefaults = .standard) {
        defaults.set(try? JSONEncoder().encode(self), forKey: Self.key)
    }
}

/// Collects the shots taken at setup: the object a few times, then the room around it.
struct ObjectSetup {
    private(set) var references: [VNFeaturePrintObservation] = []

    var needsRoomShot: Bool { references.count >= ObjectMatch.shots }

    /// False, and nothing kept, if this looks like a different thing from the earlier shots.
    mutating func add(_ print: VNFeaturePrintObservation) -> Bool {
        guard ObjectMatch.isSameObject(distances: references.compactMap(print.distance)) else { return false }
        references.append(print)
        return true
    }

    /// Nil when the object cannot be told apart from the room.
    func finish(name: String, room: VNFeaturePrintObservation) -> RegisteredObject? {
        let spread = references.enumerated()
            .flatMap { index, print in references.dropFirst(index + 1).compactMap(print.distance) }
            .max() ?? 0
        guard let away = references.compactMap(room.distance).min(),
              let threshold = ObjectMatch.threshold(spread: spread, away: away) else { return nil }
        let prints = references.compactMap {
            try? NSKeyedArchiver.archivedData(withRootObject: $0, requiringSecureCoding: true)
        }
        guard prints.count == references.count else { return nil }
        return RegisteredObject(name: name, prints: prints, threshold: threshold,
                                revision: VNFeaturePrintObservation.revision)
    }
}
