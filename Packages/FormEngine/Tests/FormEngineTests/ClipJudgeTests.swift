import XCTest
@testable import FormEngine

/// The form-video QA gate (VIDEO_PRODUCTION.md): no clip ships unless our engine agrees with it.
final class ClipJudgeTests: XCTestCase {
    let final720 = ClipJudge.Technical(duration: 4.3, width: 720, height: 1280, bytes: 380_000)

    /// Synthetic ghost references. Their figure lets the arms hang, so tests that use them as stand-in clips
    /// pass `checkArms: false`; the arm rule has its own tests below.
    func reference(_ id: String) throws -> PoseTrace { try XCTUnwrap(GhostReference.bundled(id)).trace }

    /// One squat rep of the demo's fault motion (chest drops forward), as a trace.
    func forwardLeanTrace() -> PoseTrace {
        let spec = Fixtures.spec("squat")
        let motion = DemoMotion(spec: spec, script: .faults)
        let length = DemoMotion.leadIn + DemoMotion.cycle
        let frames = stride(from: 0.0, through: length, by: 1 / 30).map { motion.frame(at: $0, timestamp: $0) }
        return PoseTrace(exerciseID: "squat", aspectRatio: motion.aspectRatio, frames: frames)
    }

    func testACleanRepPasses() throws {
        for id in ["squat", "push-up", "lunge", "glute-bridge"] {
            let v = ClipJudge.judge(try reference(id), spec: Fixtures.spec(id), expect: .correct, technical: final720, checkArms: false)
            XCTAssertTrue(v.passed, "\(id): \(v.failures)")
        }
    }

    func testACleanHoldPasses() throws {
        let tech = ClipJudge.Technical(duration: 4.6, width: 720, height: 1280, bytes: 300_000)
        let v = ClipJudge.judge(try reference("plank"), spec: Fixtures.spec("plank"), expect: .correct, technical: tech, checkArms: false)
        XCTAssertTrue(v.passed, "\(v.failures)")
    }

    func testAMistakeClipPassesOnlyWithItsOwnFault() {
        let spec = Fixtures.spec("squat")
        let ok = ClipJudge.judge(forwardLeanTrace(), spec: spec, expect: .mistake(faultID: "forward-lean"), technical: final720, checkArms: false)
        XCTAssertTrue(ok.passed, "\(ok.failures)")
        let asCorrect = ClipJudge.judge(forwardLeanTrace(), spec: spec, expect: .correct, technical: final720, checkArms: false)
        XCTAssertTrue(asCorrect.failures.contains { $0.contains("Faults fired on a correct clip") })
        let wrongFault = ClipJudge.judge(forwardLeanTrace(), spec: Fixtures.spec("squat"), expect: .mistake(faultID: "nope"),
                                         technical: final720, checkArms: false)
        XCTAssertFalse(wrongFault.passed)
    }

    func testACleanClipCanNotPassAsAMistake() throws {
        let v = ClipJudge.judge(try reference("squat"), spec: Fixtures.spec("squat"), expect: .mistake(faultID: "forward-lean"),
                                technical: final720, checkArms: false)
        XCTAssertTrue(v.failures.contains { $0.contains("never fired") })
    }

    /// Squat demos keep the arms forward at chest height: a clip whose arms drop in any frame fails.
    func testSquatArmsMustStayForward() throws {
        let ghost = try reference("squat"), spec = Fixtures.spec("squat")
        let forward = ghost.poseFrames.map { f -> PoseFrame in
            var f = f
            for (w, sh) in [(Joint.leftWrist, Joint.leftShoulder), (.rightWrist, .rightShoulder)] {
                if let s = f.keypoints[sh] { f.keypoints[w] = Keypoint(x: s.position.x + 0.15, y: s.position.y, confidence: 0.9) }
            }
            return f
        }
        let trace = PoseTrace(exerciseID: "squat", aspectRatio: ghost.aspectRatio, frames: forward)
        let clean = ClipJudge.judge(trace, spec: spec, expect: .correct, technical: final720)
        XCTAssertFalse(clean.failures.contains { $0.hasPrefix("Arms") }, "\(clean.failures)")
        XCTAssertTrue(clean.notes.contains { $0.hasPrefix("Arm drop") })

        // Drop both wrists to hip height in one frame mid-clip.
        var dropped = trace
        let mid = dropped.frames.count / 2
        var f = dropped.poseFrames[mid]
        for (w, h) in [(Joint.leftWrist, Joint.leftHip), (.rightWrist, .rightHip)] {
            if let hip = f.keypoints[h] { f.keypoints[w] = Keypoint(x: hip.position.x + 0.05, y: hip.position.y, confidence: 0.9) }
        }
        dropped = PoseTrace(exerciseID: "squat", aspectRatio: trace.aspectRatio,
                            frames: dropped.poseFrames.enumerated().map { $0.offset == mid ? f : $0.element })
        let v = ClipJudge.judge(dropped, spec: spec, expect: .correct, technical: final720)
        XCTAssertTrue(v.failures.contains { $0.hasPrefix("Arms drop") }, "\(v.failures)")
    }

    func testArmDropIsMeasuredInBodyHeights() {
        // A side-view stick figure, y down: wrist level with the shoulder, then a quarter body height below.
        func frame(wristY: Double) -> PoseFrame {
            let k: [Joint: Keypoint] = [
                .nose: Keypoint(x: 0.52, y: 0.20, confidence: 1), .rightShoulder: Keypoint(x: 0.50, y: 0.30, confidence: 1),
                .rightWrist: Keypoint(x: 0.70, y: wristY, confidence: 1), .rightHip: Keypoint(x: 0.50, y: 0.50, confidence: 1),
                .rightKnee: Keypoint(x: 0.50, y: 0.70, confidence: 1), .rightAnkle: Keypoint(x: 0.50, y: 0.90, confidence: 1)]
            return PoseFrame(timestamp: 0, keypoints: k, aspectRatio: 1)
        }
        XCTAssertEqual(ClipJudge.armDrop(frame(wristY: 0.30))!, 0, accuracy: 1e-9)
        // Body height 0.1 + 0.2 + 0.2 + 0.2 ≈ 0.70 (nose is slightly offset): a 0.175 drop is about 0.25.
        XCTAssertEqual(ClipJudge.armDrop(frame(wristY: 0.475))!, 0.25, accuracy: 0.01)
    }

    func testTechnicalSpec() throws {
        let trace = try reference("squat"), spec = Fixtures.spec("squat")
        let long = ClipJudge.judge(trace, spec: spec, expect: .correct, technical: .init(duration: 6, width: 720, height: 1280, bytes: 1), checkArms: false)
        XCTAssertTrue(long.failures.contains { $0.hasPrefix("Duration") })
        let wide = ClipJudge.judge(trace, spec: spec, expect: .correct, technical: .init(duration: 4.3, width: 1280, height: 720, bytes: 1), checkArms: false)
        XCTAssertTrue(wide.failures.contains { $0.hasPrefix("Aspect") })
        let big = ClipJudge.judge(trace, spec: spec, expect: .correct, technical: .init(duration: 4.3, width: 720, height: 1280, bytes: 900_000), checkArms: false)
        XCTAssertTrue(big.failures.contains { $0.hasPrefix("File") })
        let draft = ClipJudge.judge(trace, spec: spec, expect: .correct,
                                    technical: .init(duration: 4.3, width: 360, height: 640, bytes: 900_000, isDraft: true), checkArms: false)
        XCTAssertTrue(draft.passed, "drafts skip the size limit: \(draft.failures)")
    }

    func testBodyOutOfFrameAndNoBodyFail() throws {
        var trace = try reference("squat")
        for i in 40..<50 { trace.frames[i].p = trace.frames[i].p.filter { !$0.key.contains("Ankle") } }
        let v = ClipJudge.judge(trace, spec: Fixtures.spec("squat"), expect: .correct, technical: final720, checkArms: false)
        XCTAssertTrue(v.failures.contains { $0.contains("not fully visible for 10 frames") })
        let empty = PoseTrace(exerciseID: "squat", aspectRatio: 0.5625, frames: [])
        XCTAssertTrue(ClipJudge.judge(empty, spec: Fixtures.spec("squat"), expect: .correct, technical: final720, checkArms: false)
            .failures.contains("No body found in any frame"))
    }

    func testABrokenLoopFails() throws {
        var trace = try reference("squat")
        trace.frames = Array(trace.frames.prefix(trace.frames.count * 2 / 3))   // ends mid-rep
        let v = ClipJudge.judge(trace, spec: Fixtures.spec("squat"), expect: .correct,
                                technical: .init(duration: 4.0, width: 720, height: 1280, bytes: 1), checkArms: false)
        XCTAssertTrue(v.failures.contains { $0.hasPrefix("Loop seam") })
    }

    func testExpectationParsing() {
        XCTAssertEqual(ClipJudge.Expectation("correct"), .correct)
        XCTAssertEqual(ClipJudge.Expectation("fault:forward-lean"), .mistake(faultID: "forward-lean"))
        XCTAssertNil(ClipJudge.Expectation("fault:"))
        XCTAssertNil(ClipJudge.Expectation("wrong"))
    }
}
