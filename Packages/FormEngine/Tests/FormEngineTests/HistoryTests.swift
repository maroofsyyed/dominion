import XCTest
@testable import FormEngine

private func squatSummary(depths: [Double], leanOnRep: Int? = nil) -> SetSummary {
    let spec = Fixtures.spec("squat")
    var summary = SetSummary(exercise: spec)
    for (i, depth) in depths.enumerated() {
        var faults: [FaultOccurrence] = []
        if leanOnRep == i + 1 {
            faults = [FaultOccurrence(id: "forward-lean", title: "Excessive forward lean", severity: .warning, worstValue: 60)]
            summary.record(.fault(FaultEvent(faultID: "forward-lean", title: "Excessive forward lean", cue: "Chest up.",
                                             severity: .warning, metric: "torsoLean", value: 60, threshold: 55,
                                             repIndex: i + 1, timestamp: Double(i))))
        }
        summary.record(.repCompleted(RepSummary(index: i + 1, duration: 2, timeToPeak: 1, extremeValue: depth,
                                                faults: faults, timestamp: Double(i) * 2)))
    }
    return summary
}

private let utc: Calendar = {
    var c = Calendar(identifier: .gregorian)
    c.timeZone = TimeZone(identifier: "UTC")!
    return c
}()

private func day(_ d: Int, hour: Int = 9) -> Date {
    // 2026-12-01 00:00 UTC is 1796083200.
    Date(timeIntervalSince1970: 1_796_083_200 + Double(d - 1) * 86_400 + Double(hour) * 3_600)
}

final class SetRecordTests: XCTestCase {
    func testSquatRecordKeepsDeepestRepAndFaultCounts() {
        let record = SetRecord(summary: squatSummary(depths: [100, 92, 97], leanOnRep: 2),
                               exercise: Fixtures.spec("squat"), setNumber: 1, pain: .fine)
        XCTAssertFalse(Fixtures.spec("squat").rangeIncreasesTowardPeak)
        XCTAssertEqual(record.reps, 3)
        XCTAssertEqual(record.cleanReps, 2)
        XCTAssertEqual(record.bestRange, 92, "a squat's range is its smallest knee angle")
        XCTAssertEqual(record.rangeMetric, "knee")
        XCTAssertEqual(record.faults, ["forward-lean": 1])
        XCTAssertEqual(record.pain, .fine)
    }

    func testHoldRecordHasNoRange() {
        var summary = SetSummary(exercise: Fixtures.spec("plank"))
        summary.recordHoldInProgress(seconds: 31)
        let record = SetRecord(summary: summary, exercise: Fixtures.spec("plank"), setNumber: 1)
        XCTAssertEqual(record.holdSeconds, 31)
        XCTAssertNil(record.bestRange)
    }
}

final class HistoryStoreTests: XCTestCase {
    var directory: URL!

    override func setUpWithError() throws {
        directory = FileManager.default.temporaryDirectory.appendingPathComponent("history-\(UUID().uuidString)")
    }

    override func tearDownWithError() throws {
        try? FileManager.default.removeItem(at: directory)
    }

    func testSaveLoadAndReplaceById() throws {
        let store = HistoryStore(directory: directory)
        XCTAssertEqual(store.records(for: "squat"), [])

        var first = SetRecord(summary: squatSummary(depths: [100, 95]), exercise: Fixtures.spec("squat"),
                              setNumber: 1, date: day(2))
        let second = SetRecord(summary: squatSummary(depths: [98]), exercise: Fixtures.spec("squat"),
                               setNumber: 2, date: day(2, hour: 10))
        try store.save(second)
        try store.save(first)
        XCTAssertEqual(store.records(for: "squat").map(\.setNumber), [1, 2], "oldest first")

        first.pain = .discomfort
        try store.save(first)
        let loaded = store.records(for: "squat")
        XCTAssertEqual(loaded.count, 2, "same id replaces, doesn't duplicate")
        XCTAssertEqual(loaded.first?.pain, .discomfort)
        XCTAssertEqual(loaded.first, first)
        XCTAssertEqual(store.latest(for: "squat")?.setNumber, 2)
        XCTAssertEqual(store.records(for: "plank"), [])
    }

    /// "Delete all my data": every set across exercises goes, and the store works again afterwards.
    func testAllRecordsAndDeleteAll() throws {
        let store = HistoryStore(directory: directory)
        try store.deleteAll()   // nothing there yet: no error
        try store.save(SetRecord(summary: squatSummary(depths: [100]), exercise: Fixtures.spec("squat"), setNumber: 1, date: day(1)))
        var plank = SetRecord(summary: SetSummary(exercise: Fixtures.spec("plank")), exercise: Fixtures.spec("plank"), setNumber: 1, date: day(2))
        plank.holdSeconds = 30
        try store.save(plank)
        XCTAssertEqual(store.allRecords().count, 2)
        try store.deleteAll()
        XCTAssertEqual(store.allRecords(), [])
        XCTAssertFalse(FileManager.default.fileExists(atPath: directory.path))
        try store.save(plank)
        XCTAssertEqual(store.allRecords().count, 1)
    }
}

final class SessionProgressTests: XCTestCase {
    let spec = Fixtures.spec("squat")

    func record(_ depths: [Double], _ date: Date, lean: Int? = nil) -> SetRecord {
        SetRecord(summary: squatSummary(depths: depths, leanOnRep: lean), exercise: spec, setNumber: 1, date: date)
    }

    func testNoEarlierSessionMeansNoProgress() {
        let now = record([95], day(3))
        let sameDay = record([110], day(3, hour: 8))
        XCTAssertEqual(SessionProgress.compare(now, history: [sameDay, now], exercise: spec, calendar: utc), .empty)
    }

    func testDeeperThanLastSession() {
        let lastSession = [record([105, 101], day(1)), record([103, 102, 104], day(1, hour: 10))]
        let older = record([90], day(0))   // an earlier, better session is not "last time"
        let now = record([96, 92, 94], day(3))
        let progress = SessionProgress.compare(now, history: [older] + lastSession + [now], exercise: spec, calendar: utc)
        XCTAssertEqual(progress.headline, "More range than last time: 92° vs 101°")
        XCTAssertTrue(progress.facts.contains("REPS: 3 this set; best set last session 3"), "\(progress.facts)")
        XCTAssertTrue(progress.facts.contains("RANGE: deepest knee 92 this set vs 101 last session (more range)"), "\(progress.facts)")
    }

    func testMoreRepsWhenRangeIsTheSame() {
        let last = record([100, 100], day(1))
        let now = record([99, 100, 100, 101], day(2))
        let progress = SessionProgress.compare(now, history: [last, now], exercise: spec, calendar: utc)
        XCTAssertEqual(progress.headline, "2 more reps than your best set last time")
        XCTAssertTrue(progress.facts.contains { $0.hasSuffix("(about the same)") }, "\(progress.facts)")
    }

    func testLessRangeIsReportedToTheCoachButNotHeadlined() {
        let last = record([92, 92], day(1))
        let now = record([105, 104], day(2))
        let progress = SessionProgress.compare(now, history: [last, now], exercise: spec, calendar: utc)
        XCTAssertNil(progress.headline)
        XCTAssertTrue(progress.facts.contains { $0.hasSuffix("(less range)") }, "\(progress.facts)")
    }

    func testLongerHold() {
        let plank = Fixtures.spec("plank")
        func hold(_ s: Double, _ date: Date) -> SetRecord {
            var summary = SetSummary(exercise: plank)
            summary.recordHoldInProgress(seconds: s)
            return SetRecord(summary: summary, exercise: plank, setNumber: 1, date: date)
        }
        let now = hold(40, day(2))
        let progress = SessionProgress.compare(now, history: [hold(30, day(1)), now], exercise: plank, calendar: utc)
        XCTAssertEqual(progress.headline, "10 s longer than last time")
    }

    func testPromptCarriesProgressFacts() {
        let last = record([105], day(1))
        let now = record([95], day(2))
        let progress = SessionProgress.compare(now, history: [last, now], exercise: spec, calendar: utc)
        let prompt = CoachPrompt.setReview(squatSummary(depths: [95]), exercise: spec, progress: progress)
        XCTAssertTrue(prompt.contains("PROGRESS SINCE LAST SESSION:"))
        XCTAssertTrue(prompt.contains("- RANGE: deepest knee 95 this set vs 105 last session (more range)"), prompt)
        XCTAssertFalse(CoachPrompt.setReview(squatSummary(depths: [95]), exercise: spec).contains("PROGRESS"))
        XCTAssertTrue(CoachPrompt.instructions.contains("Never claim progress that is not listed"))
    }
}

final class RestTimerTests: XCTestCase {
    func testSpokenLinesComeOnceEach() {
        var timer = RestTimer(duration: 60)
        XCTAssertEqual(timer.announcement(at: 0), "Rest. 60 seconds.")
        XCTAssertNil(timer.announcement(at: 0.25))
        XCTAssertNil(timer.announcement(at: 29))
        XCTAssertEqual(timer.announcement(at: 31), "30 seconds.")
        XCTAssertNil(timer.announcement(at: 31.5))
        XCTAssertEqual(timer.announcement(at: 50.5), "10 seconds. Get set up.")
        XCTAssertEqual(timer.remaining(at: 50.5), 10)
        XCTAssertFalse(timer.isDone(at: 59.9))
        XCTAssertEqual(timer.announcement(at: 60), "Next set.")
        XCTAssertNil(timer.announcement(at: 61))
        XCTAssertTrue(timer.isDone(at: 60))
    }

    func testNeverSays30AfterJumpingPast10() {
        var timer = RestTimer(duration: 60)
        _ = timer.announcement(at: 0)
        XCTAssertEqual(timer.announcement(at: 52), "10 seconds. Get set up.")
        XCTAssertNil(timer.announcement(at: 53))
    }

    func testShortRestSkipsThe30SecondMark() {
        var timer = RestTimer(duration: 20)
        XCTAssertEqual(timer.announcement(at: 0), "Rest. 20 seconds.")
        XCTAssertNil(timer.announcement(at: 9))
        XCTAssertEqual(timer.announcement(at: 10.5), "10 seconds. Get set up.")
    }

    func testAddingTimeRearmsTheMarks() {
        var timer = RestTimer(duration: 30)
        _ = timer.announcement(at: 0)
        XCTAssertEqual(timer.announcement(at: 21), "10 seconds. Get set up.")
        timer.add(15, at: 21)
        XCTAssertEqual(timer.duration, 45)
        XCTAssertNil(timer.announcement(at: 22))
        XCTAssertEqual(timer.announcement(at: 36), "10 seconds. Get set up.")
    }

    func testSuggestedRestAdaptsToTheSet() {
        let spec = Fixtures.spec("squat")
        XCTAssertEqual(RestTimer.suggested(for: squatSummary(depths: [100, 100])), 60)
        XCTAssertEqual(RestTimer.suggested(for: squatSummary(depths: [100]), pain: .discomfort), 90)

        var slowing = SetSummary(exercise: spec)
        for i in 1...6 {
            slowing.record(.repCompleted(RepSummary(index: i, duration: i > 3 ? 3 : 1.8, timeToPeak: 1,
                                                    extremeValue: 100, faults: [], timestamp: Double(i) * 3)))
        }
        XCTAssertEqual(RestTimer.suggested(for: slowing), 90, "reps slowed through the set")
        XCTAssertEqual(RestTimer.suggested(for: SetSummary(exercise: Fixtures.spec("plank"))), 45)
    }
}

final class ScreeningRecordTests: XCTestCase {
    func allAnswers(_ value: Bool, except: String? = nil) -> [String: Bool] {
        Dictionary(uniqueKeysWithValues: SafetyGuard.screeningQuestions.map { ($0.id, $0.id == except ? !value : value) })
    }

    func testCompletenessNeedsEveryAnswerAndAcknowledgement() throws {
        XCTAssertFalse(ScreeningRecord(answers: ["heart": false]).isComplete)
        XCTAssertTrue(ScreeningRecord(answers: allAnswers(false)).isComplete)

        let flagged = ScreeningRecord(answers: allAnswers(false, except: "joint"))
        XCTAssertEqual(flagged.outcome, .checkWithProfessional(questionIDs: ["joint"]))
        XCTAssertFalse(flagged.isComplete, "advice must be acknowledged")
        var acknowledged = flagged
        acknowledged.acknowledgedAdvice = true
        XCTAssertTrue(acknowledged.isComplete)

        let decoded = try JSONDecoder().decode(ScreeningRecord.self, from: JSONEncoder().encode(acknowledged))
        XCTAssertEqual(decoded.answers, acknowledged.answers)
        XCTAssertTrue(decoded.acknowledgedAdvice)
    }
}

final class SessionHistoryTests: XCTestCase {
    let spec = Fixtures.spec("squat")

    func record(_ depths: [Double], _ date: Date, lean: Int? = nil, pain: SafetyGuard.PainResponse? = nil) -> SetRecord {
        SetRecord(summary: squatSummary(depths: depths, leanOnRep: lean), exercise: spec, setNumber: 1, date: date, pain: pain)
    }

    func testOnePointPerDayOldestFirst() throws {
        let records = [
            record([100, 98, 99], day(2), lean: 2),
            record([97, 96], day(2, hour: 11), pain: .discomfort),
            record([104], day(1)),
        ]
        let points = SessionHistory.sessions(records, exercise: spec, calendar: utc)
        XCTAssertEqual(points.map(\.sets), [1, 2])
        let second = try XCTUnwrap(points.last)
        XCTAssertEqual(second.day, utc.startOfDay(for: day(2)))
        XCTAssertEqual(second.totalReps, 5)
        XCTAssertEqual(second.bestReps, 3)
        XCTAssertEqual(second.bestRange, 96, "deepest knee angle that day")
        XCTAssertEqual(try XCTUnwrap(second.cleanRate), 0.8, accuracy: 1e-9)
        XCTAssertTrue(second.discomfort)
        XCTAssertFalse(points[0].discomfort)
    }

    func testLimitKeepsTheMostRecentDays() {
        let records = (1...10).map { record([100], day($0)) }
        let points = SessionHistory.sessions(records, exercise: spec, limit: 3, calendar: utc)
        XCTAssertEqual(points.map(\.day), [8, 9, 10].map { utc.startOfDay(for: day($0)) })
    }

    func testHeadlines() {
        let deeper = SessionHistory.sessions([record([104], day(1)), record([100], day(2)), record([95], day(3))],
                                             exercise: spec, calendar: utc)
        XCTAssertEqual(SessionHistory.headline(deeper, exercise: spec), "9° more range over 3 sessions")

        let moreReps = SessionHistory.sessions([record([100], day(1)), record([100, 100, 100], day(2))],
                                               exercise: spec, calendar: utc)
        XCTAssertEqual(SessionHistory.headline(moreReps, exercise: spec), "2 more reps per set over 2 sessions")
        XCTAssertNil(SessionHistory.headline(Array(moreReps.prefix(1)), exercise: spec))

        let plank = Fixtures.spec("plank")
        func hold(_ s: Double, _ d: Int) -> SetRecord {
            var summary = SetSummary(exercise: plank)
            summary.recordHoldInProgress(seconds: s)
            return SetRecord(summary: summary, exercise: plank, setNumber: 1, date: day(d))
        }
        let holds = SessionHistory.sessions([hold(30, 1), hold(42, 2)], exercise: plank, calendar: utc)
        XCTAssertEqual(SessionHistory.headline(holds, exercise: plank), "12 s longer hold over 2 sessions")
        let shorter = SessionHistory.sessions([hold(42, 1), hold(30, 2)], exercise: plank, calendar: utc)
        XCTAssertEqual(SessionHistory.headline(shorter, exercise: plank), "2 sessions logged", "no headline for a drop")
    }
}
