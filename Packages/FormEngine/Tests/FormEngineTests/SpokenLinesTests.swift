import XCTest
@testable import FormEngine

/// The coach's own fixed lines must not read as voice commands, or a late transcript of the coach
/// could act on its own words (the listener also ignores words heard while, and just after, it speaks).
final class SpokenLinesTests: XCTestCase {
    /// Lines spoken during a live set: none may parse as "end the set".
    func testLiveLinesNeverEndTheSet() {
        var lines: [String] = []
        for spec in Fixtures.library.exercises {
            lines += spec.faults.map(\.cue)
            if let partial = spec.reps?.partialCue { lines.append(partial) }
            lines.append(spec.setup)
            lines += CaptureScript.standard(for: spec).blocks.map(\.instruction)
        }
        lines.append(CuePolicy.trackingLostLine)
        let flowLines: [SetFlow.Line] = [.count(4), .left(3), .left(2), .lastOne, .targetHit, .bonus(1),
                                         .bonusNeedsClean, .breather(toGo: 5)]
        lines += flowLines.compactMap(\.spoken)
        let offending = lines.filter { VoiceCommand.parse($0) == .endSet }
        XCTAssertEqual(offending, [], "live lines that would end the set")
        XCTAssertEqual(lines.filter { VoiceCommand.parse($0) == .showForm }, [], "lines that would open the ghost coach")
        // The target is locked while live, so script lines like "Next 3 reps" can't change it. Setup
        // lines are spoken while it can.
        let setupLines = Fixtures.library.exercises.map(\.setup)
        XCTAssertEqual(setupLines.filter { RepTarget.parse($0) != nil }, [], "setup lines that would change the target")
    }

    /// Lines spoken on the review sheet before the pain answer: none may answer it, skip rest or add rest.
    func testReviewLinesNeverAnswerForThePerson() {
        var lines: [String] = []
        for spec in Fixtures.library.exercises {
            lines.append(SetSummary(exercise: spec).templateFeedback())
            lines += spec.faults.map { "Main thing to fix: \($0.title.lowercased()) (once). \($0.cue)" }
        }
        lines += ["Form looked solid. Keep it up.", "How did that feel?"]
        let acting: Set<VoiceCommand> = [.feltFine, .feltDiscomfort, .feltPain, .nextSet, .moreRest]
        let offending = lines.filter { VoiceCommand.parse($0).map(acting.contains) ?? false }
        XCTAssertEqual(offending, [], "review lines that would act as the person's answer")
    }
}
