import XCTest
@testable import FormEngine

final class SetFlowTests: XCTestCase {
    func rep(_ i: Int, clean: Bool = true) -> FormEvent {
        let faults = clean ? [] : [FaultOccurrence(id: "f", title: "F", severity: .warning, worstValue: 1)]
        return .repCompleted(RepSummary(index: i, duration: 2, timeToPeak: 1, extremeValue: 90, faults: faults, timestamp: 0))
    }

    let fault = FormEvent.fault(FaultEvent(faultID: "f", title: "F", cue: "c", severity: .warning, metric: "m",
                                           value: 1, threshold: 0, repIndex: nil, timestamp: 0))

    func testCountsDownToTheTargetThenAsksForBonus() {
        var flow = SetFlow(target: 6, startedAt: 0)
        var said: [SetFlow.Line] = []
        for i in 1...6 { said += flow.process([rep(i)], at: Double(i) * 2) }
        XCTAssertEqual(said, [.count(1), .count(2), .left(3), .left(2), .lastOne, .targetHit])
        XCTAssertEqual(SetFlow.Line.left(3).spoken, "3 left")
        XCTAssertEqual(SetFlow.Line.lastOne.spoken, "Last one")
        XCTAssertEqual(SetFlow.Line.targetHit.spoken, "Target hit. Bonus reps?")
        XCTAssertEqual(flow.counterText, "6")
    }

    func testSmallTargetsStillCountDown() {
        var flow = SetFlow(target: 2, startedAt: 0)
        XCTAssertEqual(flow.process([rep(1)], at: 1), [.lastOne])
        XCTAssertEqual(flow.process([rep(2)], at: 2), [.targetHit])
    }

    func testNeverEndsBeforeTheTargetWhileWorking() {
        var flow = SetFlow(target: 10, startedAt: 0)
        _ = flow.process([rep(1)], at: 2)
        XCTAssertEqual(flow.tick(at: 9.9), [])
        XCTAssertEqual(flow.tick(at: 10.1), [.breather(toGo: 9)], "8 s idle")
        XCTAssertEqual(SetFlow.Line.breather(toGo: 9).spoken, "Take a breath. 9 to go.")
        XCTAssertEqual(flow.tick(at: 20), [], "the breather is said once per pause")
        XCTAssertNil(flow.ended)
        _ = flow.process([rep(2)], at: 25)   // back at it: the clock restarts
        XCTAssertEqual(flow.tick(at: 33.1), [.breather(toGo: 8)])
        XCTAssertEqual(flow.tick(at: 54.9), [])
        XCTAssertEqual(flow.tick(at: 55.1), [.end(.idle)], "30 s idle ends it")
        XCTAssertEqual(flow.ended, .idle)
        XCTAssertEqual(flow.tick(at: 60), [])
    }

    func testPartialRepsCountAsWorking() {
        var flow = SetFlow(target: 10, startedAt: 0)
        _ = flow.process([rep(1)], at: 1)
        let partial = FormEvent.partialRep(PartialRep(progress: 0.5, extremeValue: 120, cue: nil, timestamp: 0))
        _ = flow.process([partial], at: 8)
        XCTAssertEqual(flow.tick(at: 12), [], "8 s since the partial, not since the rep")
    }

    func testNoPromptsOrAutoEndBeforeTheFirstRep() {
        var flow = SetFlow(target: 10, startedAt: 0)
        XCTAssertEqual(flow.tick(at: 100), [])
        XCTAssertNil(flow.ended)
    }

    func testCleanBonusRepsCountAndTheSetEndsFiveSecondsLater() {
        var flow = SetFlow(target: 2, startedAt: 0)
        _ = flow.process([rep(1), rep(2)], at: 2)
        XCTAssertEqual(flow.process([rep(3)], at: 4), [.bonus(1)])
        XCTAssertEqual(flow.counterText, "+1")
        XCTAssertEqual(flow.process([rep(4, clean: false)], at: 6), [.bonusNeedsClean])
        XCTAssertEqual(flow.process([rep(5, clean: false)], at: 7), [], "the hint is said once")
        XCTAssertEqual(flow.process([rep(6)], at: 8), [.bonus(2)])
        XCTAssertEqual(flow.counterText, "+2")
        XCTAssertEqual(flow.tick(at: 12.9), [])
        XCTAssertEqual(flow.tick(at: 13.1), [.end(.bonusWindow)])
    }

    func testTargetHitEndsAfterFiveSecondsWithoutBonus() {
        var flow = SetFlow(target: 1, startedAt: 0)
        _ = flow.process([rep(1)], at: 1)
        XCTAssertEqual(flow.tick(at: 6.1), [.end(.bonusWindow)])
    }

    func testDoneEndsAnyTimeOnce() {
        var flow = SetFlow(target: 10, startedAt: 0)
        XCTAssertEqual(flow.finish(), .end(.done))
        XCTAssertNil(flow.finish())
        XCTAssertEqual(flow.process([rep(1)], at: 1), [])
    }

    func testTargetIsClamped() {
        XCTAssertEqual(SetFlow(target: 0, startedAt: 0).target, 1)
        XCTAssertEqual(SetFlow(target: 500, startedAt: 0).target, 50)
    }

    // MARK: - Clean streak

    func testStreakResetsOnAFaultAndKeepsTheBest() {
        var streak = CleanStreak()
        for i in 1...4 { streak.record(rep(i)) }
        XCTAssertEqual(streak.current, 4)
        streak.record(fault)
        XCTAssertEqual(streak.current, 0, "resets the moment the fault fires")
        streak.record(rep(5, clean: false))
        streak.record(rep(6))
        XCTAssertEqual(streak.current, 1)
        XCTAssertEqual(streak.best, 4)
    }

    func testSummaryRecordAndPromptCarryStreakAndBonus() throws {
        let spec = Fixtures.spec("squat")
        var summary = SetSummary(exercise: spec, target: 3)
        summary.record([rep(1), rep(2, clean: false), rep(3), rep(4), rep(5), rep(6, clean: false)])
        XCTAssertEqual(summary.bestCleanStreak, 3)
        XCTAssertEqual(summary.bonusReps, 2)

        let record = SetRecord(summary: summary, exercise: spec, setNumber: 1)
        XCTAssertEqual(record.bestCleanStreak, 3)
        XCTAssertEqual(record.bonusReps, 2)
        XCTAssertEqual(record.targetReps, 3)
        let decoded = try JSONDecoder().decode(SetRecord.self, from: JSONEncoder().encode(record))
        XCTAssertEqual(decoded, record)

        let prompt = CoachPrompt.setReview(summary, exercise: spec)
        XCTAssertTrue(prompt.contains("BEST CLEAN STREAK: 3 reps in a row"))
        XCTAssertTrue(prompt.contains("BONUS: 2 clean reps past the target"))
        XCTAssertTrue(summary.templateFeedback().contains("2 bonus reps past your target."))
    }

    func testOldRecordsWithoutStreaksStillDecode() throws {
        let spec = Fixtures.spec("squat")
        var record = SetRecord(summary: SetSummary(exercise: spec), exercise: spec, setNumber: 1)
        record.bestCleanStreak = nil
        var json = try JSONSerialization.jsonObject(with: JSONEncoder().encode(record)) as! [String: Any]
        json.removeValue(forKey: "bestCleanStreak")
        json.removeValue(forKey: "bonusReps")
        let data = try JSONSerialization.data(withJSONObject: json)
        XCTAssertNil(try JSONDecoder().decode(SetRecord.self, from: data).bestCleanStreak)
    }

    // MARK: - Voice target

    func testParsesASpokenTarget() {
        XCTAssertEqual(RepTarget.parse("twelve reps"), 12)
        XCTAssertEqual(RepTarget.parse("12 reps"), 12)
        XCTAssertEqual(RepTarget.parse("let's do twenty five reps"), 25)
        XCTAssertEqual(RepTarget.parse("aim for 15"), 15)
        XCTAssertEqual(RepTarget.parse("target ten"), 10)
        XCTAssertEqual(RepTarget.parse("one rep"), 1)
        XCTAssertEqual(RepTarget.parse("ten reps no eight reps"), 8, "the last one said wins")
        XCTAssertNil(RepTarget.parse("eleven twelve"), "counting along isn't a target")
        XCTAssertNil(RepTarget.parse("next set"))
        XCTAssertNil(RepTarget.parse("90 reps"), "out of range")
    }
}
