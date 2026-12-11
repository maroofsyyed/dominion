import XCTest
@testable import FormEngine

final class PreWorkoutTests: XCTestCase {
    func testNameIsFirstWordOnlyAndOptional() {
        XCTAssertEqual(TrainingProfile.cleanName("  sam smith "), "Sam")
        XCTAssertEqual(TrainingProfile.cleanName("Anne-Marie"), "Anne-Marie")
        XCTAssertEqual(TrainingProfile.cleanName("O'Neil!"), "O'Neil")
        XCTAssertNil(TrainingProfile.cleanName("   "))
        XCTAssertNil(TrainingProfile.cleanName(nil))
        XCTAssertNil(TrainingProfile.cleanName("123"))
        XCTAssertEqual(TrainingProfile.cleanName(String(repeating: "a", count: 40))?.count, 20)
    }

    func testPraiseUsesTheNameAndCorrectionsNever() {
        var policy = CuePolicy()
        policy.name = "Sam"
        var cues: [Cue] = []
        for i in 1...5 {
            let rep = FormEvent.repCompleted(RepSummary(index: i, duration: 2, timeToPeak: 1, extremeValue: 90, faults: [], timestamp: Double(i) * 3))
            if let c = policy.consider([rep], at: Double(i) * 3) { cues.append(c) }
        }
        XCTAssertEqual(cues.last?.text, "Nice, Sam. 5 clean reps in a row.")
        let fault = FormEvent.fault(FaultEvent(faultID: "f", title: "F", cue: "Chest up.", severity: .warning, metric: "m",
                                               value: 1, threshold: 0, repIndex: 6, timestamp: 30))
        XCTAssertEqual(policy.consider([fault], at: 30)?.text, "Chest up.", "no name in corrections")
    }

    func testEquipmentHidesWhatTheyCantDo() {
        let lib = Fixtures.library
        let none = lib.exercises(in: .calisthenics, owning: []).map(\.id)
        XCTAssertFalse(none.contains("pull-up"))
        XCTAssertFalse(none.contains("dip"))
        XCTAssertTrue(none.contains("squat"))
        let bar = lib.exercises(in: .calisthenics, owning: [.pullUpBar]).map(\.id)
        XCTAssertTrue(bar.contains("pull-up"))
        XCTAssertFalse(bar.contains("dip"))
        XCTAssertEqual(lib.exercises(in: .calisthenics, owning: nil).count, lib.exercises(in: .calisthenics).count,
                       "old profiles without the question see everything")
        // The first session never needs equipment.
        for id in GhostReference.exerciseIDs { XCTAssertNil(lib[id]?.requires, id) }
    }

    func testFirstSessionEstimateIsAboutTwelveMinutes() {
        let profile = TrainingProfile(goal: .strength, level: .regular, daysPerWeek: 3, focus: .fullBody)
        let minutes = FirstSession.estimatedMinutes(FirstSession.plans(for: profile, library: Fixtures.library))
        XCTAssertTrue((8...16).contains(minutes), "\(minutes) min")
    }

    func testOldProfilesDecodeWithoutNameOrEquipment() throws {
        let json = #"{"goal":"strength","level":"new","daysPerWeek":3,"focus":"lower"}"#
        let p = try JSONDecoder().decode(TrainingProfile.self, from: Data(json.utf8))
        XCTAssertNil(p.name)
        XCTAssertNil(p.equipment)
    }
}
