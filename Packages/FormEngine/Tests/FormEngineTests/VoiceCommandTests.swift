import XCTest
@testable import FormEngine

final class VoiceCommandTests: XCTestCase {
    func testPlainCommands() {
        XCTAssertEqual(VoiceCommand.parse("Done."), .endSet)
        XCTAssertEqual(VoiceCommand.parse("okay that's it"), .endSet)
        XCTAssertEqual(VoiceCommand.parse("Next set please"), .nextSet)
        XCTAssertEqual(VoiceCommand.parse("let's go"), .nextSet)
        XCTAssertEqual(VoiceCommand.parse("can I get more time"), .moreRest)
        XCTAssertEqual(VoiceCommand.parse("say that again?"), .repeatLast)
        XCTAssertEqual(VoiceCommand.parse("Be quiet"), .mute)
        XCTAssertEqual(VoiceCommand.parse("talk to me"), .unmute)
    }

    func testLongerAndLaterPhrasesWin() {
        XCTAssertEqual(VoiceCommand.parse("no pain"), .feltFine, "negation beats the bare word")
        XCTAssertEqual(VoiceCommand.parse("stop talking"), .mute)
        XCTAssertEqual(VoiceCommand.parse("not good"), .feltDiscomfort)
        XCTAssertEqual(VoiceCommand.parse("it was good but now it hurts"), .feltPain, "what was said last")
        XCTAssertEqual(VoiceCommand.parse("skip rest"), .nextSet)
    }

    func testWholeWordsOnly() {
        XCTAssertNil(VoiceCommand.parse("goodness"), "'good' inside another word")
        XCTAssertNil(VoiceCommand.parse("painting the wall"))
        XCTAssertNil(VoiceCommand.parse("restart"))
        XCTAssertNil(VoiceCommand.parse(""))
        XCTAssertNil(VoiceCommand.parse("um"))
    }

    func testEveryCommandHasAPhrase() {
        let covered = Set(VoiceCommand.phrases.map { $0.1 })
        for command in VoiceCommand.allCases { XCTAssertTrue(covered.contains(command), command.rawValue) }
    }
}
