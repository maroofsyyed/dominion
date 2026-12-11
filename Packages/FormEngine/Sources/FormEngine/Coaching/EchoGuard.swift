import Foundation

/// Tells the person's voice apart from the coach's own, heard back through the microphone.
///
/// On-device recognition delivers transcripts late, often after the coach's line has ended, so
/// "is the coach speaking right now" isn't enough: the tail of a cue like "Stop higher…" would act as
/// "stop". A blanket quiet window after every line would also drop the answer we most want: an
/// immediate "Good" after "How did that feel?". So after a line ends, heard words are dropped only
/// when every one of them comes from a line the coach just said; anything else gets a very short tail.
public struct EchoGuard: Sendable {
    /// After a line ends, words that all come from it are treated as its echo for this long.
    public static let echoWindow: TimeInterval = 3
    /// Anything else heard this soon after a line ends is still dropped (speaker ring-down).
    /// Kept short: a spoken answer right after a question must get through.
    public static let tail: TimeInterval = 0.15

    private struct Line: Sendable {
        var words: Set<String>
        var endedAt: TimeInterval?
    }

    private var lines: [Line] = []

    public init() {}

    /// The coach started saying `text` at `time`.
    public mutating func coachStarted(_ text: String, at time: TimeInterval) {
        // A new line cuts off any line still marked as playing.
        for i in lines.indices where lines[i].endedAt == nil { lines[i].endedAt = time }
        lines.removeAll { ($0.endedAt ?? time) < time - Self.echoWindow }
        lines.append(Line(words: Self.words(text), endedAt: nil))
    }

    /// The coach's current line finished (or was cut off) at `time`.
    public mutating func coachFinished(at time: TimeInterval) {
        for i in lines.indices where lines[i].endedAt == nil { lines[i].endedAt = time }
    }

    public var isCoachSpeaking: Bool { lines.contains { $0.endedAt == nil } }

    /// True when `heard` (speech since the last command) should be ignored as the coach's own voice.
    public func shouldIgnore(_ heard: String, at now: TimeInterval) -> Bool {
        let words = Self.words(heard)
        guard !words.isEmpty else { return true }
        // While the coach talks the speaker drowns the room; nothing heard is trusted.
        if isCoachSpeaking { return true }
        let recent = lines.filter { ($0.endedAt ?? now) >= now - Self.echoWindow }
        if recent.contains(where: { words.isSubset(of: $0.words) }) { return true }
        if let lastEnd = lines.compactMap(\.endedAt).max(), now - lastEnd < Self.tail { return true }
        return false
    }

    static func words(_ text: String) -> Set<String> {
        Set(VoiceCommand.normalize(text).split(separator: " ").map(String.init))
    }
}
