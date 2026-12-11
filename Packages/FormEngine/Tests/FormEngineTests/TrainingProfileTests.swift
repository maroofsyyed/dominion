import XCTest
@testable import FormEngine

final class TrainingProfileTests: XCTestCase {
    let cal = Calendar(identifier: .gregorian)
    func day(_ n: Int) -> Date { Date(timeIntervalSince1970: 1_800_000_000 + Double(n) * 86_400) }

    func testLevelShapesTheFirstTargets() {
        let squat = Fixtures.spec("squat"), plank = Fixtures.spec("plank")
        let new = TrainingProfile(goal: .strength, level: .new, daysPerWeek: 3, focus: .lower)
        let adv = TrainingProfile(goal: .strength, level: .advanced, daysPerWeek: 3, focus: .lower)
        XCTAssertEqual(Progression.firstPlan(for: squat, profile: new).targetReps, 6)
        XCTAssertEqual(Progression.firstPlan(for: squat, profile: adv).targetReps, 12)
        XCTAssertLessThan(Progression.firstPlan(for: plank, profile: new).targetSeconds!,
                          Progression.firstPlan(for: plank, profile: adv).targetSeconds!)
        XCTAssertEqual(Progression.firstPlan(for: squat, profile: nil).targetReps, Progression.startReps)
    }

    func testFirstSessionIsThreeValidationPathExercisesTwoSetsEach() {
        for goal in TrainingProfile.Goal.allCases {
            for focus in TrainingProfile.Focus.allCases {
                let profile = TrainingProfile(goal: goal, level: .regular, daysPerWeek: 3, focus: focus)
                let plans = FirstSession.plans(for: profile, library: Fixtures.library)
                XCTAssertEqual(plans.count, 3, "\(goal) \(focus)")
                XCTAssertEqual(Set(plans.map(\.exerciseID)).count, 3)
                XCTAssertTrue(plans.allSatisfy { $0.sets == 2 })
                XCTAssertTrue(plans.allSatisfy { GhostReference.exerciseIDs.contains($0.exerciseID) },
                              "every first-session exercise has a ghost coach")
            }
        }
        let lower = TrainingProfile(goal: .strength, level: .new, daysPerWeek: 2, focus: .lower)
        XCTAssertEqual(FirstSession.exerciseIDs(for: lower).first, "squat")
    }

    func testStreakFollowsTheirRhythm() {
        // 3 days a week: up to 3 days between sessions keeps the streak.
        XCTAssertEqual(TrainingStreak.maxGap(daysPerWeek: 3), 3)
        XCTAssertEqual(TrainingStreak.current(trainingDays: [day(0), day(2), day(5)], daysPerWeek: 3, now: day(6), calendar: cal), 3)
        XCTAssertEqual(TrainingStreak.current(trainingDays: [day(0), day(5)], daysPerWeek: 3, now: day(5), calendar: cal), 1,
                       "a 5-day gap breaks it")
        XCTAssertEqual(TrainingStreak.current(trainingDays: [day(0), day(2)], daysPerWeek: 3, now: day(9), calendar: cal), 0,
                       "too long since the last session")
        XCTAssertEqual(TrainingStreak.current(trainingDays: [], daysPerWeek: 3, now: day(0), calendar: cal), 0)
        XCTAssertEqual(TrainingStreak.current(trainingDays: [day(1), day(1).addingTimeInterval(3600)], daysPerWeek: 5,
                                              now: day(1), calendar: cal), 1, "two sessions one day count once")
    }

    func testProfileRoundTripsAndSummarises() throws {
        let p = TrainingProfile(goal: .both, level: .regular, daysPerWeek: 4, focus: .fullBody)
        XCTAssertEqual(try JSONDecoder().decode(TrainingProfile.self, from: JSONEncoder().encode(p)), p)
        XCTAssertEqual(p.summary, "Strength and mobility · 4 days a week")
        XCTAssertEqual(TrainingProfile(goal: .both, level: .new, daysPerWeek: 12, focus: .core).daysPerWeek, 7)
    }
}
