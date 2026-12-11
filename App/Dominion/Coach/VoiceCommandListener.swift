import AVFoundation
import FormEngine
import Speech

/// Listens for spoken commands ("done", "next set", "more time") with Apple's speech recognizer,
/// on the device only: if this iPhone can't recognise speech locally, the feature stays off rather
/// than send audio to a server. Nothing is recorded or stored.
///
/// Recognition runs on its own audio buffers, off the camera queue, so it never touches the
/// per-frame budget. Lines the coach itself is speaking are ignored, so it can't trigger itself.
@MainActor
final class VoiceCommandListener {
    enum Availability: Equatable {
        case ready
        case unavailable(String)
    }

    var onCommand: ((VoiceCommand) -> Void)?
    /// A rep target said out loud ("twelve reps"), from `RepTarget`.
    var onTarget: ((Int) -> Void)?
    /// Listening stopped on its own (the audio engine couldn't restart); the reason, for the person.
    var onStopped: ((String) -> Void)?
    /// True when heard words are the coach's own voice (`EchoGuard`); they're discarded.
    var isEcho: (String) -> Bool = { _ in false }
    private(set) var isListening = false

    private let recognizer = SFSpeechRecognizer(locale: Locale(identifier: "en-US"))
    private let engine = AVAudioEngine()
    private var request: SFSpeechAudioBufferRecognitionRequest?
    private var task: SFSpeechRecognitionTask?
    /// Characters of the current transcript already used for a command (or heard while speaking).
    private var consumed = 0
    /// Bumped for every recognition task, so late results from an old task are dropped.
    private var generation = 0

    /// Asks for permission and checks on-device support. Call before `start()`.
    func prepare() async -> Availability {
        guard let recognizer, recognizer.supportsOnDeviceRecognition else {
            return .unavailable("Voice commands need on-device speech recognition, which this iPhone doesn't offer.")
        }
        let speech = await withCheckedContinuation { (c: CheckedContinuation<SFSpeechRecognizerAuthorizationStatus, Never>) in
            SFSpeechRecognizer.requestAuthorization { c.resume(returning: $0) }
        }
        guard speech == .authorized else {
            return .unavailable("Allow Speech Recognition for Dominion in Settings to use voice commands.")
        }
        guard await AVAudioApplication.requestRecordPermission() else {
            return .unavailable("Allow the microphone for Dominion in Settings to use voice commands.")
        }
        return .ready
    }

    /// The audio session must already allow recording (`SpeechCoach.setListening(true)`).
    func start() throws {
        guard !isListening else { return }
        let input = engine.inputNode
        let format = input.outputFormat(forBus: 0)
        input.removeTap(onBus: 0)
        input.installTap(onBus: 0, bufferSize: 1024, format: format, block: Self.tapBlock(for: self))
        engine.prepare()
        try engine.start()
        isListening = true
        observeAudioChanges()
        beginTask()
    }

    /// A route change (headphones, AirPods) or an interruption (a call, Siri) stops the audio engine
    /// without telling the recognizer. Restart it, so voice commands don't silently die mid-workout.
    private var observers: [NSObjectProtocol] = []

    private func observeAudioChanges() {
        guard observers.isEmpty else { return }
        let center = NotificationCenter.default
        let restart: @Sendable (Notification) -> Void = { [weak self] note in
            let ended = (note.userInfo?[AVAudioSessionInterruptionTypeKey] as? UInt)
                .flatMap(AVAudioSession.InterruptionType.init) != .began
            Task { @MainActor in
                guard ended else { return }
                self?.restartEngine()
            }
        }
        observers = [
            center.addObserver(forName: .AVAudioEngineConfigurationChange, object: engine, queue: nil, using: restart),
            center.addObserver(forName: AVAudioSession.interruptionNotification, object: nil, queue: nil, using: restart),
        ]
    }

    private func restartEngine() {
        guard isListening, !engine.isRunning else { return }
        let input = engine.inputNode
        input.removeTap(onBus: 0)
        input.installTap(onBus: 0, bufferSize: 1024, format: input.outputFormat(forBus: 0),
                         block: Self.tapBlock(for: self))
        engine.prepare()
        do {
            // After an interruption the session is inactive; the category already allows recording.
            try AVAudioSession.sharedInstance().setActive(true)
            try engine.start()
        } catch {
            // Never look on while deaf: stop cleanly so the mic button shows off and can be retried.
            stop()
            onStopped?("Voice commands stopped. Tap the mic to turn them back on.")
        }
    }

    func stop() {
        guard isListening else { return }
        isListening = false
        task?.cancel()
        task = nil
        request?.endAudio()
        request = nil
        engine.stop()
        engine.inputNode.removeTap(onBus: 0)
        observers.forEach(NotificationCenter.default.removeObserver)
        observers = []
    }

    // MARK: - Private

    private let bufferLock = NSLock()
    nonisolated(unsafe) private var currentRequest: SFSpeechAudioBufferRecognitionRequest?

    nonisolated private func append(_ buffer: AVAudioPCMBuffer) {
        bufferLock.lock()
        let request = currentRequest
        bufferLock.unlock()
        request?.append(buffer)
    }

    private func setCurrent(_ request: SFSpeechAudioBufferRecognitionRequest?) {
        bufferLock.lock()
        currentRequest = request
        bufferLock.unlock()
    }

    private func beginTask() {
        guard isListening, let recognizer else { return }
        let request = SFSpeechAudioBufferRecognitionRequest()
        request.requiresOnDeviceRecognition = true   // audio never leaves the phone
        request.shouldReportPartialResults = true    // act on "done" without waiting for a pause
        request.taskHint = .confirmation
        request.contextualStrings = VoiceCommand.phrases.map { $0.0 }
        self.request = request
        setCurrent(request)
        consumed = 0
        generation += 1
        task = recognizer.recognitionTask(with: request, resultHandler: Self.resultHandler(for: self, generation: generation))
    }

    // Callbacks run on audio and recognizer threads, so they're built outside the main actor and
    // only hop back to it with plain values.
    nonisolated private static func tapBlock(for listener: VoiceCommandListener) -> AVAudioNodeTapBlock {
        { [weak listener] buffer, _ in listener?.append(buffer) }
    }

    nonisolated private static func resultHandler(for listener: VoiceCommandListener, generation: Int)
        -> (SFSpeechRecognitionResult?, Error?) -> Void {
        { [weak listener] result, error in
            let text = result?.bestTranscription.formattedString
            let isFinal = result?.isFinal ?? false
            let failed = error != nil
            Task { @MainActor in
                // A result queued by an earlier task (before a stop or restart) must not act now.
                guard let listener, listener.generation == generation else { return }
                listener.handle(text: text, isFinal: isFinal, failed: failed)
            }
        }
    }

    private func handle(text: String?, isFinal: Bool, failed: Bool) {
        guard isListening else { return }
        if let text {
            let start = text.index(text.startIndex, offsetBy: min(consumed, text.count))
            let fresh = String(text[start...])
            if isEcho(fresh) {
                consumed = text.count   // our own voice through the speaker
            } else {
                let target = RepTarget.parse(fresh, isFinal: isFinal)
                let command = VoiceCommand.parse(fresh)
                if target != nil || command != nil { consumed = text.count }
                if let target { onTarget?(target) }
                if let command { onCommand?(command) }
            }
        }
        // Recognition tasks end after a pause or about a minute: start a fresh one.
        if isFinal || failed {
            task = nil
            request?.endAudio()
            request = nil
            setCurrent(nil)
            Task { @MainActor [weak self] in
                try? await Task.sleep(for: .milliseconds(failed ? 500 : 50))
                self?.beginTask()
            }
        }
    }
}
