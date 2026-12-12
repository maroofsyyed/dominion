// Debug only. Nothing in this file exists in a Release build (scripts/check-release-clean.sh checks).
#if DEBUG
import AVFoundation
import FormEngine
import QuartzCore
import SwiftUI

/// Demo mode: reach every screen and state in the Simulator, without a camera or a person, by driving
/// the real `WorkoutModel` and `FormEngine` with synthetic poses. Launch arguments (`-key value`) land
/// in `UserDefaults`' argument domain, so they apply to one launch only.
///
/// | Argument | Effect |
/// |---|---|
/// | `-demoResetOnboarding YES` | Forget the screening answers: onboarding shows |
/// | `-demoSkipOnboarding YES` | Store an all-"no" screening: straight to the exercise list |
/// | `-demoHistory 14` | Seed 14 days of history in a separate demo store (never Documents/History) |
/// | `-demoWorkout squat` | Open that exercise, with synthetic poses instead of the camera |
/// | `-demoScript clean\|faults\|lost\|hold` | Which motion plays |
/// | `-demoStage setup\|live\|review\|rest\|history\|denied\|failed` | Go to and hold a state for a screenshot |
/// | `-demoGhost intro\|hold` | Play the ghost coach's intro (demo skips it so other tests aren't covered); `hold` keeps it on screen |
/// | `-demoTrainedToday YES` | Seeded history includes today's sets: Today shows "Done for today" |
/// | `-demoRepSeconds 6` | Slower demo reps, so a test can act between two of them |
/// | `-demoTarget 3` | Override the rep target, to reach the countdown and bonus reps quickly |
enum DemoMode {
    enum Stage: String {
        case setup, live, review, rest, history
        /// The camera states a Simulator can't produce: permission denied, camera failed to start.
        case denied, failed
        /// The guided session's "Up next" screen, and the first-session reveal (use with -demoTrainedToday).
        case upnext, reveal
    }

    private static var defaults: UserDefaults { .standard }

    static var workoutID: String? { defaults.string(forKey: "demoWorkout") }
    static var script: DemoScript { defaults.string(forKey: "demoScript").flatMap(DemoScript.init) ?? .clean }
    static var stage: Stage? { defaults.string(forKey: "demoStage").flatMap(Stage.init) }
    static var historyDays: Int { defaults.integer(forKey: "demoHistory") }
    /// Demo mode skips the ghost intro unless asked, so UI tests can tap the setup card straight away.
    static var ghostIntro: Bool { ["intro", "hold"].contains(defaults.string(forKey: "demoGhost")) }
    /// `-demoGhost hold`: the intro stays on screen (it normally ends after one rep), for a screenshot.
    static var ghostHold: Bool { defaults.string(forKey: "demoGhost") == "hold" }
    static var target: Int? { defaults.object(forKey: "demoTarget") == nil ? nil : defaults.integer(forKey: "demoTarget") }
    private static var resetOnboarding: Bool { defaults.bool(forKey: "demoResetOnboarding") }
    private static var skipOnboarding: Bool { defaults.bool(forKey: "demoSkipOnboarding") }

    /// Any demo argument at all: use synthetic poses and the demo history store.
    static var isActive: Bool {
        workoutID != nil || stage != nil || defaults.string(forKey: "demoScript") != nil
            || defaults.object(forKey: "demoHistory") != nil || defaults.object(forKey: "demoTarget") != nil
            || resetOnboarding || skipOnboarding
    }

    /// The demo's own history folder, under Caches so it never mixes with real sets in Documents.
    static let historyDirectory: URL = {
        let caches = (try? FileManager.default.url(for: .cachesDirectory, in: .userDomainMask,
                                                   appropriateFor: nil, create: true))
            ?? FileManager.default.temporaryDirectory
        return caches.appendingPathComponent("DemoHistory", isDirectory: true)
    }()

    /// Applies the launch arguments once, before the first screen is built.
    static func applyLaunchArguments(library: ExerciseLibrary?) {
        guard isActive else { return }
        if resetOnboarding {
            AppData.screening = nil
            AppData.profile = nil
        }
        if skipOnboarding {
            let answers = Dictionary(uniqueKeysWithValues: SafetyGuard.screeningQuestions.map { ($0.id, false) })
            AppData.screening = ScreeningRecord(answers: answers)
            AppData.profile = TrainingProfile(goal: .strength, level: .regular, daysPerWeek: 3, focus: .fullBody)
        }
        if defaults.object(forKey: "demoRepSeconds") != nil {
            DemoMotion.repSeconds = max(1, defaults.double(forKey: "demoRepSeconds"))
        }
        // Demo settings start from their defaults on every launch, like history (tests never inherit them).
        for name in ["voiceCoaching", "voiceCommands", "haptics"] {
            UserDefaults.standard.removeObject(forKey: AppData.settingsKey(name))
        }
        // Start every demo launch from a known history: wipe, then seed.
        try? FileManager.default.removeItem(at: historyDirectory)
        if let library, historyDays > 0 {
            let store = HistoryStore(directory: historyDirectory)
            for record in DemoHistory.records(days: historyDays, library: library,
                                              trainedToday: defaults.bool(forKey: "demoTrainedToday")) {
                try? store.save(record)
            }
        }
    }

    static func poseSource(for spec: ExerciseSpec) -> PoseSource? {
        guard isActive else { return nil }
        return DemoPoseSource(script: script, framing: stage == .setup ? .feetHidden : .full)
    }
}

/// Synthetic poses at 30 fps through the real engine, on a serial queue like the camera pipeline.
final class DemoPoseSource: PoseSource, @unchecked Sendable {
    var onOutput: (@Sendable (PipelineOutput) -> Void)?
    var captureSession: AVCaptureSession? { nil }

    private let queue = DispatchQueue(label: "dominion.demo", qos: .userInteractive)
    private let script: DemoScript
    private let framing: DemoMotion.Framing
    // Touched only on `queue`.
    private var timer: DispatchSourceTimer?
    private var engine: FormEngine?
    private var motion: DemoMotion?
    private var motionStart: Double = 0
    private var isDetecting = true
    private var recorder: TraceRecorder?

    init(script: DemoScript, framing: DemoMotion.Framing) {
        self.script = script
        self.framing = framing
    }

    func prepare() async throws {}

    func setExercise(_ spec: ExerciseSpec) {
        queue.async {
            self.engine = FormEngine(spec: spec)
            self.motion = DemoMotion(spec: spec, script: self.script, framing: self.framing)
            self.motionStart = CACurrentMediaTime()
        }
    }

    /// A new set starts the motion again from standing, like a person getting ready.
    func resetEngine(recording: Bool) {
        queue.async {
            self.engine?.reset()
            self.motionStart = CACurrentMediaTime()
            self.recorder = recording ? TraceRecorder() : nil
        }
    }

    func finishRecording(_ completion: @escaping @MainActor @Sendable (TraceRecorder?) -> Void) {
        queue.async {
            let recorder = self.recorder
            self.recorder = nil
            DispatchQueue.main.async { MainActor.assumeIsolated { completion(recorder) } }
        }
    }

    func setDetecting(_ on: Bool) {
        queue.async { self.isDetecting = on }
    }

    func start() {
        queue.async { [weak self] in
            guard let self, self.timer == nil else { return }
            let timer = DispatchSource.makeTimerSource(queue: self.queue)
            timer.schedule(deadline: .now(), repeating: .milliseconds(33))
            timer.setEventHandler { [weak self] in self?.tick() }
            timer.resume()
            self.timer = timer
        }
    }

    func stop() {
        queue.async {
            self.timer?.cancel()
            self.timer = nil
        }
    }

    private func tick() {
        guard isDetecting, let motion else { return }
        let now = CACurrentMediaTime()
        let frame = motion.frame(at: now - motionStart, timestamp: now)
        let afterPose = CACurrentMediaTime()
        let result = engine?.process(frame)
        recorder?.append(frame)
        let done = CACurrentMediaTime()
        let timings = FrameTimings(captureToDelivery: 0, pose: 0, engine: (done - afterPose) * 1000,
                                   total: (done - now) * 1000, readyAt: done)
        onOutput?(PipelineOutput(frame: frame.keypoints.isEmpty ? nil : frame, result: result, timings: timings))
    }
}

/// Stands in for the camera: a bright, busy room, the worst case for reading text over video.
struct DemoBackdrop: View {
    var body: some View {
        ZStack {
            LinearGradient(colors: [Color(white: 0.85), Color(red: 0.75, green: 0.68, blue: 0.58)],
                           startPoint: .top, endPoint: .bottom)
            Rectangle().fill(Color(red: 0.55, green: 0.42, blue: 0.3)).frame(height: 160)
                .frame(maxHeight: .infinity, alignment: .bottom)
            Rectangle().fill(Color.white.opacity(0.9)).frame(width: 120, height: 200)
                .offset(x: 110, y: -180)
        }
        .accessibilityHidden(true)
    }
}
#endif
