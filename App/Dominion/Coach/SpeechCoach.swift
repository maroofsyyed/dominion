import AVFoundation
import FormEngine
import QuartzCore

/// Speaks cues. Safety cues interrupt whatever is playing; others never stack up.
/// Music is ducked only while Dominion is speaking: the audio session is activated per utterance
/// and released (so other audio returns to full volume) when speech finishes.
@MainActor
final class SpeechCoach: NSObject {
    private let synthesizer = AVSpeechSynthesizer()
    private let voice: AVSpeechSynthesisVoice?
    private let audioSession = AVAudioSession.sharedInstance()
    private var isSessionActive = false
    /// The silent warm-up utterance may be interrupted by anything real.
    private var isPrewarming = false
    var isMuted = false {
        didSet { if isMuted { stop() } }
    }

    override init() {
        // Prefer an enhanced/premium voice if the user has one installed.
        let english = AVSpeechSynthesisVoice.speechVoices().filter { $0.language.hasPrefix("en") }
        voice = english.first { $0.quality == .premium } ?? english.first { $0.quality == .enhanced }
            ?? AVSpeechSynthesisVoice(language: "en-US")
        super.init()
        synthesizer.delegate = self
        // Duck music instead of stopping it, and keep speaking with the silent switch on.
        try? audioSession.setCategory(.playback, mode: .voicePrompt, options: [.duckOthers, .mixWithOthers])
        prewarm()
    }

    /// The first utterance pays a startup cost; pay it before the set starts.
    private func prewarm() {
        let silent = AVSpeechUtterance(string: " ")
        silent.volume = 0
        silent.voice = voice   // load the voice we will actually use; it has the biggest first-use cost
        isPrewarming = true
        synthesizer.speak(silent)
    }

    /// Returns false when the line was not spoken (muted, or busy and not allowed to interrupt).
    @discardableResult
    func say(_ text: String, interrupt: Bool = false) -> Bool {
        guard !isMuted else { return false }
        if synthesizer.isSpeaking {
            guard interrupt || isPrewarming else { return false }
            synthesizer.stopSpeaking(at: .immediate)
        }
        isPrewarming = false
        activateSession()
        echo.coachStarted(text, at: CACurrentMediaTime())
        let utterance = AVSpeechUtterance(string: text)
        utterance.voice = voice
        utterance.rate = AVSpeechUtteranceDefaultSpeechRate * 1.05
        utterance.preUtteranceDelay = 0
        synthesizer.speak(utterance)
        return true
    }

    var isSpeaking: Bool { synthesizer.isSpeaking }

    /// What the coach said recently, so voice commands can tell its echo from the person.
    private var echo = EchoGuard()

    /// True when words heard by the microphone are the coach's own line coming back (`EchoGuard`):
    /// dropped only if they match what was just said, or arrive within a 0.15 s tail.
    func isEcho(_ heard: String) -> Bool {
        echo.shouldIgnore(heard, at: CACurrentMediaTime())
    }

    /// While voice commands are on, the session records too and stays active between lines
    /// (deactivating it would stop the microphone). Music mixes in without ducking meanwhile.
    private(set) var isListening = false

    func setListening(_ on: Bool) throws {
        guard on != isListening else { return }
        if on {
            try audioSession.setCategory(.playAndRecord, mode: .default,
                                         options: [.mixWithOthers, .defaultToSpeaker, .allowBluetoothA2DP])
            try audioSession.setActive(true)
            isSessionActive = true
            isListening = true
        } else {
            isListening = false
            try? audioSession.setCategory(.playback, mode: .voicePrompt, options: [.duckOthers, .mixWithOthers])
            releaseSession()
        }
    }

    func stop() {
        synthesizer.stopSpeaking(at: .immediate)
        releaseSession()
    }

    private func activateSession() {
        guard !isSessionActive else { return }
        isSessionActive = (try? audioSession.setActive(true)) != nil
    }

    fileprivate func finished() {
        // An interrupted line's cancel arrives after the next line started: only a quiet
        // synthesizer means the coach has stopped talking.
        if !synthesizer.isSpeaking { echo.coachFinished(at: CACurrentMediaTime()) }
        isPrewarming = false
        releaseSession()
    }

    private func releaseSession() {
        guard isSessionActive, !synthesizer.isSpeaking, !isListening else { return }
        isSessionActive = false
        try? audioSession.setActive(false, options: .notifyOthersOnDeactivation)
    }
}

extension SpeechCoach: AVSpeechSynthesizerDelegate {
    nonisolated func speechSynthesizer(_ synthesizer: AVSpeechSynthesizer, didFinish utterance: AVSpeechUtterance) {
        Task { @MainActor in self.finished() }
    }

    nonisolated func speechSynthesizer(_ synthesizer: AVSpeechSynthesizer, didCancel utterance: AVSpeechUtterance) {
        Task { @MainActor in self.finished() }
    }
}
