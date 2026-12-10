import XCTest
@testable import FormEngine

final class LibraryTests: XCTestCase {
    func testBundledLibraryLoadsAndValidates() throws {
        let library = try ExerciseLibrary.bundled()
        XCTAssertGreaterThanOrEqual(library.exercises.count, 25)
        XCTAssertEqual(Set(library.exercises.map(\.id)).count, library.exercises.count, "ids must be unique")
        for spec in library.exercises {
            XCTAssertEqual(spec.validationIssues(), [], spec.id)
            XCTAssertFalse(spec.setup.isEmpty, spec.id)
        }
        XCTAssertFalse(library.exercises(in: .yoga).isEmpty)
        XCTAssertFalse(library.exercises(in: .calisthenics).isEmpty)
    }

    func testEveryRepExerciseHasAPartialCueAndEveryHoldATarget() throws {
        for spec in try ExerciseLibrary.bundled().exercises {
            switch spec.mode {
            case .reps: XCTAssertNotNil(spec.reps?.partialCue, spec.id)
            case .hold: XCTAssertNotNil(spec.hold?.targetSeconds, spec.id)
            }
        }
    }

    func testValidationCatchesBrokenSpecs() {
        let broken = ExerciseSpec(
            id: "broken", name: "Broken", category: .calisthenics, mode: .reps, cameraView: .side, setup: "x",
            metrics: ["knee": MetricSpec(kind: .angle, points: [.hip, .knee])],
            reps: RepSpec(metric: "elbow", start: 100, peak: 100),
            faults: [FaultSpec(id: "f", title: "F", cue: "", severity: .info, metric: "nope")])
        let issues = broken.validationIssues()
        XCTAssertTrue(issues.contains { $0.contains("needs 3 points") })
        XCTAssertTrue(issues.contains { $0.contains("reps metric elbow is unknown") })
        XCTAssertTrue(issues.contains { $0.contains("start equals peak") })
        XCTAssertTrue(issues.contains { $0.contains("unknown metric nope") })
        XCTAssertTrue(issues.contains { $0.contains("no threshold") })
        XCTAssertTrue(issues.contains { $0.contains("no cue") })
        XCTAssertThrowsError(try broken.validate())
    }

    func testSpecRoundTripsThroughJSON() throws {
        let spec = Fixtures.spec("warrior-2")
        let data = try JSONEncoder().encode(spec)
        XCTAssertEqual(try JSONDecoder().decode(ExerciseSpec.self, from: data), spec)
    }

    func testPoseTraceRoundTrip() throws {
        let frames = (0..<5).map { Synthetic.squat(t: 10 + Double($0) / 30, knee: 170, lean: 5) }
        let trace = PoseTrace(exerciseID: "squat", aspectRatio: 1, frames: frames)
        let decoded = try JSONDecoder().decode(PoseTrace.self, from: JSONEncoder().encode(trace))
        let back = decoded.poseFrames
        XCTAssertEqual(back.count, 5)
        XCTAssertEqual(back[0].timestamp, 0, accuracy: 1e-9)
        XCTAssertEqual(back[0].keypoints, frames[0].keypoints)
    }
}
