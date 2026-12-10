import XCTest
@testable import FormEngine

final class SetupCheckTests: XCTestCase {
    func testSideViewSquatIsReady() {
        let result = SetupCheck.evaluate(Synthetic.squat(t: 0, knee: 175, lean: 5), spec: Fixtures.spec("squat"))
        XCTAssertEqual(result.issues, [])
        XCTAssertEqual(result.detectedView, .side)
    }

    func testNoPerson() {
        XCTAssertEqual(SetupCheck.evaluate(nil, spec: Fixtures.spec("squat")).issues, [.noPerson])
    }

    func testWrongCameraAngle() {
        let front = Synthetic.frontStanding(t: 0)
        let squat = SetupCheck.evaluate(front, spec: Fixtures.spec("squat"))
        XCTAssertEqual(squat.detectedView, .front)
        XCTAssertEqual(squat.issues, [.wrongView(expected: .side)])
        XCTAssertEqual(squat.instruction, "Turn side-on to the camera.")
        XCTAssertTrue(SetupCheck.evaluate(front, spec: Fixtures.spec("squat-front")).isReady)
    }

    func testHiddenFeetAndCutOff() {
        var frame = Synthetic.squat(t: 0, knee: 175, lean: 5)
        frame.keypoints[.leftAnkle]?.confidence = 0.1
        frame.keypoints[.rightAnkle]?.confidence = 0.1
        let hidden = SetupCheck.evaluate(frame, spec: Fixtures.spec("squat"))
        XCTAssertEqual(hidden.issues.first, .bodyPartsHidden([.ankle]))
        XCTAssertEqual(hidden.instruction, "I can't see your feet. Step back or move the phone.")

        var cut = Synthetic.squat(t: 0, knee: 175, lean: 5)
        cut.keypoints[.nose] = Keypoint(x: 0.5, y: 0.005, confidence: 0.9)
        XCTAssertTrue(SetupCheck.evaluate(cut, spec: Fixtures.spec("squat")).issues.contains(.cutOff))
    }

    func testTooFar() {
        var frame = Synthetic.squat(t: 0, knee: 175, lean: 5)
        for (j, k) in frame.keypoints {
            frame.keypoints[j] = Keypoint(x: 0.5 + (k.position.x - 0.5) * 0.25, y: 0.5 + (k.position.y - 0.5) * 0.25,
                                          confidence: k.confidence)
        }
        XCTAssertEqual(SetupCheck.evaluate(frame, spec: Fixtures.spec("squat")).issues, [.tooFar])
    }

    func testMonitorNeedsAStableSecond() {
        var monitor = SetupMonitor(spec: Fixtures.spec("squat"))
        let good = { (t: Double) in Synthetic.squat(t: t, knee: 175, lean: 5) }
        XCTAssertFalse(monitor.update(good(0), at: 0).isStable)
        XCTAssertFalse(monitor.update(good(0.5), at: 0.5).isStable)
        XCTAssertFalse(monitor.update(nil, at: 0.7).isStable)
        XCTAssertFalse(monitor.update(good(1.2), at: 1.2).isStable)
        XCTAssertTrue(monitor.update(good(2.3), at: 2.3).isStable)
    }
}

final class FormEvalTests: XCTestCase {
    /// Three squats; only the second leans too far forward.
    func trace() -> PoseTrace {
        let frames = Synthetic.repFrames(reps: 3) { t, p, rep in
            Synthetic.squat(t: t, knee: 175 - 85 * p, lean: 5 + (rep == 2 ? 60 : 25) * p)
        }
        return PoseTrace(exerciseID: "squat", aspectRatio: 1, frames: frames)
    }

    func labels(faultsOnReps: Set<Int>) -> TraceLabels {
        TraceLabels(reps: Synthetic.repWindows(reps: 3).enumerated().map { i, w in
            TraceLabels.Rep(start: w.0, end: w.1, faults: faultsOnReps.contains(i + 1) ? ["forward-lean"] : [])
        })
    }

    func testPerfectLabelsScorePerfectly() throws {
        let report = FormEval.evaluate(trace(), labels: labels(faultsOnReps: [2]), spec: Fixtures.spec("squat"))
        XCTAssertEqual(report.labelledReps, 3)
        XCTAssertEqual(report.detectedReps, 3)
        XCTAssertEqual(report.matchedReps, 3)
        let lean = try XCTUnwrap(report.faults["forward-lean"])
        XCTAssertEqual(lean.precision, 1)
        XCTAssertEqual(lean.recall, 1)
        XCTAssertTrue(report.meets(precision: 0.9, recall: 0.9))
        XCTAssertTrue(report.text.contains("forward-lean: precision 1.00, recall 1.00"), report.text)
    }

    func testMissedFaultLowersRecall() throws {
        let report = FormEval.evaluate(trace(), labels: labels(faultsOnReps: [1, 2]), spec: Fixtures.spec("squat"))
        let lean = try XCTUnwrap(report.faults["forward-lean"])
        XCTAssertEqual(lean.truePositives, 1)
        XCTAssertEqual(lean.falseNegatives, 1)
        XCTAssertEqual(try XCTUnwrap(lean.recall), 0.5, accuracy: 1e-9)
        XCTAssertFalse(report.meets(precision: 0.9, recall: 0.9))
    }

    func testHoldFaultWindows() throws {
        var frames = (0...90).map { Synthetic.plank(t: Double($0) / 30) }
        frames += (91...150).map { Synthetic.plank(t: Double($0) / 30, sag: 0.06) }
        let trace = PoseTrace(exerciseID: "plank", aspectRatio: 1, frames: frames)
        let labels = TraceLabels(faultWindows: [.init(start: 3.0, end: 5.0, fault: "hip-sag")])
        let report = FormEval.evaluate(trace, labels: labels, spec: Fixtures.spec("plank"))
        XCTAssertEqual(report.faults["hip-sag"]?.truePositives, 1)
        XCTAssertEqual(report.faults["hip-sag"]?.falsePositives, 0)
    }

    func testLabelsRoundTripInsideTrace() throws {
        var t = trace()
        t.labels = labels(faultsOnReps: [2])
        let decoded = try JSONDecoder().decode(PoseTrace.self, from: JSONEncoder().encode(t))
        XCTAssertEqual(decoded.labels, t.labels)
    }
}
