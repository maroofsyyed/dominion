import AVFoundation
import FormEngine
import Observation
import QuartzCore

/// Drives one exercise session: owns the pipeline, turns engine output into UI state and speech.
///
/// Rendering cost matters: properties the UI reads are written only when their value changes, and
/// the per-frame skeleton lives in its own view, so a 30 fps stream doesn't rebuild the whole screen.
@MainActor
@Observable
final class WorkoutModel {
    enum Stage: Equatable {
        case starting
        case denied
        case failed
        /// Camera running; waiting for the setup check to pass.
        case setup
        case live
        case review
    }

    let spec: ExerciseSpec
    /// Today's target from history (`Progression`), set by the exercise list.
    let plan: SessionPlan
    /// The camera, or synthetic poses in a debug demo.
    let pipeline: PoseSource

    private(set) var stage: Stage = .starting
    /// Latest pose, for the skeleton only.
    private(set) var frame: PoseFrame?
    private(set) var repCount = 0
    /// Whole seconds of the current hold.
    private(set) var holdSeconds = 0
    /// Length of the last finished hold, shown when not holding.
    private(set) var lastHoldSeconds: Int?
    private(set) var faultyLandmarks: [Landmark: Severity] = [:]
    private(set) var isTrackingLost = false
    private(set) var cue: Cue?
    private(set) var setupInstruction: String?
    private(set) var latency = LatencyMonitor.Snapshot()
    private(set) var summary: SetSummary
    private(set) var setNumber = 1
    private(set) var review: SetReviewer.Review?
    private(set) var painAction: SafetyGuard.PainAction?
    /// Change since the last session, for the review sheet ("More range than last time").
    private(set) var progress: SessionProgress = .empty
    /// Whole seconds of rest left, while the rest timer runs.
    private(set) var restRemaining: Int?
    /// The latency HUD: on by default in debug builds on the phone, off in Release and in screenshots.
    var showsHUD = false
    /// Record mode: the set follows a script ("next 3 reps: lean forward") and is saved as a labelled
    /// keypoint trace for the eval harness. Only switchable before a set starts.
    var isRecording = false
    /// The current script line, while recording.
    private(set) var scriptInstruction: String?
    /// What happened to the last recording, for the review sheet.
    private(set) var recordingStatus: String?
    let script: CaptureScript
    var isMuted = false { didSet { speech.isMuted = isMuted } }
    /// Hands-free commands ("done", "next set", "more time"), recognised on the device. Opt-in.
    private(set) var isVoiceOn = false
    /// Why voice commands couldn't start, shown briefly under the set number.
    private(set) var voiceNotice: String?
    /// The rep target for the next set: from `Progression`, changed with −/+ or by voice ("twelve reps").
    private(set) var targetReps: Int
    /// How this set runs against its target (`SetFlow`), for rep exercises while live. Ticked every
    /// frame, so it's kept out of observation; the UI reads `counterText` and `isBonus` instead.
    @ObservationIgnored private var flow: SetFlow?
    /// The big counter: reps, then "+1", "+2" past the target.
    private(set) var counterText = "0"
    /// True once a bonus rep is on the counter.
    private(set) var isBonus = false
    /// False for holds and record-mode sets: the counter shows plain reps, no "of N".
    private(set) var hasTarget = false

    /// How the ghost coach is on screen: one full-screen loop, or a 60 % inset during a set.
    enum GhostPresentation: Equatable { case fullScreen, inset }
    /// A clean reference rep for this exercise, if it has one (the five on the validation path).
    let ghost: GhostReference?
    private(set) var ghostShowing: GhostPresentation?
    @ObservationIgnored private var ghostIntroPlayed = false
    @ObservationIgnored private var isStopped = false
    /// Consecutive clean reps, for the flame. Resets on a fault.
    private(set) var cleanStreak = 0

    @ObservationIgnored private var cuePolicy = CuePolicy()
    @ObservationIgnored private var setupMonitor: SetupMonitor
    @ObservationIgnored private var pendingInstruction: (text: String, since: TimeInterval)?
    @ObservationIgnored private var lastSetupSpeech: (text: String, time: TimeInterval)?
    @ObservationIgnored private var previousSummary: SetSummary?
    @ObservationIgnored private var monitor = LatencyMonitor()
    @ObservationIgnored private var lastSnapshot: TimeInterval = 0
    @ObservationIgnored private var liveSince: TimeInterval = 0
    @ObservationIgnored private var exactHoldSeconds = 0.0
    @ObservationIgnored private let speech = SpeechCoach()
    @ObservationIgnored private let reviewer = SetReviewer()
    @ObservationIgnored private var cueHideTask: Task<Void, Never>?
    @ObservationIgnored private var reviewTask: Task<Void, Never>?
    @ObservationIgnored private let inbox = OutputInbox()
    @ObservationIgnored private var scriptBlock: Int?
    @ObservationIgnored private var holdStartedAt: TimeInterval?
    @ObservationIgnored private var recordingThisSet = false
    /// This set's history entry; saved at the end of the set and again with the pain answer.
    @ObservationIgnored private var currentRecord: SetRecord?
    @ObservationIgnored private var rest: RestTimer?
    @ObservationIgnored private var restStartedAt: TimeInterval = 0
    @ObservationIgnored private var restTask: Task<Void, Never>?
    @ObservationIgnored private let listener = VoiceCommandListener()
    /// The last cue or review, for "say that again".
    @ObservationIgnored private var lastImportantLine: String?

    /// Holds shorter than this don't end the set when the person leaves the pose.
    static let minimumHold: Double = 3

    init(spec: ExerciseSpec, plan: SessionPlan) {
        self.spec = spec
        self.plan = plan
        // One target everywhere: the counter, the flow, the summary and history share the clamped value.
        let target = Self.clampTarget(plan.targetReps ?? Progression.startReps)
        self.targetReps = target
        self.summary = SetSummary(exercise: spec, target: spec.mode == .reps ? target : nil)
        // Synthesise the sounds and wake the haptic engine now, not on the first rep's frame.
        Feedback.shared.prepare()
        self.isMuted = !AppData.voiceCoaching
        self.setupMonitor = SetupMonitor(spec: spec)
        self.script = CaptureScript.standard(for: spec)
        // A ~50 KB keypoint file, read once when the workout opens; never touched per frame.
        self.ghost = GhostReference.bundled(spec.id)
        #if DEBUG
        if let demoTarget = DemoMode.target {
            let target = Self.clampTarget(demoTarget)
            self.targetReps = target
            self.summary = SetSummary(exercise: spec, target: spec.mode == .reps ? target : nil)
        }
        // Screenshots show the product; the latency HUD is one tap away on the phone.
        self.showsHUD = !DemoMode.isActive
        self.pipeline = DemoMode.poseSource(for: spec) ?? CameraPipeline()
        #else
        self.pipeline = CameraPipeline()
        #endif
    }

    func start() async {
        #if DEBUG
        switch DemoMode.stage {
        case .denied?: stage = .denied; return
        case .failed?: stage = .failed; return
        default: break
        }
        #endif
        pipeline.setExercise(spec)
        let inbox = self.inbox
        pipeline.onOutput = { [weak self] output in
            // Coalesce: if the main thread is busy, keep only the newest frame but never drop events.
            guard inbox.put(output) else { return }
            DispatchQueue.main.async { [weak self] in
                MainActor.assumeIsolated {
                    guard let output = inbox.take() else { return }
                    self?.handle(output)
                }
            }
        }
        do {
            try await pipeline.prepare()
            guard !Task.isCancelled else {
                pipeline.stop()
                return
            }
            pipeline.start()
            speech.isMuted = isMuted   // from Settings; didSet doesn't run in init
            enterSetup(announce: true)
            // Settings → Voice commands: start listening as the workout opens.
            if AppData.voiceCommands, !isVoiceOn { toggleVoice() }
        } catch CameraPipeline.SetupError.notAuthorized {
            stage = .denied
        } catch {
            stage = .failed
        }
    }

    func retry() async {
        stage = .starting
        await start()
    }

    func stop() {
        isStopped = true
        reviewTask?.cancel()
        restTask?.cancel()
        listener.stop()
        try? speech.setListening(false)
        cueHideTask?.cancel()
        pipeline.stop()
        speech.stop()
    }

    func endSet() {
        guard stage == .live else { return }
        ghostShowing = nil   // the demo never follows a set into the review
        _ = flow?.finish()
        if spec.mode == .hold { summary.recordHoldInProgress(seconds: exactHoldSeconds) }
        let finished = summary
        let number = setNumber
        stage = .review
        cue = nil
        scriptInstruction = nil
        if recordingThisSet {
            recordingThisSet = false
            recordingStatus = "Saving recording…"
            let holdStart = holdStartedAt
            pipeline.finishRecording { [weak self] recorder in
                self?.save(recorder, summary: finished, holdStart: holdStart)
            }
        }
        pipeline.setDetecting(false)
        // History: compare with the last session, then save. A few small file operations, at set end only.
        let record = SetRecord(summary: finished, exercise: spec, setNumber: number)
        currentRecord = record
        let progress = SessionProgress.compare(record, history: AppData.history.records(for: spec.id), exercise: spec)
        self.progress = progress
        // A personal best (more range, reps or hold than last session): success and the chime, twice.
        if progress.headline != nil { Feedback.shared.play(.personalBest, soundOn: !isMuted) }
        saveRecord()
        // Show the deterministic summary instantly; replace it if the coach model answers in budget.
        review = SetReviewer.Review(text: finished.templateFeedback(), source: .template)
        reviewTask?.cancel()
        reviewTask = Task { [weak self] in
            guard let self else { return }
            let result = await self.reviewer.review(finished, exercise: self.spec, setNumber: number,
                                                    previous: self.previousSummary, progress: progress,
                                                    plan: self.plan)
            guard !Task.isCancelled, self.stage == .review, self.setNumber == number else { return }
            self.review = result
            // Never talk over a pain answer.
            if self.painAction == nil {
                self.lastImportantLine = result.text
                self.speech.say(result.text + " How did that feel?", interrupt: true)
            }
        }
    }

    func checkIn(_ response: SafetyGuard.PainResponse) {
        let action = SafetyGuard.checkIn(response, exercise: spec)
        painAction = action
        currentRecord?.pain = response
        saveRecord()
        switch action {
        case .carryOn: break
        case let .easeOff(message), let .stop(message): speech.say(message, interrupt: true)
        }
        if case .stop = action { return }
        if planComplete {
            // The plan is done: no automatic next set. They can still tap Next set.
            if case .carryOn = action { speech.say("That's all \(plan.sets) sets. Nice work.") }
            return
        }
        startRest(RestTimer.suggested(for: summary, pain: response))
    }

    // MARK: - Plan

    /// True once the planned number of sets is done.
    var planComplete: Bool { setNumber >= plan.sets }

    /// "Set 2 of 3 · aim 11"
    var planLine: String {
        let aim = spec.mode == .reps ? "aim \(targetReps)" : nil
        let aimLine = aim ?? plan.targetSeconds.map { "aim \($0) s" } ?? ""
        return "Set \(setNumber) of \(plan.sets)" + (aimLine.isEmpty ? "" : " · \(aimLine)")
    }

    /// Spoken as the set starts: "Aim for 11 reps. "
    private var targetPhrase: String {
        if spec.mode == .reps { return "Aim for \(targetReps) reps. " }
        if let s = plan.targetSeconds { return "Aim for \(s) seconds. " }
        return ""
    }

    // MARK: - Target

    /// −/+ on the setup card, between sets, or "twelve reps" by voice. Not while a set is running:
    /// the countdown is already counting toward the old target.
    var canChangeTarget: Bool { spec.mode == .reps && (stage == .setup || stage == .review) }

    static func clampTarget(_ reps: Int) -> Int {
        min(max(reps, SetFlow.targetRange.lowerBound), SetFlow.targetRange.upperBound)
    }

    func setTarget(_ reps: Int, spoken: Bool = false) {
        guard canChangeTarget else { return }
        let clamped = Self.clampTarget(reps)
        guard clamped != targetReps else { return }
        targetReps = clamped
        Feedback.shared.play(.selection, soundOn: false)
        if spoken { speech.say("\(clamped) reps.", interrupt: true) }
    }

    func adjustTarget(by delta: Int) { setTarget(targetReps + delta) }

    // MARK: - Voice commands

    func toggleVoice() {
        if isVoiceOn {
            listener.stop()
            try? speech.setListening(false)
            isVoiceOn = false
            return
        }
        Task { [weak self] in
            guard let self else { return }
            let availability = await listener.prepare()
            // Closed while the permission prompt was up: never start the microphone for a gone screen.
            guard !self.isStopped else { return }
            switch availability {
            case let .unavailable(reason):
                showVoiceNotice(reason)
            case .ready:
                do {
                    try speech.setListening(true)
                    listener.isEcho = { [weak self] heard in self?.speech.isEcho(heard) ?? false }
                    listener.onCommand = { [weak self] in self?.handle($0) }
                    listener.onTarget = { [weak self] in self?.setTarget($0, spoken: true) }
                    listener.onStopped = { [weak self] reason in
                        guard let self else { return }
                        try? self.speech.setListening(false)
                        self.isVoiceOn = false
                        self.showVoiceNotice(reason)
                    }
                    try listener.start()
                    isVoiceOn = true
                    speech.say(spec.mode == .reps ? "Listening. Say a number of reps, done, or next set."
                                                  : "Listening. Say done, next set, or more time.")
                } catch {
                    try? speech.setListening(false)
                    showVoiceNotice("Couldn't start the microphone.")
                }
            }
        }
    }

    private func showVoiceNotice(_ text: String) {
        voiceNotice = text
        Task { [weak self] in
            try? await Task.sleep(for: .seconds(6))
            if self?.voiceNotice == text { self?.voiceNotice = nil }
        }
    }

    /// Commands act only where they make sense; anything else is ignored rather than guessed at.
    private func handle(_ command: VoiceCommand) {
        guard let action = VoiceAction.resolve(command, at: voiceMoment, canContinue: canContinue) else { return }
        switch action {
        case .endSet:
            speech.say("Set done.", interrupt: true)
            endSet()
        case .nextSet:
            nextSet()
        case .addRest:
            addRest(15)
            speech.say("15 more seconds.", interrupt: true)
        case .repeatLast:
            if let line = lastImportantLine { speech.say(line, interrupt: true) }
        case .mute:
            isMuted = true
        case .unmute:
            isMuted = false
            speech.say("I'm back.")
        case let .checkIn(response):
            checkIn(response)
        case .showForm:
            showGhost()
        }
    }

    /// The workout's moment, for `VoiceAction.resolve`.
    var voiceMoment: VoiceAction.Moment {
        switch stage {
        case .live: return .live
        case .review:
            if painAction == nil { return .reviewAwaitingCheckIn }
            return rest != nil ? .resting : .reviewDone
        default: return .setup
        }
    }

    /// Adds (or removes) rest time from the review sheet.
    func addRest(_ seconds: Double) {
        guard rest != nil else { return }
        rest?.add(seconds, at: CACurrentMediaTime() - restStartedAt)
        tickRest()
    }

    private func startRest(_ seconds: Double) {
        restTask?.cancel()
        rest = RestTimer(duration: seconds)
        restStartedAt = CACurrentMediaTime()
        tickRest()
        restTask = Task { [weak self] in
            while !Task.isCancelled {
                try? await Task.sleep(for: .milliseconds(250))
                guard !Task.isCancelled, let self else { return }
                if self.tickRest() { return }
            }
        }
    }

    /// Speaks due lines and updates the countdown. Returns true when rest is over and the next set began.
    @discardableResult
    private func tickRest() -> Bool {
        guard var timer = rest, stage == .review else { return true }
        let elapsed = CACurrentMediaTime() - restStartedAt
        if let line = timer.announcement(at: elapsed) {
            // The ease-off message and the review matter more than "Rest. 60 seconds."; the end of
            // rest matters most, because the person may be away from the screen.
            speech.say(line, interrupt: timer.isDone(at: elapsed))
            // Haptics and sound map: 10 s left is a firm tap; the end of rest is a success and the chime.
            if timer.isDone(at: elapsed) {
                Feedback.shared.play(.restOver, soundOn: !isMuted)
            } else if line == RestTimer.tenSecondLine {
                Feedback.shared.play(.restTenLeft, soundOn: !isMuted)
            }
        }
        rest = timer
        set(\.restRemaining, timer.remaining(at: elapsed))
        if timer.isDone(at: elapsed) {
            nextSet()
            return true
        }
        return false
    }

    private func saveRecord() {
        guard let record = currentRecord else { return }
        do {
            try AppData.history.save(record)
        } catch {
            // History is a convenience; a failed write must never interrupt a workout.
        }
    }

    var canContinue: Bool {
        if case .stop = painAction { return false }
        return true
    }

    func nextSet() {
        guard canContinue else { return }
        reviewTask?.cancel()
        restTask?.cancel()
        rest = nil
        restRemaining = nil
        currentRecord = nil
        progress = .empty
        previousSummary = summary
        setNumber += 1
        summary = SetSummary(exercise: spec, target: spec.mode == .reps ? targetReps : nil)
        review = nil
        painAction = nil
        recordingStatus = nil
        enterSetup(announce: false)
    }

    // MARK: - Stages

    private func enterSetup(announce: Bool) {
        cueHideTask?.cancel()
        cue = nil
        repCount = 0
        cleanStreak = 0
        flow = nil
        counterText = "0"
        isBonus = false
        holdSeconds = 0
        exactHoldSeconds = 0
        lastHoldSeconds = nil
        isTrackingLost = false
        faultyLandmarks = [:]
        setupMonitor = SetupMonitor(spec: spec)
        pendingInstruction = nil
        setupInstruction = nil
        stage = .setup
        pipeline.setDetecting(true)
        let now = CACurrentMediaTime()
        if announce, speech.say(spec.setup) { lastSetupSpeech = (spec.setup, now) }
        ghostShowing = nil
        // The first set of an exercise opens with one clean rep from the ghost coach.
        if !ghostIntroPlayed, ghost != nil, ghostIntroAllowed {
            ghostIntroPlayed = true
            ghostShowing = .fullScreen
        }
    }

    private var ghostIntroAllowed: Bool {
        #if DEBUG
        if DemoMode.isActive { return DemoMode.ghostIntro }
        #endif
        return true
    }

    // MARK: - Ghost coach

    /// "Show me" or the figure button: full screen before a set, a 60 % inset during one (the set keeps going).
    func showGhost() {
        guard ghost != nil, stage == .setup || stage == .live else { return }
        ghostShowing = stage == .live ? .inset : .fullScreen
    }

    func hideGhost() {
        ghostShowing = nil
    }

    private func enterLive(_ now: TimeInterval) {
        setupInstruction = nil
        // They're in position and starting: the full-screen demo gives way to the camera.
        if ghostShowing == .fullScreen { ghostShowing = nil }
        cuePolicy = CuePolicy()
        cuePolicy.name = AppData.profile?.name   // praise only: "Nice, Sam. 5 clean reps in a row." 
        recordingThisSet = isRecording
        holdStartedAt = nil
        pipeline.resetEngine(recording: recordingThisSet)
        // Results computed before the reset belong to the old set: ignore them.
        liveSince = now
        // The target is fixed once the set starts.
        summary = SetSummary(exercise: spec, target: spec.mode == .reps ? targetReps : nil)
        // Record mode follows its capture script, which ends the set itself: no target, countdown or bonus.
        flow = spec.mode == .reps && !recordingThisSet ? SetFlow(target: targetReps, startedAt: now) : nil
        hasTarget = flow != nil
        cleanStreak = 0
        stage = .live
        var line = spec.mode == .reps ? "Looks good. \(targetPhrase)Start when you're ready."
                                      : "Looks good. \(targetPhrase)Get into position."
        if recordingThisSet, let first = script.blocks.first {
            scriptBlock = 0
            scriptInstruction = first.instruction
            line = "Looks good. Recording. " + first.instruction
        } else {
            scriptBlock = nil
            scriptInstruction = nil
        }
        speech.say(line, interrupt: true)
    }

    // MARK: - Per frame (main thread)

    private func handle(_ output: PipelineOutput) {
        let now = CACurrentMediaTime()
        var timings = output.timings
        timings.hop = max(0, now - timings.readyAt) * 1000
        timings.total += timings.hop   // the person sees the result only after the hop
        monitor.record(timings, at: now)
        if now - lastSnapshot > 0.5 {
            latency = monitor.snapshot()
            lastSnapshot = now
        }

        switch stage {
        case .setup:
            frame = output.frame
            runSetupCheck(now)
        case .live:
            frame = output.frame
            guard let result = output.result, result.timestamp >= liveSince else { return }
            apply(result, now: now)
            #if DEBUG
            advanceDemoStage()
            #endif
        default:
            break
        }
    }

    private func apply(_ result: FrameResult, now: TimeInterval) {
        set(\.repCount, result.repCount)
        if flow == nil { set(\.counterText, "\(result.repCount)") }
        exactHoldSeconds = result.holdSeconds
        set(\.holdSeconds, Int(result.holdSeconds))
        let lost: Bool
        if case .lost = result.tracking { lost = true } else { lost = false }
        set(\.isTrackingLost, lost)
        set(\.faultyLandmarks, landmarks(for: result.activeFaults))
        if recordingThisSet, spec.mode == .hold, result.holdSeconds > 0,
           advanceScript(to: script.blockIndex(atHoldSeconds: result.holdSeconds)) {
            return
        }

        guard !result.events.isEmpty else {
            runFlow(flow?.tick(at: now) ?? [], spoke: false)
            return
        }
        summary.record(result.events)
        set(\.cleanStreak, summary.streak.current)

        var spoke = false
        if let cue = cuePolicy.consider(result.events, at: result.timestamp) {
            show(cue)
            spoke = true
        }
        if result.events.contains(where: { if case .fault = $0 { return true } else { return false } }) {
            Feedback.shared.play(.fault, soundOn: !isMuted)
        }
        for event in result.events {
            switch event {
            case let .holdStarted(t):
                if holdStartedAt == nil { holdStartedAt = t }
            case let .repCompleted(rep):
                // The inset demo closes on the next rep, without pausing anything.
                if ghostShowing == .inset { ghostShowing = nil }
                if recordingThisSet {
                    let next = script.blockIndex(forRep: rep.index + 1)
                    if next != scriptBlock {
                        if advanceScript(to: next) { return }
                        spoke = true   // the script line took the slot
                    }
                }
            case let .holdEnded(seconds):
                lastHoldSeconds = Int(seconds.rounded())
                if seconds >= Self.minimumHold {
                    speech.say("Set done.", interrupt: true)
                    endSet()
                    return
                }
            default:
                break
            }
        }
        runFlow(flow?.process(result.events, at: now) ?? [], spoke: spoke)
    }

    /// Speaks and plays what the set flow asks for: the count, the countdown, the target chime,
    /// bonus reps, the breather, and the end of the set. A fault cue keeps its slot over a plain count.
    private func runFlow(_ lines: [SetFlow.Line], spoke: Bool) {
        guard let current = flow else { return }
        set(\.counterText, current.counterText)
        set(\.isBonus, current.reachedTarget && current.bonusReps > 0)
        for line in lines {
            switch line {
            case .count, .left, .lastOne:
                Feedback.shared.play(.cleanRep, soundOn: false)
                // Count out loud for people side-on to the screen, unless a cue or script line has the slot.
                if !spoke, !recordingThisSet, let text = line.spoken { speech.say(text) }
            case .targetHit:
                Feedback.shared.play(.targetHit, soundOn: !isMuted)
                // Never cut off a correction that was just spoken (a critical cue above all).
                if !recordingThisSet, let text = line.spoken {
                    lastImportantLine = text
                    speech.say(text, interrupt: !spoke)
                }
            case .bonus:
                Feedback.shared.play(.bonusRep, soundOn: !isMuted)
                if !spoke, let text = line.spoken { speech.say(text) }
            case .bonusNeedsClean, .breather:
                if let text = line.spoken { speech.say(text) }
            case .end(let reason):
                // "Done" already said "Set done." in the command handler.
                if reason != .done { speech.say("Set done.", interrupt: true) }
                endSet()
                return
            }
        }
    }

    /// Moves the script on; says the next line, or ends the set when the script is done.
    /// Returns true when the set ended.
    private func advanceScript(to block: Int?) -> Bool {
        guard block != scriptBlock else { return false }
        scriptBlock = block
        guard let block else {
            scriptInstruction = nil
            speech.say("That's the script. Set done.", interrupt: true)
            endSet()
            return true
        }
        let line = script.blocks[block].instruction
        scriptInstruction = line
        speech.say(line, interrupt: true)
        return false
    }

    /// Builds the labelled trace and writes it to Documents/Traces, off the main thread.
    private func save(_ recorder: TraceRecorder?, summary: SetSummary, holdStart: TimeInterval?) {
        guard let recorder, let origin = recorder.origin, recorder.frames.count > 30 else {
            recordingStatus = "Nothing recorded: the set was too short."
            return
        }
        let labels: TraceLabels?
        var status: String
        switch spec.mode {
        case .reps:
            let windows = summary.reps.map { (start: $0.timestamp - $0.duration - origin, end: $0.timestamp - origin) }
            labels = script.labels(repWindows: windows)
            status = labels != nil
                ? "Recording saved with labels (\(windows.count) reps)."
                : "Recording saved without labels: counted \(windows.count) of \(script.expectedReps) scripted reps."
        case .hold:
            let held = summary.holdSeconds
            if let holdStart, held >= script.expectedSeconds - 1 {
                labels = script.labels(holdStart: holdStart - origin)
                status = "Recording saved with labels (\(Int(held.rounded())) s)."
            } else {
                labels = nil
                status = "Recording saved without labels: the hold ended before the script did."
            }
        }
        if recorder.truncated { status += " It hit the 10 minute limit." }

        let finalStatus = status
        let exerciseID = spec.id
        let script = self.script
        let recordedAt = ISO8601DateFormatter().string(from: Date())
        let name = "\(exerciseID)-\(Int(Date().timeIntervalSince1970))\(labels == nil ? "-unlabelled" : "").json"
        Task { [weak self] in
            // Building and encoding up to 18,000 frames stays off the main thread.
            let message = await Task.detached(priority: .utility) { () -> String in
                let trace = PoseTrace(exerciseID: exerciseID, aspectRatio: recorder.aspectRatio, frames: recorder.frames,
                                      labels: labels, script: script, recordedAt: recordedAt)
                do {
                    let folder = try FileManager.default.url(for: .documentDirectory, in: .userDomainMask,
                                                             appropriateFor: nil, create: true)
                        .appendingPathComponent("Traces", isDirectory: true)
                    try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
                    try JSONEncoder().encode(trace).write(to: folder.appendingPathComponent(name), options: .atomic)
                    return finalStatus
                } catch {
                    return "Couldn't save the recording: \(error.localizedDescription)"
                }
            }.value
            self?.recordingStatus = message
        }
    }

    private func landmarks(for activeFaults: [String]) -> [Landmark: Severity] {
        var out: [Landmark: Severity] = [:]
        for id in activeFaults {
            guard let fault = spec.faults.first(where: { $0.id == id }),
                  let metric = spec.metrics[fault.metric] else { continue }
            for l in metric.points {
                out[l] = max(out[l] ?? fault.severity, fault.severity)
            }
        }
        return out
    }

    private func runSetupCheck(_ now: TimeInterval) {
        let (check, stable) = setupMonitor.update(frame, at: now)
        // The intro plays to the end (or a tap) before the set starts, even if they're already in place.
        if stable, ghostShowing != .fullScreen {
            enterLive(now)
            return
        }
        if stable { return }
        guard let text = check.instruction else {
            set(\.setupInstruction, nil)
            pendingInstruction = nil
            return
        }
        // Only show and say an instruction once it has held for 0.7 s, so walking into place
        // doesn't produce a burst of alternating lines.
        if pendingInstruction?.text != text {
            pendingInstruction = (text, now)
            return
        }
        guard let pending = pendingInstruction, now - pending.since >= 0.7 else { return }
        set(\.setupInstruction, text)
        // Say it when it changes, and repeat every 5 s.
        if lastSetupSpeech.map({ $0.text != text || now - $0.time > 5 }) ?? true,
           speech.say(text) {
            lastSetupSpeech = (text, now)
        }
    }

    private func show(_ cue: Cue) {
        self.cue = cue
        lastImportantLine = cue.text
        speech.say(cue.text, interrupt: cue.severity == .critical)
        cueHideTask?.cancel()
        cueHideTask = Task { [weak self] in
            try? await Task.sleep(for: .seconds(3))
            guard !Task.isCancelled else { return }
            self?.cue = nil
        }
    }

    #if DEBUG
    /// Demo `review` and `rest` stages: end the set after two reps (or 4 s of hold), and for `rest`
    /// answer the check-in with "Good" so the rest timer runs.
    private func advanceDemoStage() {
        guard stage == .live, let target = DemoMode.stage, target == .review || target == .rest else { return }
        let enough = spec.mode == .reps ? repCount >= 2 : holdSeconds >= 4
        guard enough else { return }
        endSet()
        if target == .rest { checkIn(.fine) }
    }
    #endif

    /// Write only on change: @Observable notifies on every assignment, equal or not.
    private func set<T: Equatable>(_ keyPath: ReferenceWritableKeyPath<WorkoutModel, T>, _ value: T) {
        if self[keyPath: keyPath] != value { self[keyPath: keyPath] = value }
    }
}

/// Hands pipeline output to the main thread at most one hop at a time. Frames are coalesced to the
/// newest, but events from skipped frames are carried forward so no rep or fault is lost.
final class OutputInbox: @unchecked Sendable {
    private let lock = NSLock()
    private var pending: PipelineOutput?

    /// Returns true when the caller should schedule a main-thread hop.
    func put(_ output: PipelineOutput) -> Bool {
        lock.lock()
        defer { lock.unlock() }
        guard var existing = pending else {
            pending = output
            return true
        }
        var merged = output
        if let old = existing.result?.events, !old.isEmpty, merged.result != nil {
            merged.result!.events = old + merged.result!.events
        } else if existing.result != nil, merged.result == nil {
            existing.frame = output.frame
            existing.timings = output.timings
            merged = existing
        }
        pending = merged
        return false
    }

    func take() -> PipelineOutput? {
        lock.lock()
        defer { lock.unlock() }
        let output = pending
        pending = nil
        return output
    }
}
