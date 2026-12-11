import Foundation

/// Hands-free control from across the room. The app turns on-device speech recognition into text;
/// this decides which command, if any, the person just said. What a command does depends on the
/// workout stage, so the app ignores commands that don't fit the moment.
public enum VoiceCommand: String, Sendable, CaseIterable, Equatable {
    case endSet, nextSet, moreRest, repeatLast, mute, unmute
    /// "Show me": the ghost coach demonstrates one clean rep.
    case showForm
    /// Answers to "How did that feel?"
    case feltFine, feltDiscomfort, feltPain

    /// Phrases in plain words. When several match, the one that ends latest wins (what was said
    /// last), then the longer one ("no pain" over "pain", "stop talking" over "stop").
    public static let phrases: [(String, VoiceCommand)] = [
        ("done", .endSet), ("end set", .endSet), ("end the set", .endSet), ("finish set", .endSet),
        ("finished", .endSet), ("stop", .endSet), ("stop set", .endSet), ("that s it", .endSet),
        ("next set", .nextSet), ("next", .nextSet), ("ready", .nextSet), ("let s go", .nextSet),
        ("skip rest", .nextSet), ("skip", .nextSet), ("start", .nextSet), ("start set", .nextSet),
        ("more time", .moreRest), ("more rest", .moreRest), ("add time", .moreRest), ("wait", .moreRest),
        ("hold on", .moreRest),
        ("say again", .repeatLast), ("say that again", .repeatLast), ("repeat", .repeatLast),
        ("what was that", .repeatLast), ("pardon", .repeatLast),
        ("quiet", .mute), ("be quiet", .mute), ("mute", .mute), ("stop talking", .mute),
        ("unmute", .unmute), ("talk to me", .unmute), ("speak up", .unmute),
        ("show me", .showForm), ("show form", .showForm), ("show me the form", .showForm),
        ("how do i do this", .showForm), ("how do i do it", .showForm), ("demonstrate", .showForm),
        ("good", .feltFine), ("felt good", .feltFine), ("fine", .feltFine), ("all good", .feltFine),
        ("great", .feltFine), ("no pain", .feltFine),
        ("not good", .feltDiscomfort), ("not great", .feltDiscomfort), ("not fine", .feltDiscomfort),
        ("discomfort", .feltDiscomfort), ("some discomfort", .feltDiscomfort), ("sore", .feltDiscomfort),
        ("uncomfortable", .feltDiscomfort),
        ("pain", .feltPain), ("painful", .feltPain), ("hurts", .feltPain), ("it hurts", .feltPain),
        ("ouch", .feltPain),
    ]

    /// Lowercase words separated by single spaces, padded so whole-word matching is a substring test.
    static func normalize(_ text: String) -> String {
        let words = text.lowercased().unicodeScalars.map { CharacterSet.letters.contains($0) ? Character($0) : " " }
        return " " + String(words).split(separator: " ").joined(separator: " ") + " "
    }

    /// The command in `text`, or nil. Pass only speech heard since the last command.
    public static func parse(_ text: String) -> VoiceCommand? {
        let haystack = normalize(text)
        var best: (end: String.Index, length: Int, command: VoiceCommand)?
        for (phrase, command) in phrases {
            guard let range = haystack.range(of: " \(phrase) ", options: .backwards) else { continue }
            // The match's last letter, not its trailing space, so overlapping phrases compare fairly.
            let end = haystack.index(before: range.upperBound)
            if let b = best, end < b.end || (end == b.end && phrase.count <= b.length) { continue }
            best = (end, phrase.count, command)
        }
        return best?.command
    }
}

/// What a voice command does, decided from the workout's moment. Pure, so every command is tested in
/// every stage (`VoiceCommandStageTests`); the app only carries out the answer.
public enum VoiceAction: Sendable, Equatable {
    case endSet, nextSet, addRest, repeatLast, mute, unmute, showForm
    case checkIn(SafetyGuard.PainResponse)

    /// Where the workout is when a command arrives.
    public enum Moment: Sendable, Equatable, CaseIterable {
        /// Camera on, waiting for the setup check (or the set hasn't started).
        case setup
        case live
        /// Review sheet before "How did that feel?" is answered.
        case reviewAwaitingCheckIn
        /// Review sheet, check-in answered, rest timer running.
        case resting
        /// Review sheet, check-in answered, no rest running (plan complete, or told to stop).
        case reviewDone
    }

    /// The action for `command` at `moment`, or nil to ignore it rather than guess.
    /// `canContinue` is false after a pain answer stopped the exercise.
    public static func resolve(_ command: VoiceCommand, at moment: Moment, canContinue: Bool = true) -> VoiceAction? {
        switch (command, moment) {
        case (.endSet, .live): return .endSet
        case (.nextSet, .resting), (.nextSet, .reviewDone): return canContinue ? .nextSet : nil
        case (.moreRest, .resting): return .addRest
        case (.repeatLast, _): return .repeatLast
        case (.mute, _): return .mute
        case (.unmute, _): return .unmute
        // The ghost plays over the camera: in setup and during a set, not behind the review sheet.
        case (.showForm, .setup), (.showForm, .live): return .showForm
        case (.feltFine, .reviewAwaitingCheckIn): return .checkIn(.fine)
        case (.feltDiscomfort, .reviewAwaitingCheckIn): return .checkIn(.discomfort)
        case (.feltPain, .reviewAwaitingCheckIn): return .checkIn(.pain)
        default: return nil
        }
    }
}
