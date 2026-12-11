import XCTest
@testable import FormEngine

final class ProgressionTests: XCTestCase {
    var calendar: Calendar = {
        var c = Calendar(identifier: .gregorian)
        c.timeZone = TimeZone(identifier: "UTC")!
        return c
    }()

    /// 2026-12-01 09:00 UTC plus `d` days.
    func day(_ d: Int, hour: Int = 9) -> Date {
        Date(timeIntervalSince1970: 1_796_083_200 + Double(d - 1) * 86_400 + Double(hour) * 3_600)
    }

    func set(_ id: String, reps: Int, clean: Int? = nil, on date: Date, pain: SafetyGuard.PainResponse? = nil,
             fault: String? = nil) -> SetRecord {
        let spec = Fixtures.spec(id)
        var summary = SetSummary(exercise: spec)
        for i in 1...max(reps, 1) where reps > 0 {
            let faulty = i > (clean ?? reps)
            if faulty, let fault, let f = spec.faults.first(where: { $0.id == fault }) {
                summary.record(.fault(FaultEvent(faultID: f.id, title: f.title, cue: f.cue, severity: f.severity,
                                                 metric: f.metric, value: 0, threshold: 0, repIndex: i, timestamp: Double(i))))
            }
            let occurrence = faulty ? [FaultOccurrence(id: fault ?? "x", title: "x", severity: .warning, worstValue: 0)] : []
            summary.record(.repCompleted(RepSummary(index: i, duration: 2, timeToPeak: 1, extremeValue: 100,
                                                    faults: occurrence, timestamp: Double(i) * 2)))
        }
        return SetRecord(summary: summary, exercise: spec, setNumber: 1, date: date, pain: pain)
    }

    func plan(_ id: String, _ history: [SetRecord], now: Date? = nil) -> SessionPlan {
        Progression.plan(for: Fixtures.spec(id), history: history, library: Fixtures.library,
                         now: now ?? day(5), calendar: calendar)
    }

    func testFirstPlan() {
        XCTAssertEqual(plan("squat", []).label, "3 × 8")
        XCTAssertEqual(plan("plank", []).label, "3 × 30 s")
    }

    func testCleanSessionAddsARep() {
        let p = plan("squat", [set("squat", reps: 10, on: day(3)), set("squat", reps: 9, on: day(3, hour: 10))])
        XCTAssertEqual(p.targetReps, 10, "weakest set + 1")
        XCTAssertEqual(p.reason, "Every set was clean last time. One more rep per set.")
    }

    func testOnlyTheLastEarlierSessionCountsAndTodayIsIgnored() {
        let history = [set("squat", reps: 20, on: day(1)), set("squat", reps: 10, on: day(3)),
                       set("squat", reps: 4, on: day(5, hour: 7))]
        XCTAssertEqual(plan("squat", history, now: day(5, hour: 18)).targetReps, 11)
    }

    func testSloppyFormKeepsTheRepsAndNamesTheFault() {
        let p = plan("squat", [set("squat", reps: 10, clean: 6, on: day(3), fault: "forward-lean")])
        XCTAssertEqual(p.targetReps, 10)
        XCTAssertEqual(p.reason, "Keep the reps and fix one thing: excessive forward lean.")
    }

    func testDiscomfortHoldsAndPainBacksOff() {
        XCTAssertEqual(plan("squat", [set("squat", reps: 10, on: day(3), pain: .discomfort)]).label, "3 × 10")
        let easy = plan("squat", [set("squat", reps: 10, on: day(3), pain: .pain)])
        XCTAssertEqual(easy.label, "2 × 8")
        XCTAssertTrue(easy.reason.contains("go easy"))
    }

    func testGraduatesToTheHarderVariation() {
        let p = plan("knee-push-up", [set("knee-push-up", reps: 15, on: day(3))])
        XCTAssertEqual(p.tryHarder, "push-up")
        XCTAssertTrue(p.reason.hasSuffix("you're ready to try push-up."), p.reason)

        // No harder variation in the ladder: keep what they can do, never drop below it.
        XCTAssertNil(Fixtures.spec("glute-bridge").harder)
        let top = plan("glute-bridge", [set("glute-bridge", reps: 20, on: day(3))])
        XCTAssertEqual(top.targetReps, 20)
        XCTAssertNil(top.tryHarder)
    }

    func testHoldsAddFiveSeconds() {
        let spec = Fixtures.spec("plank")
        var summary = SetSummary(exercise: spec)
        summary.recordHoldInProgress(seconds: 31)
        let p = plan("plank", [SetRecord(summary: summary, exercise: spec, setNumber: 1, date: day(3))])
        XCTAssertEqual(p.label, "3 × 36 s")
    }

    func testLadderPointsAtRealExercisesOfTheSameModeWithoutCycles() {
        let library = Fixtures.library
        for spec in library.exercises {
            var seen: Set<String> = [spec.id]
            var current = spec
            while let next = current.harder {
                guard let harder = library[next] else { return XCTFail("\(current.id) → unknown \(next)") }
                XCTAssertEqual(harder.mode, current.mode, "\(current.id) → \(next)")
                XCTAssertTrue(seen.insert(next).inserted, "cycle at \(next)")
                current = harder
            }
        }
    }

    func testPromptCarriesTheTarget() {
        let spec = Fixtures.spec("squat")
        var summary = SetSummary(exercise: spec)
        for i in 1...9 {
            summary.record(.repCompleted(RepSummary(index: i, duration: 2, timeToPeak: 1, extremeValue: 100,
                                                    faults: [], timestamp: Double(i))))
        }
        let target = SessionPlan(exerciseID: "squat", sets: 3, targetReps: 10, reason: "")
        let prompt = CoachPrompt.setReview(summary, exercise: spec, plan: target)
        XCTAssertTrue(prompt.contains("TARGET: 3 sets of 10 reps; this set: 9 reps, 9 clean"), prompt)
        XCTAssertTrue(CoachPrompt.instructions.contains("whether this set reached it"))
    }
}
