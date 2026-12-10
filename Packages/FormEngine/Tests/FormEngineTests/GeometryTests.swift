import XCTest
@testable import FormEngine

final class GeometryTests: XCTestCase {
    func testInteriorAngles() throws {
        XCTAssertEqual(try XCTUnwrap(Geometry.angle(Vec2(1, 0), vertex: Vec2(0, 0), Vec2(0, 1))), 90, accuracy: 1e-9)
        XCTAssertEqual(try XCTUnwrap(Geometry.angle(Vec2(-1, 0), vertex: Vec2(0, 0), Vec2(1, 0))), 180, accuracy: 1e-9)
        XCTAssertEqual(try XCTUnwrap(Geometry.angle(Vec2(1, 0), vertex: Vec2(0, 0), Vec2(1, 1))), 45, accuracy: 1e-9)
        XCTAssertNil(Geometry.angle(Vec2(0, 0), vertex: Vec2(0, 0), Vec2(1, 1)))
    }

    func testInclinationUsesYDown() throws {
        // y points down, so "up" is negative y.
        XCTAssertEqual(try XCTUnwrap(Geometry.inclinationFromVertical(from: Vec2(0, 1), to: Vec2(0, 0))), 0, accuracy: 1e-9)
        XCTAssertEqual(try XCTUnwrap(Geometry.inclinationFromVertical(from: Vec2(0, 0), to: Vec2(1, 0))), 90, accuracy: 1e-9)
        XCTAssertEqual(try XCTUnwrap(Geometry.inclinationFromVertical(from: Vec2(0, 0), to: Vec2(0, 1))), 180, accuracy: 1e-9)
        XCTAssertEqual(try XCTUnwrap(Geometry.inclinationFromHorizontal(from: Vec2(1, 0), to: Vec2(0, 0))), 0, accuracy: 1e-9)
        XCTAssertEqual(try XCTUnwrap(Geometry.inclinationFromHorizontal(from: Vec2(0, 0), to: Vec2(1, -1))), 45, accuracy: 1e-9)
    }

    func testLineDeviationIsPositiveBelowLineWhicheverWayYouFace() throws {
        let below = Vec2(0.5, 0.1)
        XCTAssertEqual(try XCTUnwrap(Geometry.lineDeviation(below, lineFrom: Vec2(0, 0), to: Vec2(1, 0))), 0.1, accuracy: 1e-9)
        XCTAssertEqual(try XCTUnwrap(Geometry.lineDeviation(below, lineFrom: Vec2(1, 0), to: Vec2(0, 0))), 0.1, accuracy: 1e-9)
        let above = Vec2(0.5, -0.1)
        XCTAssertEqual(try XCTUnwrap(Geometry.lineDeviation(above, lineFrom: Vec2(0, 0), to: Vec2(1, 0))), -0.1, accuracy: 1e-9)
    }

    func testAspectRatioCorrection() throws {
        // On a 16:9 landscape image, a 45-degree line in pixels is not 45 degrees in normalized units.
        let frame = PoseFrame(timestamp: 0, keypoints: [
            .leftHip: Keypoint(x: 0.5, y: 0.5, confidence: 1),
            .leftShoulder: Keypoint(x: 0.5 + 0.5 * 9 / 16, y: 0.0, confidence: 1),
        ], aspectRatio: 16.0 / 9.0)
        let hip = try XCTUnwrap(frame.point(.leftHip)).position
        let shoulder = try XCTUnwrap(frame.point(.leftShoulder)).position
        XCTAssertEqual(try XCTUnwrap(Geometry.inclinationFromVertical(from: hip, to: shoulder)), 45, accuracy: 1e-6)
    }

    func testNeckAndRootFallBackToMidpoints() throws {
        let frame = PoseFrame(timestamp: 0, keypoints: [
            .leftShoulder: Keypoint(x: 0.4, y: 0.3, confidence: 0.9),
            .rightShoulder: Keypoint(x: 0.6, y: 0.3, confidence: 0.7),
        ])
        let neck = try XCTUnwrap(frame.point(.neck))
        XCTAssertEqual(neck.position.x, 0.5, accuracy: 1e-9)
        XCTAssertEqual(neck.confidence, 0.7, accuracy: 1e-9)
        XCTAssertNil(frame.point(.root))
    }

    func testOneEuroFilterSmoothsNoiseAndTracksSteps() {
        var filter = OneEuroFilter(minCutoff: 1.0, beta: 0.0)
        var out = 0.0
        for i in 0..<60 { out = filter.filter(i % 2 == 0 ? 1.0 : -1.0, at: Double(i) / 30) }
        XCTAssertLessThan(abs(out), 0.5, "alternating noise should be damped")

        var step = OneEuroFilter(minCutoff: 1.0, beta: 0.0)
        for i in 0..<90 { out = step.filter(i < 30 ? 0 : 1, at: Double(i) / 30) }
        XCTAssertEqual(out, 1, accuracy: 0.05, "a held step should be reached within two seconds")
    }
}
