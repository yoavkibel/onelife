import AVFoundation
import ImageIO
import Vision

/// Runs the back camera for one of two things: recognizing an object, or measuring how bright the view is.
/// No frame is kept.
// Unchecked: session setup stays on `queue`, and the callbacks are set before the session starts.
final class ChallengeCamera: NSObject, AVCaptureVideoDataOutputSampleBufferDelegate, @unchecked Sendable {
    enum Reading { case object, brightness }

    let session = AVCaptureSession()
    /// Both are called on the main thread.
    /// About three times a second.
    var onPrint: ((VNFeaturePrintObservation) -> Void)?
    var onBrightness: ((Double) -> Void)?
    private let queue = DispatchQueue(label: "weeks.challenge-camera")
    /// Both only touched on `queue`.
    private var reading = Reading.brightness
    private var lastPrint = CMTime.zero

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
            let output = AVCaptureVideoDataOutput()
            output.alwaysDiscardsLateVideoFrames = true
            output.setSampleBufferDelegate(self, queue: queue)
            guard session.canAddOutput(output) else { return .unavailable }
            session.addOutput(output)
            // Deliver upright (portrait) frames.
            if let connection = output.connection(with: .video), connection.isVideoRotationAngleSupported(90) {
                connection.videoRotationAngle = 90
            }
            self.reading = reading
        }
        // startRunning must come after the configuration is committed.
        queue.async { self.session.startRunning() }
        return .running
    }

    func captureOutput(_ output: AVCaptureOutput, didOutput sampleBuffer: CMSampleBuffer,
                       from connection: AVCaptureConnection) {
        switch reading {
        case .brightness: readBrightness(sampleBuffer)
        case .object: readPrint(sampleBuffer)
        }
    }

    private func readBrightness(_ sampleBuffer: CMSampleBuffer) {
        let exif = CMGetAttachment(sampleBuffer, key: kCGImagePropertyExifDictionary, attachmentModeOut: nil)
        guard let brightness = (exif as? [CFString: Any])?[kCGImagePropertyExifBrightnessValue] as? Double
        else { return }
        DispatchQueue.main.async { self.onBrightness?(brightness) }
    }

    private func readPrint(_ sampleBuffer: CMSampleBuffer) {
        let time = CMSampleBufferGetPresentationTimeStamp(sampleBuffer)
        guard CMTimeGetSeconds(time - lastPrint) >= 0.33,
              let buffer = CMSampleBufferGetImageBuffer(sampleBuffer) else { return }
        lastPrint = time
        let request = VNGenerateImageFeaturePrintRequest()
        request.revision = VNFeaturePrintObservation.revision
        // The middle square, which is what the frame on screen surrounds.
        request.imageCropAndScaleOption = .centerCrop
        try? VNImageRequestHandler(cvPixelBuffer: buffer).perform([request])
        guard let print = request.results?.first as? VNFeaturePrintObservation else { return }
        DispatchQueue.main.async { self.onPrint?(print) }
    }
}
