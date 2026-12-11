import XCTest
@testable import FormEngine

final class EchoGuardTests: XCTestCase {
    private let review = "8 reps, 6 clean. Main thing to fix: excessive forward lean (twice). Chest up. How did that feel?"

    func testImmediateAnswerAfterTheReviewQuestionIsAccepted() {
        var guardian = EchoGuard()
        guardian.coachStarted(review, at: 10)
        guardian.coachFinished(at: 16)
        XCTAssertFalse(guardian.shouldIgnore("good", at: 16.2))
        XCTAssertEqual(VoiceCommand.parse("good"), .feltFine)
        XCTAssertFalse(guardian.shouldIgnore("pain", at: 16.2))
    }

    func testLateTranscriptOfACueIsRejected() {
        var guardian = EchoGuard()
        guardian.coachStarted("Stop higher, at about ninety degrees at the elbow.", at: 20)
        guardian.coachFinished(at: 22.5)
        // The recognizer hands over the cue's words after the line has ended.
        XCTAssertTrue(guardian.shouldIgnore("stop higher", at: 23.2))
        XCTAssertTrue(guardian.shouldIgnore("ninety degrees at the elbow", at: 24))
    }

    func testTheReviewsOwnWordsAreRejectedAfterItEnds() {
        var guardian = EchoGuard()
        guardian.coachStarted(review, at: 10)
        guardian.coachFinished(at: 16)
        XCTAssertTrue(guardian.shouldIgnore("how did that feel", at: 16.6))
    }

    func testEverythingIsIgnoredWhileTheCoachSpeaks() {
        var guardian = EchoGuard()
        guardian.coachStarted("Rest. 60 seconds.", at: 5)
        XCTAssertTrue(guardian.isCoachSpeaking)
        XCTAssertTrue(guardian.shouldIgnore("next set", at: 5.5))
    }

    func testShortTailOnlyForOtherWords() {
        var guardian = EchoGuard()
        guardian.coachStarted("Chest up.", at: 0)
        guardian.coachFinished(at: 1)
        XCTAssertTrue(guardian.shouldIgnore("done", at: 1.05))
        XCTAssertFalse(guardian.shouldIgnore("done", at: 1.2))
        XCTAssertLessThanOrEqual(EchoGuard.tail, 0.5)
    }

    func testEchoWindowExpires() {
        var guardian = EchoGuard()
        guardian.coachStarted("Stop higher.", at: 0)
        guardian.coachFinished(at: 1)
        XCTAssertFalse(guardian.shouldIgnore("stop", at: 1 + EchoGuard.echoWindow + 0.1))
    }

    func testANewLineCutsOffTheOldOne() {
        var guardian = EchoGuard()
        guardian.coachStarted("Rest. 60 seconds.", at: 0)
        guardian.coachStarted("Set done.", at: 1)   // interrupted, no didFinish for the first
        guardian.coachFinished(at: 2)
        XCTAssertFalse(guardian.isCoachSpeaking)
        XCTAssertTrue(guardian.shouldIgnore("set done", at: 2.5))
        XCTAssertFalse(guardian.shouldIgnore("good", at: 2.5))
    }

    func testEmptyHeardTextIsIgnored() {
        XCTAssertTrue(EchoGuard().shouldIgnore("  ", at: 0))
    }
}
