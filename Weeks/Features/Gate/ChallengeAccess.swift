import AVFoundation
import CoreMotion

/// Asks for what a challenge needs while it is being chosen, so no prompt appears on a locked morning.
enum ChallengeAccess {
    /// False if access is off, which leaves only the math fallback.
    static func request(for kind: ChallengeKind) async -> Bool {
        switch kind {
        case .pushups, .objectScan, .daylight, .brushTeeth:
            guard AVCaptureDevice.default(for: .video) != nil else { return true }
            return await AVCaptureDevice.requestAccess(for: .video)
        case .walk:
            return await requestMotion()
        case .mathSprint, .sentence:
            return true
        }
    }

    /// There is no call that only asks, so a small query does it.
    private static func requestMotion() async -> Bool {
        guard CMPedometer.isStepCountingAvailable() else { return true }
        let pedometer = CMPedometer()
        await withCheckedContinuation { (continuation: CheckedContinuation<Void, Never>) in
            pedometer.queryPedometerData(from: Date().addingTimeInterval(-60), to: Date()) { @Sendable _, _ in
                // Holds the pedometer until the answer arrives.
                _ = pedometer
                continuation.resume()
            }
        }
        let status = CMPedometer.authorizationStatus()
        return status != .denied && status != .restricted
    }
}
