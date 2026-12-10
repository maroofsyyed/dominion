import AVFoundation
import CoreMedia
import FormEngine
import ImageIO
import os

/// What the pipeline hands to the UI for each processed frame.
struct PipelineOutput: Sendable {
    var frame: PoseFrame?
    var result: FrameResult?
    var timings: FrameTimings
}

/// Per-frame stage timings in milliseconds.
struct FrameTimings: Sendable {
    /// From the moment the sensor captured the frame to the moment the pipeline received it.
    var captureToDelivery: Double
    /// Vision only.
    var pose: Double
    var engine: Double
    /// Capture to result ready for the UI.
    var total: Double
    /// Host time (s) when the result was ready, so the UI can measure the main-thread hop.
    var readyAt: Double
    /// Result ready to main thread, filled in by the UI.
    var hop: Double = 0
}

/// Camera capture, pose detection and the form engine, all on one serial queue.
///
/// Patterns follow Apple's Vision sports-analysis sample: a dedicated capture queue,
/// late frames discarded rather than queued (a stale frame is worse than a skipped one),
/// and Vision running synchronously on the capture queue so there's never a backlog.
final class CameraPipeline: NSObject, AVCaptureVideoDataOutputSampleBufferDelegate, @unchecked Sendable {
    enum SetupError: Error { case noCamera, cannotAddInput, cannotAddOutput, notAuthorized }

    let session = AVCaptureSession()
    private let queue = DispatchQueue(label: "dominion.pipeline", qos: .userInteractive)
    private let output = AVCaptureVideoDataOutput()
    private let detector = VisionPoseDetector()
    private let signposter = OSSignposter(subsystem: "app.dominion", category: "pipeline")

    // Touched only on `queue`.
    private var engine: FormEngine?
    private var position: AVCaptureDevice.Position = .front
    private var isDetecting = true
    private var recorder: TraceRecorder?

    /// Called on the pipeline queue.
    var onOutput: (@Sendable (PipelineOutput) -> Void)?

    func configure(position: AVCaptureDevice.Position = .front) async throws {
        guard await AVCaptureDevice.requestAccess(for: .video) else { throw SetupError.notAuthorized }
        try await withCheckedThrowingContinuation { (continuation: CheckedContinuation<Void, Error>) in
            queue.async {
                do {
                    try self.configureSession(position: position)
                    continuation.resume()
                } catch {
                    continuation.resume(throwing: error)
                }
            }
        }
    }

    func setExercise(_ spec: ExerciseSpec) {
        queue.async { self.engine = FormEngine(spec: spec) }
    }

    /// Resets the engine for a new set. With `recording`, every frame the engine sees from here on is
    /// also kept, so the saved trace replays exactly what the engine judged.
    func resetEngine(recording: Bool = false) {
        queue.async {
            self.engine?.reset()
            self.recorder = recording ? TraceRecorder() : nil
        }
    }

    /// Stops recording and hands back what was recorded (on the main thread).
    func finishRecording(_ completion: @escaping @MainActor @Sendable (TraceRecorder?) -> Void) {
        queue.async {
            let recorder = self.recorder
            self.recorder = nil
            DispatchQueue.main.async { MainActor.assumeIsolated { completion(recorder) } }
        }
    }

    /// Pause pose detection between sets so Vision doesn't compete with the coach model or heat the phone.
    func setDetecting(_ on: Bool) {
        queue.async { self.isDetecting = on }
    }

    func start() {
        queue.async { if !self.session.isRunning { self.session.startRunning() } }
    }

    func stop() {
        queue.async { if self.session.isRunning { self.session.stopRunning() } }
    }

    // MARK: - Capture setup

    private func configureSession(position: AVCaptureDevice.Position) throws {
        session.beginConfiguration()
        defer { session.commitConfiguration() }
        session.sessionPreset = .hd1280x720
        session.inputs.forEach(session.removeInput)

        guard let device = AVCaptureDevice.default(.builtInWideAngleCamera, for: .video, position: position) else {
            throw SetupError.noCamera
        }
        let input = try AVCaptureDeviceInput(device: device)
        guard session.canAddInput(input) else { throw SetupError.cannotAddInput }
        session.addInput(input)
        self.position = position

        // 30 fps: enough for coaching, half the heat of 60.
        if (try? device.lockForConfiguration()) != nil {
            device.activeVideoMinFrameDuration = CMTime(value: 1, timescale: 30)
            device.activeVideoMaxFrameDuration = CMTime(value: 1, timescale: 30)
            device.unlockForConfiguration()
        }

        if !session.outputs.contains(output) {
            output.videoSettings = [kCVPixelBufferPixelFormatTypeKey as String: kCVPixelFormatType_420YpCbCr8BiPlanarFullRange]
            output.alwaysDiscardsLateVideoFrames = true
            output.setSampleBufferDelegate(self, queue: queue)
            guard session.canAddOutput(output) else { throw SetupError.cannotAddOutput }
            session.addOutput(output)
        }
    }

    // MARK: - Per frame

    func captureOutput(_ output: AVCaptureOutput, didOutput sampleBuffer: CMSampleBuffer,
                       from connection: AVCaptureConnection) {
        guard isDetecting else { return }
        let received = CACurrentMediaTime()
        let pts = CMSampleBufferGetPresentationTimeStamp(sampleBuffer)
        // Convert explicitly from the session's clock to the host clock (CACurrentMediaTime's clock).
        let hostPTS = CMSyncConvertTime(pts, from: session.synchronizationClock ?? CMClockGetHostTimeClock(),
                                        to: CMClockGetHostTimeClock()).seconds
        let timestamp = hostPTS.isFinite ? hostPTS : received
        let captureToDelivery = max(0, received - timestamp)
        guard let pixelBuffer = CMSampleBufferGetImageBuffer(sampleBuffer) else { return }

        let poseState = signposter.beginInterval("pose")
        let orientation: CGImagePropertyOrientation = position == .front ? .leftMirrored : .right
        let frame = detector.detect(in: pixelBuffer, timestamp: timestamp, orientation: orientation)
        signposter.endInterval("pose", poseState)
        let afterPose = CACurrentMediaTime()

        var result: FrameResult?
        if let engine {
            // No person is still information: the engine must see the gap so holds pause and
            // "tracking lost" fires.
            let input = frame ?? PoseFrame(timestamp: timestamp, keypoints: [:],
                                           aspectRatio: VisionPoseDetector.aspectRatio(of: pixelBuffer, orientation: orientation))
            let engineState = signposter.beginInterval("engine")
            result = engine.process(input)
            // One value-type append: microseconds, inside the engine budget.
            recorder?.append(input)
            signposter.endInterval("engine", engineState)
        }
        let done = CACurrentMediaTime()

        let timings = FrameTimings(captureToDelivery: captureToDelivery * 1000,
                                   pose: (afterPose - received) * 1000,
                                   engine: (done - afterPose) * 1000,
                                   total: (done - timestamp) * 1000,
                                   readyAt: done)
        onOutput?(PipelineOutput(frame: frame, result: result, timings: timings))
    }
}
