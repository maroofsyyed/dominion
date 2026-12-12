import XCTest
@testable import FormEngine

/// The form-video QA gate (VIDEO_PRODUCTION.md): no clip ships unless our engine agrees with it.
final class ClipJudgeTests: XCTestCase {
    let final720 = ClipJudge.Technical(duration: 4.3, width: 720, height: 1280, bytes: 380_000)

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
            let v = ClipJudge.judge(try reference(id), spec: Fixtures.spec(id), expect: .correct, technical: final720)
            XCTAssertTrue(v.passed, "\(id): \(v.failures)")
        }
    }

    func testACleanHoldPasses() throws {
        let tech = ClipJudge.Technical(duration: 4.6, width: 720, height: 1280, bytes: 300_000)
        let v = ClipJudge.judge(try reference("plank"), spec: Fixtures.spec("plank"), expect: .correct, technical: tech)
        XCTAssertTrue(v.passed, "\(v.failures)")
    }

    func testAMistakeClipPassesOnlyWithItsOwnFault() {
        let spec = Fixtures.spec("squat")
        let ok = ClipJudge.judge(forwardLeanTrace(), spec: spec, expect: .mistake(faultID: "forward-lean"), technical: final720)
        XCTAssertTrue(ok.passed, "\(ok.failures)")
        let asCorrect = ClipJudge.judge(forwardLeanTrace(), spec: spec, expect: .correct, technical: final720)
        XCTAssertTrue(asCorrect.failures.contains { $0.contains("Faults fired on a correct clip") })
        let wrongFault = ClipJudge.judge(forwardLeanTrace(), spec: Fixtures.spec("squat"), expect: .mistake(faultID: "nope"),
                                         technical: final720)
        XCTAssertFalse(wrongFault.passed)
    }

    func testACleanClipCanNotPassAsAMistake() throws {
        let v = ClipJudge.judge(try reference("squat"), spec: Fixtures.spec("squat"), expect: .mistake(faultID: "forward-lean"),
                                technical: final720)
        XCTAssertTrue(v.failures.contains { $0.contains("never fired") })
    }

    func testTechnicalSpec() throws {
        let trace = try reference("squat"), spec = Fixtures.spec("squat")
        let long = ClipJudge.judge(trace, spec: spec, expect: .correct, technical: .init(duration: 6, width: 720, height: 1280, bytes: 1))
        XCTAssertTrue(long.failures.contains { $0.hasPrefix("Duration") })
        let wide = ClipJudge.judge(trace, spec: spec, expect: .correct, technical: .init(duration: 4.3, width: 1280, height: 720, bytes: 1))
        XCTAssertTrue(wide.failures.contains { $0.hasPrefix("Aspect") })
        let big = ClipJudge.judge(trace, spec: spec, expect: .correct, technical: .init(duration: 4.3, width: 720, height: 1280, bytes: 900_000))
        XCTAssertTrue(big.failures.contains { $0.hasPrefix("File") })
        let draft = ClipJudge.judge(trace, spec: spec, expect: .correct,
                                    technical: .init(duration: 4.3, width: 360, height: 640, bytes: 900_000, isDraft: true))
        XCTAssertTrue(draft.passed, "drafts skip the size limit: \(draft.failures)")
    }

    func testBodyOutOfFrameAndNoBodyFail() throws {
        var trace = try reference("squat")
        for i in 40..<50 { trace.frames[i].p = trace.frames[i].p.filter { !$0.key.contains("Ankle") } }
        let v = ClipJudge.judge(trace, spec: Fixtures.spec("squat"), expect: .correct, technical: final720)
        XCTAssertTrue(v.failures.contains { $0.contains("not fully visible for 10 frames") })
        let empty = PoseTrace(exerciseID: "squat", aspectRatio: 0.5625, frames: [])
        XCTAssertTrue(ClipJudge.judge(empty, spec: Fixtures.spec("squat"), expect: .correct, technical: final720)
            .failures.contains("No body found in any frame"))
    }

    func testABrokenLoopFails() throws {
        var trace = try reference("squat")
        trace.frames = Array(trace.frames.prefix(trace.frames.count * 2 / 3))   // ends mid-rep
        let v = ClipJudge.judge(trace, spec: Fixtures.spec("squat"), expect: .correct,
                                technical: .init(duration: 4.0, width: 720, height: 1280, bytes: 1))
        XCTAssertTrue(v.failures.contains { $0.hasPrefix("Loop seam") })
    }

    func testExpectationParsing() {
        XCTAssertEqual(ClipJudge.Expectation("correct"), .correct)
        XCTAssertEqual(ClipJudge.Expectation("fault:forward-lean"), .mistake(faultID: "forward-lean"))
        XCTAssertNil(ClipJudge.Expectation("fault:"))
        XCTAssertNil(ClipJudge.Expectation("wrong"))
    }
}
