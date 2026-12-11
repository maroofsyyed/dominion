import XCTest
@testable import FormEngine

/// Every voice command in every moment of a workout: it acts only where it should, and is ignored
/// (not guessed at) everywhere else.
final class VoiceCommandStageTests: XCTestCase {
    typealias M = VoiceAction.Moment

    /// The full table. A missing entry means "ignored".
    let expected: [VoiceCommand: [M: VoiceAction]] = [
        .endSet: [.live: .endSet],
        .nextSet: [.resting: .nextSet, .reviewDone: .nextSet],
        .moreRest: [.resting: .addRest],
        .repeatLast: Dictionary(uniqueKeysWithValues: M.allCases.map { ($0, .repeatLast) }),
        .mute: Dictionary(uniqueKeysWithValues: M.allCases.map { ($0, .mute) }),
        .unmute: Dictionary(uniqueKeysWithValues: M.allCases.map { ($0, .unmute) }),
        .feltFine: [.reviewAwaitingCheckIn: .checkIn(.fine)],
        .feltDiscomfort: [.reviewAwaitingCheckIn: .checkIn(.discomfort)],
        .feltPain: [.reviewAwaitingCheckIn: .checkIn(.pain)],
        .showForm: [.setup: .showForm, .live: .showForm],
    ]

    func testEveryCommandInEveryMoment() {
        for command in VoiceCommand.allCases {
            for moment in M.allCases {
                XCTAssertEqual(VoiceAction.resolve(command, at: moment), expected[command]?[moment],
                               "\(command) at \(moment)")
            }
        }
    }

    func testNextSetNeverSkipsTheCheckInOrAStop() {
        XCTAssertNil(VoiceAction.resolve(.nextSet, at: .reviewAwaitingCheckIn), "answer 'How did that feel?' first")
        XCTAssertNil(VoiceAction.resolve(.nextSet, at: .reviewDone, canContinue: false), "pain stopped the exercise")
        XCTAssertNil(VoiceAction.resolve(.nextSet, at: .resting, canContinue: false))
    }

    func testCheckInIsAnsweredOnce() {
        for answer in [VoiceCommand.feltFine, .feltDiscomfort, .feltPain] {
            XCTAssertNil(VoiceAction.resolve(answer, at: .resting))
            XCTAssertNil(VoiceAction.resolve(answer, at: .live), "'pain' mid-set is a cue to the coach, not a check-in")
        }
    }

    /// Every phrase in the table parses to its command when said alone and inside a sentence.
    func testEveryPhraseParses() {
        for (phrase, command) in VoiceCommand.phrases {
            XCTAssertEqual(VoiceCommand.parse(phrase), command, phrase)
            XCTAssertEqual(VoiceCommand.parse("okay \(phrase)"), command, "okay \(phrase)")
        }
        XCTAssertNil(VoiceCommand.parse("squats today hmm"))
    }
}

final class BackwardCompatibilityTests: XCTestCase {
    /// History written before set targets, streaks and bonus existed still loads.
    func testOldHistoryRecordDecodes() throws {
        let json = """
        {"id":"6F9619FF-8B86-D011-B42D-00C04FC964FF","date":700000000,"exerciseID":"squat","setNumber":1,
         "reps":10,"cleanReps":8,"partialReps":1,"holdSeconds":0,"bestRange":95,"rangeMetric":"knee",
         "averageRepDuration":2.1,"faults":{"forward-lean":2}}
        """
        let record = try JSONDecoder().decode(SetRecord.self, from: Data(json.utf8))
        XCTAssertEqual(record.reps, 10)
        XCTAssertNil(record.bestCleanStreak)
        XCTAssertNil(record.bonusReps)
        XCTAssertNil(record.targetReps)
        let point = SessionHistory.sessions([record], exercise: Fixtures.spec("squat"))
        XCTAssertNil(point.first?.bestCleanStreak)
        XCTAssertEqual(point.first?.bonusReps, 0)
    }

    /// A version-1 trace with only the required fields still replays.
    func testOldTraceDecodes() throws {
        let json = """
        {"version":1,"aspectRatio":0.5625,"frames":[{"t":0,"p":{"left_hip_1_joint":[0.5,0.5,0.9]}}]}
        """
        let trace = try JSONDecoder().decode(PoseTrace.self, from: Data(json.utf8))
        XCTAssertEqual(trace.frames.count, 1)
        XCTAssertNil(trace.labels)
        XCTAssertNil(trace.exerciseID)
        XCTAssertEqual(trace.poseFrames.count, 1)
    }
}
