import XCTest
@testable import FormEngine

final class SessionRevealTests: XCTestCase {
    func record(_ id: String, reps: Int, clean: Int, streak: Int, range: Double? = nil, hold: Double = 0,
                faults: [String: Int] = [:]) -> SetRecord {
        let spec = Fixtures.spec(id)
        var r = SetRecord(summary: SetSummary(exercise: spec), exercise: spec, setNumber: 1)
        r.reps = reps; r.cleanReps = clean; r.bestCleanStreak = streak; r.bestRange = range
        r.rangeMetric = spec.reps?.metric; r.holdSeconds = hold; r.faults = faults
        return r
    }

    func testRevealIsBuiltFromMeasuredFactsOnly() throws {
        let squatFault = try XCTUnwrap(Fixtures.spec("squat").faults.first)
        let records = [
            record("squat", reps: 8, clean: 6, streak: 5, range: 95, faults: [squatFault.id: 2]),
            record("squat", reps: 8, clean: 7, streak: 6, range: 92),
            record("plank", reps: 0, clean: 0, streak: 0, hold: 31.6),
        ]
        let reveal = try XCTUnwrap(SessionReveal.make(from: records, library: Fixtures.library))
        XCTAssertEqual(reveal.totalReps, 16)
        XCTAssertEqual(reveal.cleanReps, 13)
        XCTAssertEqual(reveal.bestCleanStreak, 6)
        XCTAssertEqual(reveal.focusFault, squatFault.title)
        XCTAssertEqual(reveal.baselines.map(\.exerciseName), [Fixtures.spec("squat").name, Fixtures.spec("plank").name])
        XCTAssertEqual(reveal.baselines.first?.value, "8 reps · 92° knee", "deepest squat is the smallest knee angle")
        XCTAssertEqual(reveal.baselines.last?.value, "32 s hold")
    }

    func testNoFaultsMeansNoFocusAndNoSetsMeansNoReveal() {
        XCTAssertNil(SessionReveal.make(from: [], library: Fixtures.library))
        let reveal = SessionReveal.make(from: [record("push-up", reps: 6, clean: 6, streak: 6)], library: Fixtures.library)
        XCTAssertNil(reveal?.focusFault)
    }
}
