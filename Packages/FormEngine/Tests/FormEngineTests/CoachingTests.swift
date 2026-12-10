import XCTest
@testable import FormEngine

final class CoachingTests: XCTestCase {
    func fault(_ id: String, _ severity: Severity, rep: Int? = nil) -> FormEvent {
        .fault(FaultEvent(faultID: id, title: id, cue: "cue-\(id)", severity: severity, metric: "m",
                          value: 1, threshold: 0, repIndex: rep, timestamp: 0))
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

        summary.record(fault("hip-sag", .warning, rep: 2))
        let faulty = CoachPrompt.setReview(summary, exercise: spec)
        XCTAssertTrue(faulty.contains("- hip-sag [warning], 1x, first on rep 2. Suggested cue"), faulty)
        XCTAssertTrue(CoachPrompt.instructions.contains("Never invent"))
    }

    func testAtMostOneCorrectionPerRep() {
        var policy = CuePolicy()
        XCTAssertEqual(policy.consider([fault("a", .warning, rep: 1)], at: 0)?.key, "a")
        XCTAssertNil(policy.consider([fault("b", .warning, rep: 1)], at: 5), "second correction in the same rep")
        XCTAssertEqual(policy.consider([fault("deep", .critical, rep: 1)], at: 5.5)?.key, "deep", "safety still gets through")
        XCTAssertEqual(policy.consider([fault("b", .warning, rep: 2)], at: 9)?.key, "b")
    }

    func testFatigueTrendReachesThePrompt() {
        let spec = Fixtures.spec("push-up")
        var summary = SetSummary(exercise: spec)
        for i in 1...8 {
            let slow = i > 5
            summary.record(.repCompleted(RepSummary(index: i, duration: slow ? 3.0 : 1.8, timeToPeak: 1,
                                                    extremeValue: 90, faults: [], timestamp: 0)))
            if i >= 6 { summary.record(fault("hip-sag", .warning, rep: i)) }
        }
        XCTAssertEqual(summary.topFaults.first?.reps, [6, 7, 8])
        XCTAssertEqual(summary.trend?.tempoRatio ?? 0, 3.0 / 1.8, accuracy: 0.01)
        let prompt = CoachPrompt.setReview(summary, exercise: spec)
        XCTAssertTrue(prompt.contains("FATIGUE: reps slowed from 1.8 s to 3.0 s"), prompt)
        XCTAssertTrue(prompt.contains("first on rep 6"), prompt)
    }

    func testScreeningAndPainCheckIn() {
        XCTAssertEqual(SafetyGuard.screen([:]), .clear)
        XCTAssertEqual(SafetyGuard.screen(["heart": false, "injury": true]), .checkWithProfessional(questionIDs: ["injury"]))
        let squat = Fixtures.spec("squat")
        XCTAssertEqual(SafetyGuard.checkIn(.fine, exercise: squat), .carryOn)
        guard case let .stop(message) = SafetyGuard.checkIn(.pain, exercise: squat) else { return XCTFail() }
        XCTAssertTrue(message.contains("stop bodyweight squat"))
        for q in SafetyGuard.screeningQuestions { XCTAssertTrue(q.text.hasSuffix("?"), q.id) }
    }
}
