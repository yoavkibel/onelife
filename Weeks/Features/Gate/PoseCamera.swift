import SwiftUI
import AVFoundation
import Vision

/// Runs the front camera and reports an elbow angle per frame, or nil when no one is in a pushup position.
// Unchecked: session setup stays on `queue`, and `onReading` is set before the session starts.
final class PoseCamera: NSObject, AVCaptureVideoDataOutputSampleBufferDelegate, @unchecked Sendable {
    enum Status { case starting, running, denied, unavailable }

    let session = AVCaptureSession()
    /// Called on the main thread.
    var onReading: ((Double?) -> Void)?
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
        let angle = request.results?.first.flatMap {
            Self.elbowAngle($0, width: CGFloat(CVPixelBufferGetWidth(buffer)), height: CGFloat(CVPixelBufferGetHeight(buffer)))
        }
        DispatchQueue.main.async { self.onReading?(angle) }
    }

    /// Uses whichever side of the body the camera sees.
    private static func elbowAngle(_ body: VNHumanBodyPoseObservation, width: CGFloat, height: CGFloat) -> Double? {
        typealias Joint = VNHumanBodyPoseObservation.JointName
        let sides: [(Joint, Joint, Joint, Joint)] = [
            (.leftShoulder, .leftElbow, .leftWrist, .leftHip),
            (.rightShoulder, .rightElbow, .rightWrist, .rightHip),
        ]
        for (s, e, w, h) in sides {
            // Vision's points are 0...1 on each axis, so scale them to pixels before measuring angles.
            let points = [s, e, w, h].compactMap { name -> CGPoint? in
                guard let p = try? body.recognizedPoint(name), p.confidence > 0.3 else { return nil }
                return CGPoint(x: p.location.x * width, y: p.location.y * height)
            }
            guard points.count == 4, PushupCounter.isTorsoLevel(shoulder: points[0], hip: points[3]) else { continue }
            return PushupCounter.angle(shoulder: points[0], elbow: points[1], wrist: points[2])
        }
        return nil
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
