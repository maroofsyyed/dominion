import XCTest
@testable import FormEngine

final class GhostReferenceTests: XCTestCase {
    /// The ghost coach must only ever demonstrate a clean, full rep: every reference replays through
    /// the engine with zero faults and exactly one completed rep (or a clean hold).
    func testEveryReferenceIsACleanFullRep() throws {
        for id in GhostReference.exerciseIDs {
            let spec = Fixtures.spec(id)
            let reference = try XCTUnwrap(GhostReference.bundled(id), "\(id) has no reference rep")
            XCTAssertEqual(reference.trace.exerciseID, id)
            let events = FormEngine.replay(reference.frames, spec: spec)
            let faults = events.compactMap { if case let .fault(f) = $0 { return f.faultID } else { return nil } }
            XCTAssertEqual(faults, [], "\(id) reference shows a fault")
            switch spec.mode {
            case .reps:
                let reps = events.filter { if case .repCompleted = $0 { return true } else { return false } }.count
                let partials = events.filter { if case .partialRep = $0 { return true } else { return false } }.count
                XCTAssertEqual(reps, 1, "\(id) reference isn't one full rep")
                XCTAssertEqual(partials, 0, "\(id) reference has a partial rep")
            case .hold:
                XCTAssertTrue(events.contains { if case .holdStarted = $0 { return true } else { return false } },
                              "\(id) reference never reaches the hold position")
            }
            XCTAssertFalse(GhostReference.keyLandmarks(for: spec).isEmpty)
            XCTAssertEqual(reference.keyFrames(spec: spec).count, spec.mode == .reps ? 3 : 1)
        }
    }

    /// The form preview shows two short things to watch for every exercise with a ghost coach.
    func testEveryGhostExerciseHasTwoThingsToWatch() {
        for id in GhostReference.exerciseIDs {
            let watch = Fixtures.spec(id).watchPoints ?? []
            XCTAssertEqual(watch.count, 2, id)
            // FORM_REFERENCE: positive, at most 5 words, no full stop.
            XCTAssertTrue(watch.allSatisfy { $0.split(separator: " ").count <= 5 && !$0.hasSuffix(".") }, "\(id): \(watch)")
        }
    }

    func testLoopsAndPicksFrames() throws {
        let reference = try XCTUnwrap(GhostReference.bundled("squat"))
        XCTAssertGreaterThan(reference.duration, 2)
        let a = try XCTUnwrap(reference.frame(at: 1.0))
        let b = try XCTUnwrap(reference.frame(at: 1.0 + reference.duration))
        XCTAssertEqual(a.timestamp, b.timestamp, accuracy: 1e-9)
    }

    /// A frame with a missing joint (Vision dropped the knee) is never chosen as the bottom still.
    func testBottomStillSkipsFramesWithMissingJoints() throws {
        let spec = Fixtures.spec("squat")
        let reference = try XCTUnwrap(GhostReference.bundled("squat"))
        var frames = reference.trace.poseFrames
        var broken = frames[5]
        broken.keypoints[.leftKnee] = nil
        broken.keypoints[.rightKnee] = nil
        frames[5] = broken
        let trace = PoseTrace(exerciseID: "squat", aspectRatio: reference.aspectRatio, frames: frames)
        let stills = GhostReference(exerciseID: "squat", trace: trace).keyFrames(spec: spec)
        XCTAssertEqual(stills.count, 3)
        XCTAssertNotNil(stills[1].keypoints[.leftKnee], "the bottom still has its knees")
    }

    func testCoachVideoNeedsEvalAndSize() {
        XCTAssertFalse(CoachVideoReference(exerciseID: "squat", fileName: "squat.mov", bytes: 400_000, passedEval: false).isUsable)
        XCTAssertFalse(CoachVideoReference(exerciseID: "squat", fileName: "squat.mov", bytes: 600_000, passedEval: true).isUsable)
        XCTAssertTrue(CoachVideoReference(exerciseID: "squat", fileName: "squat.mov", bytes: 400_000, passedEval: true).isUsable)
    }

    /// Writes the synthetic references. Run with GHOST_REGENERATE=1; replaced later by recorded clean reps.
    func testRegenerate() throws {
        guard ProcessInfo.processInfo.environment["GHOST_REGENERATE"] == "1" else { throw XCTSkip("set GHOST_REGENERATE=1") }
        let folder = URL(fileURLWithPath: #filePath).deletingLastPathComponent()
            .appendingPathComponent("../../Sources/FormEngine/Resources/Ghost").standardized
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.sortedKeys]
        for id in GhostReference.exerciseIDs {
            let spec = Fixtures.spec(id)
            let motion = DemoMotion(spec: spec, script: .clean)
            // Standing still, one rep, back to still (holds: a few clean seconds).
            let length = spec.mode == .reps ? DemoMotion.leadIn + DemoMotion.cycle : 5.0
            let frames = stride(from: 0.0, through: length, by: 1 / 30).map { t -> PoseFrame in
                var f = motion.frame(at: t, timestamp: t)
                // Two decimals is plenty for drawing, and keeps the files small.
                for (j, k) in f.keypoints {
                    f.keypoints[j] = Keypoint(x: (k.position.x * 1000).rounded() / 1000,
                                              y: (k.position.y * 1000).rounded() / 1000, confidence: 0.9)
                }
                return f
            }
            let trace = PoseTrace(exerciseID: id, aspectRatio: motion.aspectRatio, frames: frames,
                                  recordedAt: "synthetic")
            try encoder.encode(trace).write(to: folder.appendingPathComponent("\(id).json"))
        }
    }
}
