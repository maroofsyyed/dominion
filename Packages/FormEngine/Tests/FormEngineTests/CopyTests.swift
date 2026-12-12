import XCTest
@testable import FormEngine

/// Fitness, not medicine: no medical words in anything the coach says or shows. The only exception is
/// `SafetyGuard` (the screening questions and the pain check-in), which exists to send people to a
/// professional, as CLAUDE.md requires.
final class CopyTests: XCTestCase {
    static let medical = try! NSRegularExpression(
        pattern: #"\b(injur\w*|rehab\w*|treat\w*|diagnos\w*|pain-free|therap\w*|cure\w*|heal(s|ing)?|recover\w*|symptom\w*|patient\w*)\b"#,
        options: [.caseInsensitive])

    /// Every fixed line the engine can put on screen or say.
    static var engineLines: [String] {
        var lines: [String] = []
        for spec in Fixtures.library.exercises {
            lines += [spec.name, spec.setup] + spec.faults.flatMap { [$0.title, $0.cue] } + (spec.watchPoints ?? [])
            if let partial = spec.reps?.partialCue { lines.append(partial) }
            lines += CaptureScript.standard(for: spec).blocks.map(\.instruction)
            lines.append(SetSummary(exercise: spec).templateFeedback())
            lines += spec.faults.map { "Main thing to fix: \($0.title.lowercased()). \($0.cue)" }
        }
        let flow: [SetFlow.Line] = [.count(4), .left(3), .left(2), .lastOne, .targetHit, .bonus(2), .bonusNeedsClean,
                                    .breather(toGo: 3), .end(.idle)]
        lines += flow.compactMap(\.spoken)
        lines.append(CuePolicy.trackingLostLine)
        var timer = RestTimer(duration: 90)
        for t in stride(from: 0.0, through: 95, by: 0.5) { if let l = timer.announcement(at: t) { lines.append(l) } }
        return lines
    }

    func testNoMedicalWordsInCoachLines() {
        let offending = Self.engineLines.filter {
            Self.medical.firstMatch(in: $0, range: NSRange($0.startIndex..., in: $0)) != nil
        }
        XCTAssertEqual(offending, [])
    }

    func testTheCheckerCatchesMedicalWords() {
        for bad in ["This helps your injury", "Great for rehab", "We treat knees", "Pain-free squats", "Physical therapy"] {
            XCTAssertNotNil(Self.medical.firstMatch(in: bad, range: NSRange(bad.startIndex..., in: bad)), bad)
        }
    }
}
