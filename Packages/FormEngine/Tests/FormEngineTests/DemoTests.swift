import XCTest
@testable import FormEngine

/// The demo mode drives the real engine, so screenshots show real behaviour: these tests pin that the
/// synthetic motion passes the setup check, counts reps, fires the spec's faults and loses tracking.
final class DemoTests: XCTestCase {
    /// Runs `seconds` of demo motion at 30 fps through a fresh engine (default smoothing, like the app).
    private func run(_ id: String, _ script: DemoScript, seconds: Double,
                     framing: DemoMotion.Framing = .full) -> (results: [FrameResult], setupReady: Bool, motion: DemoMotion) {
        let spec = Fixtures.spec(id)
        let motion = DemoMotion(spec: spec, script: script, framing: framing)
        let engine = FormEngine(spec: spec)
        var monitor = SetupMonitor(spec: spec)
        var ready = false
        var results: [FrameResult] = []
        for i in 0..<Int(seconds * 30) {
            let t = Double(i) / 30
            let frame = motion.frame(at: t, timestamp: 100 + t)
            if monitor.update(frame, at: t).isStable { ready = true }
            results.append(engine.process(frame))
        }
        return (results, ready, motion)
    }

    private func faults(_ results: [FrameResult]) -> [FaultEvent] {
        results.flatMap(\.events).faults
    }

    func testCleanRepsPassSetupAndCountEveryRep() {
        for id in ["squat", "push-up", "lunge", "glute-bridge"] {
            let seconds = DemoMotion.leadIn + 4 * DemoMotion.cycle + 0.5
            let (results, ready, _) = run(id, .clean, seconds: seconds)
            XCTAssertTrue(ready, "\(id): setup check never passed")
            XCTAssertEqual(results.last?.repCount, 4, "\(id): wrong rep count")
            XCTAssertTrue(faults(results).isEmpty, "\(id): clean reps fired \(faults(results).map(\.faultID))")
        }
    }

    func testFaultScriptFiresTheSpecsFault() {
        let expected = ["squat": "forward-lean", "push-up": "hip-sag", "lunge": "forward-lean",
                        "glute-bridge": "feet-too-far", "plank": "hip-sag"]
        for (id, fault) in expected {
            let seconds = DemoMotion.leadIn + 3 * DemoMotion.cycle
            let (results, ready, _) = run(id, .faults, seconds: seconds)
            XCTAssertTrue(ready, "\(id): setup check never passed")
            XCTAssertTrue(faults(results).contains { $0.faultID == fault }, "\(id): \(fault) never fired")
        }
    }

    func testPlankCleanHoldsWithoutFaultsAndHoldScriptSags() {
        let (clean, ready, _) = run("plank", .clean, seconds: 10)
        XCTAssertTrue(ready)
        XCTAssertGreaterThan(clean.last?.holdSeconds ?? 0, 5)
        XCTAssertTrue(faults(clean).isEmpty)
        let (sagging, _, _) = run("plank", .hold, seconds: 14)
        XCTAssertTrue(faults(sagging).contains { $0.faultID == "hip-sag" })
    }

    func testLostScriptDropsTrackingAfterTwoReps() {
        let seconds = DemoMotion.leadIn + 2 * DemoMotion.cycle + 3
        let (results, _, motion) = run("squat", .lost, seconds: seconds)
        XCTAssertEqual(results.last?.repCount, 2)
        XCTAssertTrue(motion.isLost(at: seconds - 0.1))
        if case .lost = results.last?.tracking {} else { XCTFail("tracking should be lost, got \(String(describing: results.last?.tracking))") }
    }

    /// Every exercise can leave setup in demo mode, including front-view ones (CodeAnt review).
    func testEveryExercisePassesSetup() {
        for spec in Fixtures.library.exercises {
            let (_, ready, _) = run(spec.id, .clean, seconds: 3)
            XCTAssertTrue(ready, "\(spec.id) (\(spec.cameraView)) never passed setup")
        }
    }

    func testFeetHiddenKeepsSetupOnStepBack() {
        let spec = Fixtures.spec("squat")
        let motion = DemoMotion(spec: spec, script: .clean, framing: .feetHidden)
        let check = SetupCheck.evaluate(motion.frame(at: 0, timestamp: 0), spec: spec)
        XCTAssertFalse(check.isReady)
        XCTAssertNotNil(check.instruction)
    }

    func testEveryExerciseProducesAFrameInsideTheImage() {
        for spec in Fixtures.library.exercises {
          for script in DemoScript.allCases {
            let frame = DemoMotion(spec: spec, script: script).frame(at: 3, timestamp: 3)
            for k in frame.keypoints.values {
                XCTAssertTrue((0...1).contains(k.position.x) && (0...1).contains(k.position.y), "\(spec.id) \(script) off screen")
            }
          }
        }
    }

    // MARK: - History

    func testSeededHistoryGivesEveryExerciseAPlanFromItsLastSession() {
        let now = Date()
        let records = DemoHistory.records(days: 14, library: Fixtures.library, now: now)
        XCTAssertFalse(records.contains { Calendar.current.isDateInToday($0.date) }, "today stays empty")
        for id in DemoHistory.exerciseIDs {
            let spec = Fixtures.spec(id)
            let mine = records.filter { $0.exerciseID == id }
            XCTAssertFalse(mine.isEmpty, id)
            let plan = Progression.plan(for: spec, history: mine, library: Fixtures.library, now: now)
            XCTAssertNotEqual(plan, Progression.firstPlan(for: spec), "\(id): plan ignored history")
            XCTAssertEqual(plan.sets, 3)
        }
    }

    func testSquatPlanAfterSeededHistoryIsOneMoreRepThanTheWeakestSet() {
        let now = Date()
        let records = DemoHistory.records(days: 14, library: Fixtures.library, now: now)
            .filter { $0.exerciseID == "squat" }
        let lastDay = records.map(\.date).max()!
        let last = records.filter { Calendar.current.isDate($0.date, inSameDayAs: lastDay) }
        let weakest = last.map(\.reps).min()!
        let plan = Progression.plan(for: Fixtures.spec("squat"), history: records, library: Fixtures.library, now: now)
        // The last session is mostly clean (≥ 80 %), so the target goes up by one.
        XCTAssertEqual(plan.label, "3 × \(weakest + 1)")
    }

    func testZeroDaysSeedsNothing() {
        XCTAssertTrue(DemoHistory.records(days: 0, library: Fixtures.library).isEmpty)
    }
}
