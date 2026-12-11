import AVFoundation
import FormEngine

/// Where poses come from. The camera pipeline is the real source; debug builds add a synthetic one
/// (`DemoPoseSource`) so every screen can be reached in the Simulator. Both run the same `FormEngine`
/// and hand the UI the same `PipelineOutput`, so the UI under test is the UI that ships.
protocol PoseSource: AnyObject, Sendable {
    /// Called on the source's own queue, once per processed frame.
    var onOutput: (@Sendable (PipelineOutput) -> Void)? { get set }
    /// The camera session to preview, or nil when there is no camera (demo).
    var captureSession: AVCaptureSession? { get }

    /// Asks for permission and configures capture. Throws `CameraPipeline.SetupError`.
    func prepare() async throws
    func setExercise(_ spec: ExerciseSpec)
    /// Resets the engine for a new set; with `recording`, keeps every frame for a labelled trace.
    func resetEngine(recording: Bool)
    /// Stops recording and hands back what was recorded, on the main thread.
    func finishRecording(_ completion: @escaping @MainActor @Sendable (TraceRecorder?) -> Void)
    /// Pauses pose detection between sets.
    func setDetecting(_ on: Bool)
    func start()
    func stop()
}

extension CameraPipeline: PoseSource {
    var captureSession: AVCaptureSession? { session }

    func prepare() async throws {
        try await configure(position: .front)
    }
}
