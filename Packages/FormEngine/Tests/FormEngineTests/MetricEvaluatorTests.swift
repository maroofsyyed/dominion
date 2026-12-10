import XCTest
@testable import FormEngine

final class MetricEvaluatorTests: XCTestCase {
    /// Left knee bent to 90, right knee straight.
    func twoKnees(leftConfidence: Double, rightConfidence: Double) -> PoseFrame {
        PoseFrame(timestamp: 0, keypoints: [
            .leftHip: Keypoint(x: 0.3, y: 0.5, confidence: leftConfidence),
            .leftKnee: Keypoint(x: 0.3, y: 0.7, confidence: leftConfidence),
            .leftAnkle: Keypoint(x: 0.5, y: 0.7, confidence: leftConfidence),
            .rightHip: Keypoint(x: 0.7, y: 0.5, confidence: rightConfidence),
            .rightKnee: Keypoint(x: 0.7, y: 0.7, confidence: rightConfidence),
            .rightAnkle: Keypoint(x: 0.7, y: 0.9, confidence: rightConfidence),
        ])
    }

    func knee(_ side: SideMode) -> MetricSpec { MetricSpec(kind: .angle, points: [.hip, .knee, .ankle], side: side) }

    func testVisibleSidePicksTheMoreConfidentSide() throws {
        let e = MetricEvaluator(minConfidence: 0.3)
        XCTAssertEqual(try XCTUnwrap(e.evaluate(knee(.visible), in: twoKnees(leftConfidence: 0.9, rightConfidence: 0.5))), 90, accuracy: 1e-6)
        XCTAssertEqual(try XCTUnwrap(e.evaluate(knee(.visible), in: twoKnees(leftConfidence: 0.5, rightConfidence: 0.9))), 180, accuracy: 1e-6)
        // The confident side is used even when the other is below threshold.
        XCTAssertEqual(try XCTUnwrap(e.evaluate(knee(.visible), in: twoKnees(leftConfidence: 0.1, rightConfidence: 0.9))), 180, accuracy: 1e-6)
    }

    func testMinMaxMeanAndExplicitSides() throws {
        let e = MetricEvaluator()
        let frame = twoKnees(leftConfidence: 0.9, rightConfidence: 0.9)
        XCTAssertEqual(try XCTUnwrap(e.evaluate(knee(.min), in: frame)), 90, accuracy: 1e-6)
        XCTAssertEqual(try XCTUnwrap(e.evaluate(knee(.max), in: frame)), 180, accuracy: 1e-6)
        XCTAssertEqual(try XCTUnwrap(e.evaluate(knee(.mean), in: frame)), 135, accuracy: 1e-6)
        XCTAssertEqual(try XCTUnwrap(e.evaluate(knee(.left), in: frame)), 90, accuracy: 1e-6)
        XCTAssertEqual(try XCTUnwrap(e.evaluate(knee(.right), in: frame)), 180, accuracy: 1e-6)
    }

    func testLowConfidenceMeansMissing() {
        let e = MetricEvaluator(minConfidence: 0.3)
        XCTAssertNil(e.evaluate(knee(.visible), in: twoKnees(leftConfidence: 0.2, rightConfidence: 0.1)))
        XCTAssertNil(e.evaluate(knee(.left), in: twoKnees(leftConfidence: 0.2, rightConfidence: 0.9)))
    }

    func testWidthRatioAndTilt() throws {
        let frame = PoseFrame(timestamp: 0, keypoints: [
            .leftKnee: Keypoint(x: 0.45, y: 0.7, confidence: 1),
            .rightKnee: Keypoint(x: 0.55, y: 0.7, confidence: 1),
            .leftAnkle: Keypoint(x: 0.4, y: 0.9, confidence: 1),
            .rightAnkle: Keypoint(x: 0.6, y: 0.9, confidence: 1),
            .leftShoulder: Keypoint(x: 0.4, y: 0.3, confidence: 1),
            .rightShoulder: Keypoint(x: 0.6, y: 0.2, confidence: 1),
        ])
        let e = MetricEvaluator()
        XCTAssertEqual(try XCTUnwrap(e.evaluate(MetricSpec(kind: .widthRatio, points: [.knee, .ankle]), in: frame)), 0.5, accuracy: 1e-6)
        let tilt = try XCTUnwrap(e.evaluate(MetricSpec(kind: .tilt, points: [.shoulder]), in: frame))
        XCTAssertEqual(tilt, atan(0.5) * 180 / .pi, accuracy: 1e-6)
    }

    func testVerticalOffsetIsPositiveWhenAbove() throws {
        let frame = PoseFrame(timestamp: 0, keypoints: [
            .nose: Keypoint(x: 0.5, y: 0.1, confidence: 1),
            .leftWrist: Keypoint(x: 0.4, y: 0.2, confidence: 1),
            .leftShoulder: Keypoint(x: 0.4, y: 0.3, confidence: 1),
            .leftHip: Keypoint(x: 0.4, y: 0.7, confidence: 1),
        ])
        let e = MetricEvaluator()
        let chinOver = MetricSpec(kind: .verticalOffset, points: [.nose, .wrist], side: .left)
        XCTAssertEqual(try XCTUnwrap(e.evaluate(chinOver, in: frame)), 0.1 / 0.4, accuracy: 1e-6)
        let wristOverNose = MetricSpec(kind: .verticalOffset, points: [.wrist, .nose], side: .left)
        XCTAssertEqual(try XCTUnwrap(e.evaluate(wristOverNose, in: frame)), -0.25, accuracy: 1e-6)
    }

    func testSyntheticSquatHasTheRequestedKneeAngle() throws {
        let e = MetricEvaluator()
        for target in [170.0, 120.0, 90.0] {
            let frame = Synthetic.squat(t: 0, knee: target, lean: 20)
            XCTAssertEqual(try XCTUnwrap(e.evaluate(knee(.visible), in: frame)), target, accuracy: 1e-6)
            let lean = MetricSpec(kind: .inclination, points: [.hip, .shoulder], reference: .vertical)
            XCTAssertEqual(try XCTUnwrap(e.evaluate(lean, in: frame)), 20, accuracy: 1e-6)
        }
    }
}
