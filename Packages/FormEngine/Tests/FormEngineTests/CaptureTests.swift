import XCTest
@testable import FormEngine

final class CaptureScriptTests: XCTestCase {
    func testStandardRepScriptBracketsFaultsWithCleanReps() {
        let script = CaptureScript.standard(for: Fixtures.spec("squat"))
        XCTAssertEqual(script.blocks.map(\.reps), [4, 3, 2])
        XCTAssertEqual(script.blocks.map(\.fault), [nil, "forward-lean", nil])
        XCTAssertEqual(script.expectedReps, 9)
        XCTAssertEqual(script.blocks[1].instruction, "Next 3 reps: excessive forward lean, on purpose.")
    }

    func testNeverScriptsACriticalFault() {
        let dip = Fixtures.spec("dip")
        XCTAssertTrue(dip.faults.contains { $0.severity == .critical })
        let script = CaptureScript.standard(for: dip)
        let scripted = Set(script.blocks.compactMap(\.fault))
        for fault in dip.faults where fault.severity == .critical {
            XCTAssertFalse(scripted.contains(fault.id), "\(fault.id) is a safety fault and must not be scripted")
        }
    }

    func testEveryLibraryScriptIsUsable() {
        for spec in Fixtures.library.exercises {
            let script = CaptureScript.standard(for: spec)
            XCTAssertFalse(script.blocks.isEmpty, spec.id)
            let known = Set(spec.faults.map(\.id))
            for fault in script.blocks.compactMap(\.fault) { XCTAssertTrue(known.contains(fault), spec.id) }
            if spec.mode == .reps { XCTAssertGreaterThan(script.expectedReps, 0, spec.id) }
            else { XCTAssertGreaterThan(script.expectedSeconds, 0, spec.id) }
        }
    }

    func testBlockLookup() {
        let script = CaptureScript.standard(for: Fixtures.spec("squat"))
        XCTAssertEqual(script.blockIndex(forRep: 0), 0)
        XCTAssertEqual(script.blockIndex(forRep: 4), 0)
        XCTAssertEqual(script.blockIndex(forRep: 5), 1)
        XCTAssertEqual(script.blockIndex(forRep: 9), 2)
        XCTAssertNil(script.blockIndex(forRep: 10))

        let hold = CaptureScript.standard(for: Fixtures.spec("plank"))
        XCTAssertEqual(hold.blockIndex(atHoldSeconds: 0), 0)
        XCTAssertEqual(hold.blockIndex(atHoldSeconds: 8), 1)
        XCTAssertNil(hold.blockIndex(atHoldSeconds: hold.expectedSeconds))
    }

    func testRepLabelsFollowTheScript() throws {
        let script = CaptureScript.standard(for: Fixtures.spec("squat"))
        let windows = (0..<9).map { (start: Double($0) * 3, end: Double($0) * 3 + 2) }
        let labels = try XCTUnwrap(script.labels(repWindows: windows))
        XCTAssertEqual(labels.labeller, "script")
        XCTAssertEqual(labels.reps.map(\.faults), [[], [], [], [], ["forward-lean"], ["forward-lean"], ["forward-lean"], [], []])
    }

    func testCountMismatchGivesNoLabels() {
        let script = CaptureScript.standard(for: Fixtures.spec("squat"))
        let windows = (0..<8).map { (start: Double($0) * 3, end: Double($0) * 3 + 2) }
        XCTAssertNil(script.labels(repWindows: windows), "can't tell which rep was which")
    }

    func testHoldLabelsAreTimedFromHoldStart() {
        let script = CaptureScript.standard(for: Fixtures.spec("plank"))
        let labels = script.labels(holdStart: 2)
        XCTAssertEqual(labels.faultWindows.map(\.fault), ["hip-sag", "hip-pike"])
        XCTAssertEqual(labels.faultWindows[0].start, 10, accuracy: 1e-9)
        XCTAssertEqual(labels.faultWindows[0].end, 17, accuracy: 1e-9)
        XCTAssertEqual(labels.faultWindows[1].start, 22, accuracy: 1e-9)
    }
}

final class TraceRecorderTests: XCTestCase {
    func testCapsFramesAndRoundTrips() throws {
        var recorder = TraceRecorder(maxFrames: 3)
        for i in 0..<5 { recorder.append(Synthetic.squat(t: 10 + Double(i) / 30, knee: 170, lean: 5)) }
        XCTAssertEqual(recorder.frames.count, 3)
        XCTAssertTrue(recorder.truncated)
        XCTAssertEqual(recorder.origin, 10)

        let script = CaptureScript.standard(for: Fixtures.spec("squat"))
        let trace = PoseTrace(exerciseID: "squat", aspectRatio: recorder.aspectRatio, frames: recorder.frames,
                              script: script, recordedAt: "2026-12-11T09:00:00Z")
        let decoded = try JSONDecoder().decode(PoseTrace.self, from: JSONEncoder().encode(trace))
        XCTAssertEqual(decoded.script, script)
        XCTAssertEqual(decoded.frames.first?.t, 0, "trace time starts at the first frame")
    }

    func testOldTracesWithoutScriptStillDecode() throws {
        let json = #"{"version":1,"exerciseID":"squat","aspectRatio":1,"frames":[]}"#
        let trace = try JSONDecoder().decode(PoseTrace.self, from: Data(json.utf8))
        XCTAssertNil(trace.script)
        XCTAssertNil(trace.labels)
    }
}

final class EvalSuiteTests: XCTestCase {
    /// A person following the standard squat script: reps 5–7 lean forward.
    func scriptedSquat(reps: Int = 9) -> PoseTrace {
        let script = CaptureScript.standard(for: Fixtures.spec("squat"))
        let frames = Synthetic.repFrames(reps: reps) { t, p, rep in
            Synthetic.squat(t: t, knee: 175 - 85 * p, lean: 5 + ((5...7).contains(rep) ? 60 : 25) * p)
        }
        let windows = Synthetic.repWindows(reps: reps).map { (start: $0.0, end: $0.1) }
        return PoseTrace(exerciseID: "squat", aspectRatio: 1, frames: frames,
                         labels: script.labels(repWindows: windows), script: script)
    }

    func testScriptedSquatScoresPerfectly() throws {
        let suite = EvalSuite.run([("a.json", scriptedSquat())], library: Fixtures.library)
        let squat = try XCTUnwrap(suite.results.first)
        XCTAssertEqual(squat.recordings, 1)
        XCTAssertEqual(squat.labelledRecordings, 1)
        XCTAssertEqual(squat.countAccuracy, 1)
        XCTAssertEqual(squat.report.matchedReps, 9)
        XCTAssertEqual(squat.report.faults["forward-lean"]?.truePositives, 3)
        XCTAssertEqual(squat.report.faults["forward-lean"]?.falsePositives, 0)
        XCTAssertTrue(squat.meets(precision: 0.9, recall: 0.9), squat.text)
    }

    func testShortSetFailsTheCountGate() throws {
        // The person stopped a rep early: the script expected 9, the engine (rightly) saw 8.
        let suite = EvalSuite.run([("short.json", scriptedSquat(reps: 8))], library: Fixtures.library)
        let squat = try XCTUnwrap(suite.results.first)
        XCTAssertEqual(squat.labelledRecordings, 0)
        XCTAssertEqual(squat.exactCounts, 0)
        XCTAssertFalse(squat.meets(precision: 0.5, recall: 0.5))
        XCTAssertTrue(squat.text.contains("rep count exact in 0 of 1"), squat.text)
    }

    func testRecordingsMergePerExerciseAndUnknownsAreSkipped() throws {
        var stray = scriptedSquat()
        stray.exerciseID = "handstand"
        let suite = EvalSuite.run([("a.json", scriptedSquat()), ("b.json", scriptedSquat()), ("c.json", stray)],
                                  library: Fixtures.library)
        XCTAssertEqual(suite.results.map(\.exerciseID), ["squat"])
        XCTAssertEqual(suite.results[0].recordings, 2)
        XCTAssertEqual(suite.results[0].report.faults["forward-lean"]?.truePositives, 6)
        XCTAssertEqual(suite.skipped, ["c.json: unknown exercise handstand"])
    }

    func testPhantomRepFailsTheGate() throws {
        // Hand-labelled, no script: the labeller saw 8 reps but the engine counted 9.
        var trace = scriptedSquat()
        trace.script = nil
        trace.labels?.reps.removeLast()
        let suite = EvalSuite.run([("hand.json", trace)], library: Fixtures.library)
        let squat = try XCTUnwrap(suite.results.first)
        XCTAssertEqual(squat.report.labelledReps, 8)
        XCTAssertEqual(squat.report.detectedReps, 9)
        XCTAssertEqual(squat.report.matchedReps, 8)
        XCTAssertFalse(squat.meets(precision: 0.5, recall: 0.5), "an extra detected rep must fail the gate")
    }

    func testUntestedFaultsFailTheGate() throws {
        // Dip's too-deep is a safety fault and never scripted, so scripted data alone can't validate dip.
        let dip = Fixtures.spec("dip")
        let script = CaptureScript.standard(for: dip)
        let trace = PoseTrace(exerciseID: "dip", aspectRatio: 1, frames: [], labels: TraceLabels(reps: []),
                              script: script)
        let result = try XCTUnwrap(EvalSuite.run([("dip.json", trace)], library: Fixtures.library).results.first)
        XCTAssertTrue(result.untestedFaults.contains("too-deep"))
        XCTAssertFalse(result.meets(precision: 0.5, recall: 0.5))
        XCTAssertTrue(result.text.contains("too-deep: precision n/a, recall n/a"), result.text)
        XCTAssertTrue(result.text.contains("[untested: no labelled examples]"), result.text)
    }

    func testUnlabelledRecordingsAreNotEvidence() throws {
        var trace = scriptedSquat()
        trace.script = nil
        trace.labels = nil
        let result = try XCTUnwrap(EvalSuite.run([("raw.json", trace)], library: Fixtures.library).results.first)
        XCTAssertEqual(result.shortfalls(precision: 0.5, recall: 0.5).first, "no labelled recordings")
    }

    func testGateNeverPassesWithoutData() {
        let empty = EvalSuite.run([], library: Fixtures.library)
        XCTAssertEqual(empty.failures(precision: 0.8, recall: 0.8), ["no recordings were scored"])

        let squatOnly = EvalSuite.run([("a.json", scriptedSquat())], library: Fixtures.library)
        XCTAssertEqual(squatOnly.failures(precision: 0.8, recall: 0.8), [])
        XCTAssertEqual(squatOnly.failures(precision: 0.8, recall: 0.8, required: ["squat", "push-up"]),
                       ["push-up: no recordings"])
    }

    func testScriptedPlankScoresBothFaults() throws {
        let script = CaptureScript.standard(for: Fixtures.spec("plank"))
        var frames: [PoseFrame] = []
        var t = 0.0
        for block in script.blocks {
            let sag: Double = block.fault == "hip-sag" ? 0.06 : block.fault == "hip-pike" ? -0.15 : 0
            let end = t + (block.seconds ?? 0)
            while t < end - 1e-9 {
                frames.append(Synthetic.plank(t: t, sag: sag))
                t += 1.0 / 30
            }
        }
        let trace = PoseTrace(exerciseID: "plank", aspectRatio: 1, frames: frames,
                              labels: script.labels(holdStart: 0), script: script)
        let suite = EvalSuite.run([("plank.json", trace)], library: Fixtures.library,
                                  configuration: Fixtures.noSmoothing)
        let plank = try XCTUnwrap(suite.results.first)
        XCTAssertEqual(plank.report.faults["hip-sag"]?.truePositives, 1, plank.text)
        XCTAssertEqual(plank.report.faults["hip-pike"]?.truePositives, 1, plank.text)
        XCTAssertTrue(plank.meets(precision: 0.9, recall: 0.9), plank.text)
    }
}
