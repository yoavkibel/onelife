import AVFoundation
import ImageIO

/// Runs the back camera for one of two things: reading QR codes, or measuring how bright the view is.
/// No frame is kept.
// Unchecked: session setup stays on `queue`, and the callbacks are set before the session starts.
final class ChallengeCamera: NSObject, AVCaptureMetadataOutputObjectsDelegate,
                             AVCaptureVideoDataOutputSampleBufferDelegate, @unchecked Sendable {
    enum Reading { case code, brightness }

    let session = AVCaptureSession()
    /// Both are called on the main thread.
    var onCode: ((String) -> Void)?
    var onBrightness: ((Double) -> Void)?
    private let queue = DispatchQueue(label: "weeks.challenge-camera")

    func start(_ reading: Reading) async -> PoseCamera.Status {
        // Checked first, so a device without a camera is never asked for permission.
        guard AVCaptureDevice.default(.builtInWideAngleCamera, for: .video, position: .back) != nil else {
            return .unavailable
        }
        guard await AVCaptureDevice.requestAccess(for: .video) else { return .denied }
        return await withCheckedContinuation { continuation in
            queue.async { continuation.resume(returning: self.configure(reading)) }
        }
    }

    func stop() {
        queue.async { self.session.stopRunning() }
    }

    private func configure(_ reading: Reading) -> PoseCamera.Status {
        if session.inputs.isEmpty {
            guard let device = AVCaptureDevice.default(.builtInWideAngleCamera, for: .video, position: .back),
                  let input = try? AVCaptureDeviceInput(device: device),
                  session.canAddInput(input) else { return .unavailable }
            session.beginConfiguration()
            defer { session.commitConfiguration() }
            session.addInput(input)
            switch reading {
            case .code:
                let output = AVCaptureMetadataOutput()
                guard session.canAddOutput(output) else { return .unavailable }
                session.addOutput(output)
                guard output.availableMetadataObjectTypes.contains(.qr) else { return .unavailable }
                output.metadataObjectTypes = [.qr]
                output.setMetadataObjectsDelegate(self, queue: .main)
            case .brightness:
                let output = AVCaptureVideoDataOutput()
                output.alwaysDiscardsLateVideoFrames = true
                output.setSampleBufferDelegate(self, queue: queue)
                guard session.canAddOutput(output) else { return .unavailable }
                session.addOutput(output)
            }
        }
        // startRunning must come after the configuration is committed.
        queue.async { self.session.startRunning() }
        return .running
    }

    func metadataOutput(_ output: AVCaptureMetadataOutput, didOutput objects: [AVMetadataObject],
                        from connection: AVCaptureConnection) {
        guard let code = objects.compactMap({ ($0 as? AVMetadataMachineReadableCodeObject)?.stringValue }).first
        else { return }
        onCode?(code)
    }

    func captureOutput(_ output: AVCaptureOutput, didOutput sampleBuffer: CMSampleBuffer,
                       from connection: AVCaptureConnection) {
        let exif = CMGetAttachment(sampleBuffer, key: kCGImagePropertyExifDictionary, attachmentModeOut: nil)
        guard let brightness = (exif as? [CFString: Any])?[kCGImagePropertyExifBrightnessValue] as? Double
        else { return }
        DispatchQueue.main.async { self.onBrightness?(brightness) }
    }
}
