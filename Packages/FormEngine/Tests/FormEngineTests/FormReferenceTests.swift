import XCTest
@testable import FormEngine

/// docs/FORM_REFERENCE.md adopted (MASTER_BRIEF phase B).
final class FormReferenceTests: XCTestCase {
    /// Every exercise has the two watch points: positive, at most 5 words, no full stop.
    func testEveryExerciseHasTwoWatchPoints() {
        for spec in Fixtures.library.exercises {
            let w = spec.watchPoints ?? []
            XCTAssertEqual(w.count, 2, spec.id)
            XCTAssertTrue(w.allSatisfy { $0.split(separator: " ").count <= 5 && !$0.hasSuffix(".") }, "\(spec.id): \(w)")
        }
    }

    /// Downward dog: bent knees aren't a fault, and nobody is told to press their heels down.
    func testDownwardDogNoLongerAsksForHeelsDown() {
        let spec = Fixtures.spec("downward-dog")
        XCTAssertNil(spec.faults.first { $0.id == "knees-bent" })
        XCTAssertFalse(spec.faults.contains { $0.cue.lowercased().contains("heel") })
    }

    func testForwardFoldCueIsAboutTheHinge() {
        XCTAssertEqual(Fixtures.spec("forward-fold").faults.first { $0.id == "shallow-fold" }?.cue,
                       "Soften your knees and hinge from your hips.")
    }

    // MARK: - Tree: foot on the knee

    /// Front view, standing on the right leg; the left foot rests at `footY` against the inner right leg.
    func treeFrame(t: Double, footY: Double) -> PoseFrame {
        var k: [Joint: Keypoint] = [:]
        func put(_ j: Joint, _ x: Double, _ y: Double) { k[j] = Keypoint(x: x, y: y, confidence: 0.9) }
        put(.leftShoulder, 0.42, 0.30); put(.rightShoulder, 0.58, 0.30)
        put(.leftHip, 0.45, 0.55); put(.rightHip, 0.55, 0.55)
        put(.rightKnee, 0.55, 0.72); put(.rightAnkle, 0.55, 0.90)          // standing leg, straight
        put(.leftKnee, 0.30, 0.66); put(.leftAnkle, 0.52, footY)           // lifted leg, knee out to the side
        put(.leftElbow, 0.40, 0.42); put(.rightElbow, 0.60, 0.42); put(.leftWrist, 0.47, 0.38); put(.rightWrist, 0.53, 0.38)
        put(.nose, 0.5, 0.2)
        return PoseFrame(timestamp: t, keypoints: k)
    }

    func faults(footY: Double) -> [String] {
        let frames = (0..<90).map { treeFrame(t: Double($0) / 30, footY: footY) }
        return FormEngine.replay(frames, spec: Fixtures.spec("tree")).compactMap {
            if case let .fault(f) = $0 { return f.faultID } else { return nil }
        }
    }

    func testFootOnTheKneeIsFlagged() {
        XCTAssertTrue(faults(footY: 0.72).contains("foot-on-knee"), "foot level with the standing knee")
    }

    func testFootOnTheThighOrCalfIsFine() {
        XCTAssertFalse(faults(footY: 0.62).contains("foot-on-knee"), "inner thigh")
        XCTAssertFalse(faults(footY: 0.83).contains("foot-on-knee"), "calf")
    }

    func testCrossVerticalGapMeasuresTheLiftedFootAgainstTheOtherKnee() throws {
        let metric = try XCTUnwrap(Fixtures.spec("tree").metrics["footToKnee"])
        let value = try XCTUnwrap(MetricEvaluator().evaluate(metric, in: treeFrame(t: 0, footY: 0.62)))
        XCTAssertEqual(value, 0.10 / 0.25, accuracy: 0.01, "|0.62 − 0.72| over a 0.25 torso")
    }
}
