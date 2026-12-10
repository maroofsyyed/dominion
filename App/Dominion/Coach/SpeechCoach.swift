import AVFoundation

/// Speaks cues. Safety cues interrupt whatever is playing; others never stack up.
/// Music is ducked only while Dominion is speaking: the audio session is activated per utterance
/// and released (so other audio returns to full volume) when speech finishes.
@MainActor
final class SpeechCoach: NSObject {
    private let synthesizer = AVSpeechSynthesizer()
    private let voice: AVSpeechSynthesisVoice?
    private let audioSession = AVAudioSession.sharedInstance()
    private var isSessionActive = false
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
        synthesizer.speak(silent)
    }

    func say(_ text: String, interrupt: Bool = false) {
        guard !isMuted else { return }
        if synthesizer.isSpeaking {
            guard interrupt else { return }
            synthesizer.stopSpeaking(at: .immediate)
        }
        activateSession()
        let utterance = AVSpeechUtterance(string: text)
        utterance.voice = voice
        utterance.rate = AVSpeechUtteranceDefaultSpeechRate * 1.05
        utterance.preUtteranceDelay = 0
        synthesizer.speak(utterance)
    }

    func stop() {
        synthesizer.stopSpeaking(at: .immediate)
        releaseSession()
    }

    private func activateSession() {
        guard !isSessionActive else { return }
        isSessionActive = (try? audioSession.setActive(true)) != nil
    }

    fileprivate func releaseSession() {
        guard isSessionActive, !synthesizer.isSpeaking else { return }
        isSessionActive = false
        try? audioSession.setActive(false, options: .notifyOthersOnDeactivation)
    }
}

extension SpeechCoach: AVSpeechSynthesizerDelegate {
    nonisolated func speechSynthesizer(_ synthesizer: AVSpeechSynthesizer, didFinish utterance: AVSpeechUtterance) {
        Task { @MainActor in self.releaseSession() }
    }

    nonisolated func speechSynthesizer(_ synthesizer: AVSpeechSynthesizer, didCancel utterance: AVSpeechUtterance) {
        Task { @MainActor in self.releaseSession() }
    }
}
