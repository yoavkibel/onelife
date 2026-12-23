import SwiftUI
import AVFoundation
import Vision

/// Runs the front camera and reports where the body's joints are in each frame.
// Unchecked: session setup stays on `queue`, and `onJoints` is set before the session starts.
final class PoseCamera: NSObject, AVCaptureVideoDataOutputSampleBufferDelegate, @unchecked Sendable {
    enum Status { case starting, running, denied, unavailable }

    let session = AVCaptureSession()
    /// Called on the main thread, in pixels from the bottom left. Empty when no one is seen.
    var onJoints: (([VNHumanBodyPoseObservation.JointName: CGPoint]) -> Void)?
    private let queue = DispatchQueue(label: "weeks.pose")

    func start() async -> Status {
        // Checked first, so a device without a camera is never asked for permission.
        guard AVCaptureDevice.default(.builtInWideAngleCamera, for: .video, position: .front) != nil else {
            return .unavailable
        }
        guard await AVCaptureDevice.requestAccess(for: .video) else { return .denied }
        return await withCheckedContinuation { continuation in
            queue.async { continuation.resume(returning: self.configure()) }
        }
    }

    func stop() {
        queue.async { self.session.stopRunning() }
    }

    private func configure() -> Status {
        if session.inputs.isEmpty {
            guard let device = AVCaptureDevice.default(.builtInWideAngleCamera, for: .video, position: .front),
                  let input = try? AVCaptureDeviceInput(device: device),
                  session.canAddInput(input) else { return .unavailable }
            let output = AVCaptureVideoDataOutput()
            output.alwaysDiscardsLateVideoFrames = true
            output.setSampleBufferDelegate(self, queue: queue)
            session.beginConfiguration()
            defer { session.commitConfiguration() }
            session.addInput(input)
            guard session.canAddOutput(output) else { return .unavailable }
            session.addOutput(output)
            // Deliver upright (portrait) frames.
            if let connection = output.connection(with: .video), connection.isVideoRotationAngleSupported(90) {
                connection.videoRotationAngle = 90
            }
        }
        // startRunning must come after the configuration is committed.
        queue.async { self.session.startRunning() }
        return .running
    }

    func captureOutput(_ output: AVCaptureOutput, didOutput sampleBuffer: CMSampleBuffer, from connection: AVCaptureConnection) {
        guard let buffer = CMSampleBufferGetImageBuffer(sampleBuffer) else { return }
        let request = VNDetectHumanBodyPoseRequest()
        try? VNImageRequestHandler(cvPixelBuffer: buffer).perform([request])
        let joints = Self.joints(request.results?.first, width: CGFloat(CVPixelBufferGetWidth(buffer)),
                                 height: CGFloat(CVPixelBufferGetHeight(buffer)))
        DispatchQueue.main.async { self.onJoints?(joints) }
    }

    /// Vision's points are 0...1 on each axis, so they are scaled to pixels before anything is measured.
    private static func joints(_ body: VNHumanBodyPoseObservation?, width: CGFloat,
                               height: CGFloat) -> [VNHumanBodyPoseObservation.JointName: CGPoint] {
        guard let points = try? body?.recognizedPoints(.all) else { return [:] }
        return points.filter { $0.value.confidence > 0.3 }
            .mapValues { CGPoint(x: $0.location.x * width, y: $0.location.y * height) }
    }
}

struct CameraPreview: UIViewRepresentable {
    let session: AVCaptureSession
    var gravity = AVLayerVideoGravity.resizeAspect

    final class PreviewView: UIView {
        override class var layerClass: AnyClass { AVCaptureVideoPreviewLayer.self }
    }

    func makeUIView(context: Context) -> PreviewView {
        let view = PreviewView()
        let layer = view.layer as? AVCaptureVideoPreviewLayer
        layer?.session = session
        layer?.videoGravity = gravity
        return view
    }

    func updateUIView(_ view: PreviewView, context: Context) {}
}
