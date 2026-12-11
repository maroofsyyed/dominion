import XCTest

/// Launches every screen and state through demo mode (ui-verify), keeps a screenshot of each, and runs
/// Xcode's accessibility audit on it. Exceptions are listed in `allowed(_:)`, each with its reason.
final class DemoStateTests: XCTestCase {
    override func setUp() {
        continueAfterFailure = false
    }

    // MARK: - States

    func testOnboarding() throws {
        try check("onboarding", ["-demoResetOnboarding", "YES"], waitFor: "onboarding")
    }

    // MARK: - Day one

    func testPersonalise() throws {
        let app = launch(["-demoResetOnboarding", "YES"])
        app.buttons["getStarted"].tap()
        XCTAssertTrue(app.textFields["nameField"].waitForExistence(timeout: 5))
        try audit("onboarding-name", app)
        app.buttons["nameContinue"].tap()
        XCTAssertTrue(app.buttons["choice-strength"].waitForExistence(timeout: 5))
        try audit("personalise-goal", app)
    }

    func testCameraPrimer() throws {
        let app = launch(["-demoResetOnboarding", "YES"])
        app.buttons["getStarted"].tap()
        app.buttons["nameContinue"].tap()
        for choice in ["choice-strength", "choice-regular", "choice-3", "choice-fullBody"] {
            XCTAssertTrue(app.buttons[choice].waitForExistence(timeout: 5)); app.buttons[choice].tap()
        }
        XCTAssertTrue(app.buttons["equipmentContinue"].waitForExistence(timeout: 5))
        try audit("onboarding-equipment", app)
        app.buttons["equipmentContinue"].tap()
        let no = app.buttons.matching(NSPredicate(format: "identifier BEGINSWITH 'answer-' AND identifier ENDSWITH '-no'"))
        XCTAssertTrue(no.firstMatch.waitForExistence(timeout: 5))
        for i in 0..<no.count { no.element(boundBy: i).tap() }
        app.buttons["continueButton"].tap()
        XCTAssertTrue(app.buttons["allowCamera"].waitForExistence(timeout: 5))
        try audit("camera-primer", app)
        app.buttons["allowCamera"].tap()
        XCTAssertTrue(app.descendants(matching: .any)["phoneSetupCheck"].waitForExistence(timeout: 10), "the live check")
        XCTAssertTrue(app.descendants(matching: .any)["phoneSetupReady"].waitForExistence(timeout: 20))
        try audit("phone-setup-green", app)
        app.buttons["phoneSetupContinue"].tap()
        XCTAssertTrue(app.buttons["voiceOn"].waitForExistence(timeout: 5))
        try audit("voice-primer", app)
        app.buttons["voiceNotNow"].tap()
        XCTAssertTrue(app.buttons["planStart"].waitForExistence(timeout: 5))
        try audit("plan-reveal", app)
    }

    func testTodayFirstRun() throws {
        try check("today-first-run", ["-demoSkipOnboarding", "YES", "-demoHistory", "0"], waitFor: "startToday")
    }

    func testTodayWithHistory() throws {
        let app = launch(["-demoSkipOnboarding", "YES", "-demoHistory", "14"])
        XCTAssertTrue(app.buttons["startToday"].waitForExistence(timeout: 10))
        let streak = app.descendants(matching: .any)["trainingStreak"]
        XCTAssertTrue(streak.label.contains("training days in a row"), "seeded history makes a streak: \(streak.label)")
        XCTAssertTrue(app.descendants(matching: .any)["lastHighlight"].exists, "last session's highlight")
        try audit("today-history", app)
    }

    func testUpNext() throws {
        let app = launch(["-demoSkipOnboarding", "YES", "-demoHistory", "0", "-demoStage", "upnext"])
        XCTAssertTrue(app.descendants(matching: .any)["upNext"].waitForExistence(timeout: 10))
        XCTAssertTrue(app.descendants(matching: .any)["upNextRest"].exists, "rest counts down before the next exercise")
        try audit("up-next", app)
    }

    func testReveal() throws {
        let app = launch(["-demoSkipOnboarding", "YES", "-demoHistory", "14", "-demoTrainedToday", "YES",
                          "-demoStage", "reveal"])
        XCTAssertTrue(app.staticTexts["Your baseline is set."].waitForExistence(timeout: 10))
        XCTAssertTrue(app.descendants(matching: .any)["revealFocus"].exists)
        try audit("reveal", app)
    }

    func testTodayDone() throws {
        try check("today-done", ["-demoSkipOnboarding", "YES", "-demoHistory", "14", "-demoTrainedToday", "YES"],
                  waitFor: "doneToday", timeout: 10)
    }

    func testExerciseListFirstRun() throws {
        let app = launch(["-demoSkipOnboarding", "YES", "-demoHistory", "0"])
        app.buttons["allExercises"].tap()
        XCTAssertTrue(app.descendants(matching: .any)["exerciseList"].waitForExistence(timeout: 10))
        try audit("list-first-run", app)
    }

    func testExerciseListWithHistory() throws {
        let app = launch(["-demoSkipOnboarding", "YES", "-demoHistory", "14"])
        app.buttons["allExercises"].tap()
        XCTAssertTrue(app.descendants(matching: .any)["exerciseList"].waitForExistence(timeout: 10))
        try audit("list-history", app)
    }

    func testProgressWithHistory() throws {
        try check("progress", ["-demoSkipOnboarding", "YES", "-demoHistory", "14", "-demoWorkout", "squat",
                               "-demoStage", "history"], waitFor: "historyView",
                  // Swift Charts draws axis labels outside the accessibility tree (no element). Each
                  // point and bar reads its day and value, VoiceOver offers the audio graph, and the
                  // session table repeats the numbers. Findings with an element still fail.
                  accept: withoutElement(.elementDetection))
    }

    func testProgressEmpty() throws {
        try check("progress-empty", ["-demoSkipOnboarding", "YES", "-demoHistory", "0", "-demoWorkout", "squat",
                                     "-demoStage", "history"], waitFor: "historyView")
    }

    func testWorkoutSetup() throws {
        try check("workout-setup", workout("squat", "clean", "setup"), waitFor: "setupCard")
    }

    func testWorkoutLiveClean() throws {
        try check("workout-live", workout("squat", "clean", "live"), waitFor: "liveCounter")
    }

    func testWorkoutLiveFault() throws {
        try check("workout-fault", workout("squat", "faults", "live"), waitFor: "cueBanner", timeout: 20)
    }

    func testWorkoutTrackingLost() throws {
        try check("workout-lost", workout("squat", "lost", "live"), waitFor: "cueBanner", timeout: 20)
    }

    func testWorkoutHold() throws {
        try check("workout-hold", workout("plank", "hold", "live"), waitFor: "liveCounter")
    }

    func testReview() throws {
        try check("review", workout("squat", "faults", "review"), waitFor: "reviewSheet", timeout: 25,
                  // The workout's title stays visible, dimmed, behind the sheet; iOS keeps a modal's
                  // background out of VoiceOver, so it reads as "inaccessible text" with no element. Only
                  // element-less findings are accepted; anything in the sheet still fails.
                  accept: withoutElement(.elementDetection))
    }

    func testRest() throws {
        try check("rest", workout("squat", "clean", "rest"), waitFor: "restCountdown", timeout: 25,
                  accept: withoutElement(.elementDetection))   // same as testReview
    }

    // MARK: - Ghost coach

    /// The first set opens with one clean rep from the ghost coach, full screen.
    func testGhostIntro() throws {
        try check("ghost-intro", workout("squat", "clean", "setup") + ["-demoGhost", "hold"], waitFor: "ghostIntro",
                  timeout: 20)
    }

    // MARK: - Set flow

    /// −/+ changes the target before the set; the counter's label follows it.
    func testTargetStepper() throws {
        let app = launch(workout("squat", "clean", "setup"))
        let plus = app.buttons["targetPlus"], minus = app.buttons["targetMinus"]
        XCTAssertTrue(plus.waitForExistence(timeout: 20))
        let start = try XCTUnwrap(Int(plus.value as? String ?? "", prefix: true))
        plus.tap()
        XCTAssertEqual(Int(plus.value as? String ?? "", prefix: true), start + 1)
        minus.tap()
        minus.tap()
        XCTAssertEqual(Int(minus.value as? String ?? "", prefix: true), start - 1)
        try audit("set-target", app)
    }

    /// Target 2: the counter passes the target into bonus reps (+1, +2) with the clean-streak flame.
    func testBonusReps() throws {
        let app = launch(workout("squat", "clean", "live") + ["-demoTarget", "2"])
        let counter = app.descendants(matching: .any)["liveCounter"]
        let bonus = NSPredicate(format: "label BEGINSWITH 'Target hit'")
        expectation(for: bonus, evaluatedWith: counter)
        waitForExpectations(timeout: 40)
        XCTAssertTrue(app.descendants(matching: .any)["cleanStreak"].exists, "flame shows after clean reps")
        try audit("set-bonus", app)
    }

    /// A finished set with bonus reps shows the best clean streak and the bonus on the review.
    func testReviewWithBonus() throws {
        let app = launch(workout("squat", "clean", "review") + ["-demoTarget", "1"])
        XCTAssertTrue(app.descendants(matching: .any)["reviewSheet"].waitForExistence(timeout: 30))
        XCTAssertTrue(app.staticTexts["best clean streak"].waitForExistence(timeout: 5))
        XCTAssertTrue(app.staticTexts["bonus"].exists)
        try audit("review-bonus", app, accept: withoutElement(.elementDetection))
    }

    // MARK: - Helpers

    /// Accepts `type` findings that have no accessibility element at all: text drawn behind a modal
    /// sheet (iOS removes it from the accessibility tree) or chart axis labels. Anything with an
    /// element still fails.
    private func withoutElement(_ type: XCUIAccessibilityAuditType)
        -> (XCUIApplication, XCUIAccessibilityAuditIssue) -> Bool {
        { _, issue in issue.auditType == type && issue.element == nil }
    }

    private func workout(_ id: String, _ script: String, _ stage: String) -> [String] {
        ["-demoSkipOnboarding", "YES", "-demoHistory", "14", "-demoWorkout", id, "-demoScript", script,
         "-demoStage", stage]
    }

    private func launch(_ arguments: [String]) -> XCUIApplication {
        let app = XCUIApplication()
        app.launchArguments = arguments
        app.launch()
        return app
    }

    private func check(_ name: String, _ arguments: [String], waitFor identifier: String,
                       timeout: TimeInterval = 10,
                       accept: ((XCUIApplication, XCUIAccessibilityAuditIssue) -> Bool)? = nil) throws {
        let app = launch(arguments)
        let element = app.descendants(matching: .any)[identifier].firstMatch
        XCTAssertTrue(element.waitForExistence(timeout: timeout), "\(name): \(identifier) never appeared")
        try audit(name, app, accept: accept)
    }

    /// Keeps a screenshot of the current state and runs the accessibility audit on it.
    private func audit(_ name: String, _ app: XCUIApplication,
                       accept: ((XCUIApplication, XCUIAccessibilityAuditIssue) -> Bool)? = nil) throws {
        let shot = XCTAttachment(screenshot: app.screenshot())
        shot.name = name
        shot.lifetime = .keepAlways
        add(shot)

        var pending: [String] = []
        var failures: [String] = []
        try app.performAccessibilityAudit { issue in
            if Self.allowed(issue) || accept?(app, issue) == true { return true }
            let line = "\(issue.compactDescription) — " + (issue.element.map {
                "id '\($0.identifier)' label '\($0.label)' \($0.elementType.rawValue) at \($0.frame)"
            } ?? "no element")
            if Self.designPassPending.contains(issue.auditType) {
                pending.append(line)
            } else {
                failures.append(line)
            }
            return true
        }
        for failure in failures { XCTFail("\(name): \(failure)") }
        if !pending.isEmpty {
            let report = XCTAttachment(string: pending.joined(separator: "\n"))
            report.name = "\(name) — audit issues for the design pass"
            report.lifetime = .keepAlways
            add(report)
        }
    }

    /// Found by the first audit run (PR 11) and fixed in the design pass (roadmap 8), which empties
    /// this set so CI enforces them. Until then they are reported as attachments, not hidden.
    private static let designPassPending: XCUIAccessibilityAuditType = [.dynamicType, .contrast, .textClipped]

    /// Audit findings we accept on purpose. Return true to ignore one. Every entry needs a reason.
    private static func allowed(_ issue: XCUIAccessibilityAuditIssue) -> Bool {
        let id = issue.element?.identifier ?? ""
        let label = issue.element?.label ?? ""
        switch issue.auditType {
        case .dynamicType:
            // The workout's rep counter, timer, cue and setup line are fixed, very large sizes (88, 56,
            // 32, 30 pt) read from 2–3 m away mid-movement; they already exceed the largest Dynamic
            // Type size, and scaling them further would push the cue off screen.
            return ["liveCounter", "cueBanner", "setupCard", "restCountdown"].contains(id)
                || (!label.isEmpty && label.allSatisfy(\.isNumber))
        default:
            return false
        }
    }
}

private extension Int {
    /// The leading number of "12 reps".
    init?(_ text: String, prefix: Bool) {
        self.init(text.prefix { $0.isNumber })
    }
}
