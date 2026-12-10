import AVFoundation
import FormEngine
import Observation
import QuartzCore

/// Drives one exercise session: owns the pipeline, turns engine output into UI state and speech.
@MainActor
@Observable
final class WorkoutModel {
    enum Stage: Equatable {
        case starting
        case denied
        case failed(String)
        /// Camera running; waiting for the setup check to pass.
        case setup
        case live
        case review
    }

    let spec: ExerciseSpec
    let pipeline = CameraPipeline()

    private(set) var stage: Stage = .starting
    private(set) var frame: PoseFrame?
    private(set) var result: FrameResult?
    private(set) var cue: Cue?
    private(set) var setupInstruction: String?
    private(set) var latency = LatencyMonitor.Snapshot()
    private(set) var summary: SetSummary
    private(set) var setNumber = 1
    private(set) var review: SetReviewer.Review?
    private(set) var painAction: SafetyGuard.PainAction?
    var showsHUD = true
    var isMuted = false { didSet { speech.isMuted = isMuted } }

    @ObservationIgnored private var cuePolicy = CuePolicy()
    @ObservationIgnored private var setupMonitor: SetupMonitor
    @ObservationIgnored private var lastSetupSpeech: (text: String, time: TimeInterval)?
    @ObservationIgnored private var previousSummary: SetSummary?
    @ObservationIgnored private var monitor = LatencyMonitor()
    @ObservationIgnored private var lastSnapshot: TimeInterval = 0
    @ObservationIgnored private let speech = SpeechCoach()
    @ObservationIgnored private let reviewer = SetReviewer()
    @ObservationIgnored private var cueHideTask: Task<Void, Never>?

    init(spec: ExerciseSpec) {
        self.spec = spec
        self.summary = SetSummary(exercise: spec)
        self.setupMonitor = SetupMonitor(spec: spec)
    }

    var repCount: Int { result?.repCount ?? 0 }
    var holdSeconds: Double { result?.holdSeconds ?? 0 }
    var isTrackingLost: Bool {
        guard stage == .live else { return false }
        if case .lost = result?.tracking { return true }
        return frame == nil
    }

    /// Landmarks involved in currently active faults, with the worst severity, for overlay colouring.
    var faultyLandmarks: [Landmark: Severity] {
        guard stage == .live else { return [:] }
        var out: [Landmark: Severity] = [:]
        for id in result?.activeFaults ?? [] {
            guard let fault = spec.faults.first(where: { $0.id == id }),
                  let metric = spec.metrics[fault.metric] else { continue }
            for l in metric.points {
                out[l] = max(out[l] ?? fault.severity, fault.severity)
            }
        }
        return out
    }

    func start() async {
        pipeline.setExercise(spec)
        pipeline.onOutput = { [weak self] output in
            DispatchQueue.main.async {
                MainActor.assumeIsolated { self?.handle(output) }
            }
        }
        do {
            try await pipeline.configure(position: .front)
            pipeline.start()
            stage = .setup
            speech.say(spec.setup)
            lastSetupSpeech = (spec.setup, CACurrentMediaTime())
        } catch CameraPipeline.SetupError.notAuthorized {
            stage = .denied
        } catch {
            stage = .failed(String(describing: error))
        }
    }

    func stop() {
        pipeline.stop()
        speech.stop()
    }

    func endSet() {
        if spec.mode == .hold { summary.recordHoldInProgress(seconds: holdSeconds) }
        let finished = summary
        let number = setNumber
        // Show the deterministic summary instantly; replace it if the coach model answers in budget.
        review = SetReviewer.Review(text: finished.templateFeedback(), source: .template)
        stage = .review
        Task {
            let result = await reviewer.review(finished, exercise: spec, setNumber: number, previous: previousSummary)
            guard stage == .review, setNumber == number else { return }
            review = result
            speech.say(result.text, interrupt: true)
        }
    }

    func checkIn(_ response: SafetyGuard.PainResponse) {
        let action = SafetyGuard.checkIn(response, exercise: spec)
        painAction = action
        switch action {
        case .carryOn: break
        case let .easeOff(message), let .stop(message): speech.say(message, interrupt: true)
        }
    }

    var canContinue: Bool {
        if case .stop = painAction { return false }
        return true
    }

    func nextSet() {
        guard canContinue else { return }
        previousSummary = summary
        setNumber += 1
        summary = SetSummary(exercise: spec)
        review = nil
        painAction = nil
        result = nil
        setupMonitor = SetupMonitor(spec: spec)
        stage = .setup
    }

    // MARK: - Per frame (main thread)

    private func handle(_ output: PipelineOutput) {
        let now = CACurrentMediaTime()
        monitor.record(output.timings, at: now)
        if now - lastSnapshot > 0.5 {
            latency = monitor.snapshot()
            lastSnapshot = now
        }
        frame = output.frame

        switch stage {
        case .setup:
            runSetupCheck(now)
        case .live:
            guard let result = output.result else { return }
            self.result = result
            guard !result.events.isEmpty else { return }
            summary.record(result.events)
            if let cue = cuePolicy.consider(result.events, at: result.timestamp) {
                show(cue)
            }
        default:
            break
        }
    }

    private func runSetupCheck(_ now: TimeInterval) {
        let (check, stable) = setupMonitor.update(frame, at: now)
        setupInstruction = check.instruction
        if stable {
            setupInstruction = nil
            cuePolicy = CuePolicy()
            result = nil
            pipeline.resetEngine()
            stage = .live
            speech.say(spec.mode == .reps ? "Looks good. Start when you're ready." : "Looks good. Get into position.",
                       interrupt: true)
            return
        }
        // Repeat the fix every 5 s, or straight away when it changes.
        if let text = check.instruction,
           lastSetupSpeech.map({ $0.text != text || now - $0.time > 5 }) ?? true {
            speech.say(text)
            lastSetupSpeech = (text, now)
        }
    }

    private func show(_ cue: Cue) {
        self.cue = cue
        speech.say(cue.text, interrupt: cue.severity == .critical)
        cueHideTask?.cancel()
        cueHideTask = Task { [weak self] in
            try? await Task.sleep(for: .seconds(3))
            guard !Task.isCancelled else { return }
            self?.cue = nil
        }
    }
}
