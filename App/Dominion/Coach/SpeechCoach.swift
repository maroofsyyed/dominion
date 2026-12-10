import AVFoundation

/// Speaks cues. Safety cues interrupt whatever is playing; others never stack up.
@MainActor
final class SpeechCoach {
    private let synthesizer = AVSpeechSynthesizer()
    private let voice: AVSpeechSynthesisVoice?
    var isMuted = false

    init() {
        // Prefer an enhanced/premium voice if the user has one installed.
        let english = AVSpeechSynthesisVoice.speechVoices().filter { $0.language.hasPrefix("en") }
        voice = english.first { $0.quality == .premium } ?? english.first { $0.quality == .enhanced }
            ?? AVSpeechSynthesisVoice(language: "en-US")

        // Duck music instead of stopping it, and keep speaking with the silent switch on.
        try? AVAudioSession.sharedInstance().setCategory(.playback, mode: .voicePrompt,
                                                         options: [.duckOthers, .mixWithOthers])
        try? AVAudioSession.sharedInstance().setActive(true)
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
        let utterance = AVSpeechUtterance(string: text)
        utterance.voice = voice
        utterance.rate = AVSpeechUtteranceDefaultSpeechRate * 1.05
        utterance.preUtteranceDelay = 0
        synthesizer.speak(utterance)
    }

    func stop() {
        synthesizer.stopSpeaking(at: .immediate)
    }
}
