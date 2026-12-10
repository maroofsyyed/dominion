import XCTest
@testable import FormEngine

final class CoachingTests: XCTestCase {
    func fault(_ id: String, _ severity: Severity, at t: Double = 0) -> FormEvent {
        .fault(FaultEvent(faultID: id, title: id, cue: "cue-\(id)", severity: severity, metric: "m",
                          value: 1, threshold: 0, repIndex: 1, timestamp: t))
    }

    func cleanRep(_ i: Int) -> FormEvent {
        .repCompleted(RepSummary(index: i, duration: 2, timeToPeak: 1, extremeValue: 90, faults: [], timestamp: 0))
    }

    func testPicksTheMostSevereCue() {
        var policy = CuePolicy()
        let cue = policy.consider([fault("a", .info), fault("b", .critical), fault("c", .warning)], at: 0)
        XCTAssertEqual(cue?.key, "b")
    }

    func testDoesNotNag() {
        var policy = CuePolicy()
        XCTAssertNotNil(policy.consider([fault("a", .warning)], at: 0))
        XCTAssertNil(policy.consider([fault("b", .warning)], at: 1), "min gap between cues")
        XCTAssertNil(policy.consider([fault("a", .warning)], at: 5), "same cue inside cooldown")
        XCTAssertEqual(policy.consider([fault("b", .warning)], at: 5)?.key, "b")
        XCTAssertEqual(policy.consider([fault("a", .warning)], at: 11)?.key, "a")
    }

    func testSafetyCuesBypassTheGap() {
        var policy = CuePolicy()
        XCTAssertNotNil(policy.consider([fault("a", .warning)], at: 0))
        XCTAssertEqual(policy.consider([fault("deep", .critical)], at: 0.5)?.key, "deep")
        XCTAssertNil(policy.consider([fault("deep", .critical)], at: 1.0))
        XCTAssertEqual(policy.consider([fault("deep", .critical)], at: 4.0)?.key, "deep")
    }

    func testPraisesCleanStreaks() {
        var policy = CuePolicy()
        var cues: [Cue] = []
        for i in 1...5 {
            if let c = policy.consider([cleanRep(i)], at: Double(i) * 3) { cues.append(c) }
        }
        XCTAssertEqual(cues.map(\.kind), [.praise])
        XCTAssertTrue(cues[0].text.contains("5 clean reps"))
    }

    func testSetSummaryAndTemplateFeedback() {
        let spec = Fixtures.spec("squat")
        let engine = FormEngine(spec: spec, configuration: Fixtures.noSmoothing)
        let frames = Synthetic.repFrames(reps: 4) { t, p in
            Synthetic.squat(t: t, knee: 175 - 85 * p, lean: 5 + 60 * p)
        }
        var summary = SetSummary(exercise: spec)
        summary.record(Synthetic.events(engine, frames))
        XCTAssertEqual(summary.reps.count, 4)
        XCTAssertEqual(summary.cleanReps, 0)
        XCTAssertEqual(summary.topFaults.first?.id, "forward-lean")
        XCTAssertEqual(summary.topFaults.first?.count, 4)
        let text = summary.templateFeedback()
        XCTAssertTrue(text.contains("4 reps, 0 clean."), text)
        XCTAssertTrue(text.contains("excessive forward lean"), text)
    }

    func testPromptOnlyContainsMeasuredFaults() {
        let spec = Fixtures.spec("push-up")
        var summary = SetSummary(exercise: spec)
        summary.record([cleanRep(1), cleanRep(2)])
        let clean = CoachPrompt.setReview(summary, exercise: spec, setNumber: 2)
        XCTAssertTrue(clean.contains("EXERCISE: Push-up (set 2)"))
        XCTAssertTrue(clean.contains("MEASURED FAULTS:\n- none"))

        summary.record(fault("hip-sag", .warning))
        let faulty = CoachPrompt.setReview(summary, exercise: spec)
        XCTAssertTrue(faulty.contains("- hip-sag [warning], 1x."))
        XCTAssertTrue(CoachPrompt.instructions.contains("Never invent"))
    }
}
