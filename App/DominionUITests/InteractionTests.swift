import XCTest

/// Taps every button in the app (demo mode) and checks what it does. `scripts/check-ui-ids.py`
/// fails CI if a button has no identifier or no test here or in `DemoStateTests` mentions it.
final class InteractionTests: XCTestCase {
    override func setUp() {
        continueAfterFailure = false
    }

    // MARK: - Onboarding

    /// Get started → four one-tap choices → every answer "No" → Continue (enabled only when all are
    /// answered) → camera primer → Today, planned from the answers.
    func testOnboardingAllNo() {
        let app = launch(["-demoResetOnboarding", "YES"])
        tap(app.buttons["getStarted"])
        personalise(app, level: "choice-new")
        let continueButton = app.buttons["continueButton"]
        XCTAssertTrue(continueButton.waitForExistence(timeout: 5))
        XCTAssertFalse(continueButton.isEnabled, "Continue waits for every answer")
        answerAll(app, "no")
        XCTAssertTrue(continueButton.isEnabled)
        tap(continueButton)
        finishFirstRun(app)
        XCTAssertTrue(app.staticTexts["Build strength · 3 days a week"].exists, "Today uses the answers")
        XCTAssertTrue(app.staticTexts["2 × 6"].firstMatch.exists, "'New to this' starts at 6 reps, 2 sets")
    }

    /// Back goes to the previous page.
    func testOnboardingBack() {
        let app = launch(["-demoResetOnboarding", "YES"])
        tap(app.buttons["getStarted"])
        tap(app.buttons["nameSkip"])
        tap(app.buttons["choice-strength"])
        tap(app.buttons["onboardingBack"])
        XCTAssertTrue(app.buttons["choice-strength"].waitForExistence(timeout: 3), "back on the goal page")
        tap(app.buttons["onboardingBack"])
        XCTAssertTrue(app.buttons["nameSkip"].waitForExistence(timeout: 3), "back on the name page")
    }

    /// A name and a pull-up bar: the bar unlocks pull-ups; without it they're hidden. The voice primer
    /// turns voice commands on, and the plan reveal shows the session.
    func testNameEquipmentVoiceAndPlan() {
        let app = launch(["-demoResetOnboarding", "YES"])
        tap(app.buttons["getStarted"])
        personalise(app, level: "choice-regular", name: "sam", equipment: ["pullUpBar"])
        answerAll(app, "no")
        tap(app.buttons["continueButton"])
        tap(app.buttons["allowCamera"])
        tap(app.buttons["phoneSetupSkip"], timeout: 10)
        tap(app.buttons["voiceOn"])
        let summary = app.staticTexts.matching(NSPredicate(format: "label BEGINSWITH '3 exercises, about'")).firstMatch
        XCTAssertTrue(summary.waitForExistence(timeout: 5), "the plan reveal's title")
        XCTAssertTrue(app.descendants(matching: .any)["planSummary"].exists)
        tap(app.buttons["planStart"])
        tap(app.buttons["allExercises"], timeout: 5)
        XCTAssertTrue(app.buttons["exerciseRow-pull-up"].waitForExistence(timeout: 5), "the bar unlocks pull-ups")
        XCTAssertFalse(app.buttons["exerciseRow-dip"].exists, "no dip bars, no dips")
        tap(app.buttons["listDone"])
        tap(app.buttons["openSettingsScreen"])
        XCTAssertEqual(app.switches["settingVoiceCommands"].firstMatch.value as? String, "1", "voice primer turned it on")
        // Equipment can change later: add dip bars in Settings and dips appear.
        let dips = app.switches["settingEquip-dipBars"].firstMatch
        XCTAssertEqual(dips.value as? String, "0")
        dips.switches.firstMatch.tap()
        tap(app.buttons["settingsDone"])
        tap(app.buttons["allExercises"])
        XCTAssertTrue(app.buttons["exerciseRow-dip"].waitForExistence(timeout: 5), "dip bars added in Settings")
    }

    /// No equipment: pull-ups and dips are hidden.
    func testNoEquipmentHidesBarExercises() {
        let app = launch(["-demoResetOnboarding", "YES"])
        tap(app.buttons["getStarted"])
        personalise(app, level: "choice-new")
        answerAll(app, "no")
        tap(app.buttons["continueButton"])
        finishFirstRun(app)
        tap(app.buttons["allExercises"])
        XCTAssertTrue(app.buttons["exerciseRow-squat"].waitForExistence(timeout: 5))
        XCTAssertFalse(app.buttons["exerciseRow-pull-up"].exists)
        XCTAssertFalse(app.buttons["exerciseRow-dip"].exists)
    }

    /// A "Yes" leads to the advice page; "Change my answers" goes back; acknowledging continues.
    func testOnboardingAdviceChangeAndAcknowledge() {
        let app = launch(["-demoResetOnboarding", "YES"])
        tap(app.buttons["getStarted"])
        personalise(app, level: "choice-regular")
        answerAll(app, "no")
        tap(app.buttons["answer-joint-yes"])
        XCTAssertTrue(app.buttons["answer-joint-yes"].isSelected)
        tap(app.buttons["continueButton"])
        XCTAssertTrue(app.buttons["acknowledgeAdvice"].waitForExistence(timeout: 5))
        tap(app.buttons["changeAnswers"])
        XCTAssertTrue(app.buttons["continueButton"].waitForExistence(timeout: 5), "back on the questions")
        XCTAssertTrue(app.buttons["answer-joint-yes"].isSelected, "answers are kept")
        tap(app.buttons["continueButton"])
        tap(app.buttons["acknowledgeAdvice"])
        finishFirstRun(app)
    }

    // MARK: - Exercise list and progress

    func testListCategoryProgressAndHealthAnswers() {
        let app = launch(["-demoSkipOnboarding", "YES", "-demoHistory", "14"])
        tap(app.buttons["allExercises"], timeout: 10)
        XCTAssertTrue(app.descendants(matching: .any)["exerciseList"].waitForExistence(timeout: 10))

        // Category: Yoga shows yoga poses, Calisthenics brings the squat back.
        let picker = app.segmentedControls["categoryPicker"].firstMatch
        tap(picker.buttons["Yoga"])
        XCTAssertTrue(app.buttons["exerciseRow-tree"].waitForExistence(timeout: 5))
        XCTAssertFalse(app.buttons["exerciseRow-squat"].exists)
        tap(picker.buttons["Calisthenics"])
        XCTAssertTrue(app.buttons["exerciseRow-squat"].waitForExistence(timeout: 5))

        // Progress: opens history; tapping the chart selects a session; Done closes it.
        tap(app.buttons["progressButton-squat"])
        let history = app.descendants(matching: .any)["historyView"]
        XCTAssertTrue(history.waitForExistence(timeout: 5))
        let chart = app.descendants(matching: .any)["rangeChart"].firstMatch
        XCTAssertTrue(chart.waitForExistence(timeout: 3))
        XCTAssertFalse(app.staticTexts["chartSelection"].exists)
        // A short drag across the chart (it also takes a tap; through two sheets a drag is steadier).
        chart.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.5))
            .press(forDuration: 0.1, thenDragTo: chart.coordinate(withNormalizedOffset: CGVector(dx: 0.85, dy: 0.5)))
        XCTAssertTrue(app.staticTexts["chartSelection"].waitForExistence(timeout: 3),
                      "selecting a session shows its day and value in words")
        tap(app.buttons["historyDone"])
        XCTAssertTrue(waitForGone(history))

        // Health answers: the questions open pre-filled, and Continue saves and closes.
        tap(app.buttons["healthAnswersButton"])
        XCTAssertTrue(app.buttons["answer-heart-no"].waitForExistence(timeout: 5))
        XCTAssertTrue(app.buttons["answer-heart-no"].isSelected, "saved answers are shown")
        tap(app.buttons["continueButton"])
        XCTAssertTrue(waitForGone(app.buttons["continueButton"]))
    }

    /// A row opens the workout; Close returns to the list; Done returns to Today.
    func testRowOpensWorkoutAndCloseReturns() {
        let app = launch(["-demoSkipOnboarding", "YES", "-demoHistory", "14"])
        tap(app.buttons["allExercises"], timeout: 10)
        tap(app.buttons["exerciseRow-squat"])
        // Demo poses pass setup within a second, so wait for the workout itself, not the setup card.
        tap(app.buttons["closeWorkout"], timeout: 15)
        XCTAssertTrue(app.descendants(matching: .any)["exerciseList"].waitForExistence(timeout: 5))
        tap(app.buttons["listDone"])
        XCTAssertTrue(app.descendants(matching: .any)["todayView"].waitForExistence(timeout: 5))
    }

    /// Today's one Start button opens the first exercise of the session; closing comes back to Today.
    func testTodayStartOpensWorkout() {
        let app = launch(["-demoSkipOnboarding", "YES", "-demoHistory", "0"])
        XCTAssertTrue(app.staticTexts["Start your streak today"].waitForExistence(timeout: 10))
        tap(app.buttons["startToday"])
        tap(app.buttons["closeWorkout"], timeout: 15)
        XCTAssertTrue(app.descendants(matching: .any)["todayView"].waitForExistence(timeout: 5))
    }

    // MARK: - Workout

    /// Record, mute and HUD toggle and say so; the record button locks once the set starts.
    func testWorkoutToggles() {
        let app = launch(workout("squat", "clean", "setup"))
        let record = app.buttons["recordToggle"], mute = app.buttons["muteToggle"], hud = app.buttons["hudToggle"]
        XCTAssertTrue(record.waitForExistence(timeout: 15))
        XCTAssertEqual(record.value as? String, "Off")
        tap(record)
        XCTAssertEqual(record.value as? String, "On")
        tap(record)
        XCTAssertEqual(record.value as? String, "Off")

        XCTAssertEqual(mute.value as? String, "On", "voice coaching starts on")
        tap(mute)
        XCTAssertEqual(mute.value as? String, "Off")
        tap(mute)
        XCTAssertEqual(mute.value as? String, "On")

        XCTAssertFalse(app.descendants(matching: .any)["latencyHUD"].exists, "HUD off in demo mode")
        tap(hud)
        XCTAssertTrue(app.descendants(matching: .any)["latencyHUD"].waitForExistence(timeout: 3))
        tap(hud)
        XCTAssertTrue(waitForGone(app.descendants(matching: .any)["latencyHUD"]))
    }

    /// Voice commands ask for speech and microphone permission; if refused, the button stays off and
    /// the reason shows under the title.
    func testVoiceToggleWithoutPermission() {
        let app = launch(workout("squat", "clean", "setup"))
        let voice = app.buttons["voiceToggle"]
        XCTAssertTrue(voice.waitForExistence(timeout: 15))
        XCTAssertEqual(voice.value as? String, "Off")
        let springboard = XCUIApplication(bundleIdentifier: "com.apple.springboard")
        tap(voice)
        // Up to two system prompts (speech, microphone). Refuse both.
        for _ in 0..<2 {
            let deny = springboard.buttons["Don’t Allow"].firstMatch
            if deny.waitForExistence(timeout: 5) { deny.tap() }
        }
        XCTAssertEqual(voice.value as? String, "Off")
    }

    /// End set during a live set opens the review.
    func testEndSet() {
        let app = launch(workout("squat", "clean", "live"))
        let end = app.buttons["endSet"]
        XCTAssertTrue(end.waitForExistence(timeout: 20))
        // Wait for a rep so the set has something to review.
        let counter = app.descendants(matching: .any)["liveCounter"]
        expectation(for: NSPredicate(format: "NOT (label BEGINSWITH '0 ')"), evaluatedWith: counter)
        waitForExpectations(timeout: 20)
        tap(end)
        XCTAssertTrue(app.descendants(matching: .any)["reviewSheet"].waitForExistence(timeout: 5))
    }

    // MARK: - Ghost coach

    /// Before a set: the figure button plays the demo full screen; a tap skips it.
    func testShowFormInSetupAndSkip() {
        let app = launch(workout("squat", "clean", "setup"))
        tap(app.buttons["showForm"], timeout: 20)
        let intro = app.descendants(matching: .any)["ghostIntro"]
        XCTAssertTrue(intro.waitForExistence(timeout: 5))
        XCTAssertTrue(app.descendants(matching: .any)["ghostCoach"].exists, "the figure is drawn")
        XCTAssertTrue(app.descendants(matching: .any)["ghostWatch"].exists, "two things to watch")
        tap(app.buttons["ghostGotIt"])
        XCTAssertTrue(waitForGone(intro))
    }

    /// During a set: the demo shows as an inset and closes by itself on the next rep; the set keeps going.
    func testShowFormDuringSetClosesOnNextRep() {
        let app = launch(workout("squat", "clean", "live"))
        XCTAssertTrue(app.buttons["endSet"].waitForExistence(timeout: 20), "the set is live first")
        // Tap just after a rep lands, so there's a whole rep (2.8 s in demo) to see the inset before it closes.
        let counter = app.descendants(matching: .any)["liveCounter"]
        let before = counter.label
        expectation(for: NSPredicate(format: "label != %@", before), evaluatedWith: counter)
        waitForExpectations(timeout: 10)
        tap(app.buttons["showForm"])
        let inset = app.descendants(matching: .any)["ghostInset"]
        XCTAssertTrue(inset.waitForExistence(timeout: 2))
        XCTAssertTrue(app.buttons["endSet"].exists, "the set is still running")
        XCTAssertTrue(waitForGone(inset, timeout: 10), "closes on the next rep (one every 2.8 s in demo)")
    }

    /// Holds have no reps: the inset closes by itself after one pass of the clean rep.
    func testShowFormDuringHoldClosesAfterOnePass() {
        let app = launch(workout("plank", "clean", "live"))
        XCTAssertTrue(app.buttons["endSet"].waitForExistence(timeout: 20), "the set is live first")
        tap(app.buttons["showForm"])
        let inset = app.descendants(matching: .any)["ghostInset"]
        XCTAssertTrue(inset.waitForExistence(timeout: 3))
        XCTAssertTrue(waitForGone(inset, timeout: 12), "closes after one pass (about 5 s)")
    }

    /// The intro plays once per exercise: Next set doesn't replay it. (In the live demo the intro gives way
    /// as soon as setup passes, so this checks the second set only.)
    func testGhostIntroPlaysOnce() {
        let app = launch(workout("squat", "clean", "live") + ["-demoGhost", "intro"])
        tap(app.buttons["endSet"], timeout: 20)
        tap(app.buttons["painGood"], timeout: 10)
        tap(app.buttons["nextSet"])
        XCTAssertFalse(app.descendants(matching: .any)["ghostIntro"].waitForExistence(timeout: 4), "no second intro")
    }

    // MARK: - Settings

    /// Toggles persist, and "Voice coaching" off means the next workout starts muted.
    func testSettingsTogglesPersistAndReachTheWorkout() {
        let app = launch(["-demoSkipOnboarding", "YES", "-demoHistory", "0"])
        tap(app.buttons["openSettingsScreen"], timeout: 10)
        let voice = app.switches["settingVoiceCoaching"].firstMatch, haptics = app.switches["settingHaptics"].firstMatch
        XCTAssertTrue(voice.waitForExistence(timeout: 5))
        XCTAssertEqual(voice.value as? String, "1")
        XCTAssertEqual(app.switches["settingVoiceCommands"].firstMatch.value as? String, "0", "voice commands start off")
        voice.switches.firstMatch.tap()
        haptics.switches.firstMatch.tap()
        XCTAssertEqual(voice.value as? String, "0")
        XCTAssertEqual(haptics.value as? String, "0")
        tap(app.buttons["settingsDone"])
        tap(app.buttons["openSettingsScreen"])
        XCTAssertEqual(app.switches["settingVoiceCoaching"].firstMatch.value as? String, "0", "kept")
        XCTAssertEqual(app.switches["settingHaptics"].firstMatch.value as? String, "0", "kept")
        tap(app.buttons["settingsDone"])
        tap(app.buttons["startToday"])
        let mute = app.buttons["muteToggle"]
        XCTAssertTrue(mute.waitForExistence(timeout: 15))
        XCTAssertEqual(mute.value as? String, "Off", "voice coaching off from Settings")
    }

    func testSettingsHealthAnswersAndWhatWeStore() {
        let app = launch(["-demoSkipOnboarding", "YES", "-demoHistory", "0"])
        tap(app.buttons["openSettingsScreen"], timeout: 10)
        tap(app.buttons["settingHealthAnswers"])
        XCTAssertTrue(app.buttons["answer-heart-no"].waitForExistence(timeout: 5))
        tap(app.buttons["continueButton"])
        XCTAssertTrue(waitForGone(app.buttons["continueButton"]))
        scrollTo(app.buttons["settingWhatWeStore"], in: app)
        tap(app.buttons["settingWhatWeStore"])
        XCTAssertTrue(app.staticTexts["No video, ever"].waitForExistence(timeout: 5))
        XCTAssertTrue(app.descendants(matching: .any)["whatWeStore"].exists)
    }

    /// Delete asks first (Cancel keeps everything), then removes it all and starts day one again.
    func testDeleteAllReturnsToDayOne() {
        let app = launch(["-demoSkipOnboarding", "YES", "-demoHistory", "14"])
        tap(app.buttons["openSettingsScreen"], timeout: 10)
        scrollTo(app.buttons["settingDeleteAll"], in: app)
        tap(app.buttons["settingDeleteAll"])
        XCTAssertTrue(app.buttons["confirmDeleteAll"].firstMatch.waitForExistence(timeout: 5), "asks first")
        // Cancel: a button on some iOS versions, a tap outside the dialog on others.
        if app.buttons["cancelDeleteAll"].firstMatch.exists {
            app.buttons["cancelDeleteAll"].firstMatch.tap()
        } else {
            app.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.1)).tap()
        }
        XCTAssertTrue(waitForGone(app.buttons["confirmDeleteAll"].firstMatch), "Cancel keeps everything")
        XCTAssertTrue(app.descendants(matching: .any)["settingsView"].exists)
        tap(app.buttons["settingDeleteAll"])
        tap(app.buttons["confirmDeleteAll"].firstMatch)
        XCTAssertTrue(app.buttons["getStarted"].waitForExistence(timeout: 5), "back to day one")
        XCTAssertFalse(app.buttons["deleteErrorOK"].exists, "deleting succeeded")
    }

    // MARK: - Guided session

    /// Up next: "Stop for today" returns to Today; "Start now" opens the next exercise.
    func testUpNextStopAndStart() {
        var app = launch(["-demoSkipOnboarding", "YES", "-demoHistory", "0", "-demoStage", "upnext"])
        tap(app.buttons["upNextStop"], timeout: 10)
        XCTAssertTrue(app.descendants(matching: .any)["todayView"].waitForExistence(timeout: 5))
        app.terminate()
        app = launch(["-demoSkipOnboarding", "YES", "-demoHistory", "0", "-demoStage", "upnext"])
        tap(app.buttons["upNextStart"], timeout: 10)
        XCTAssertTrue(app.buttons["closeWorkout"].waitForExistence(timeout: 15), "the next exercise opens")
    }

    func testRevealDone() {
        let app = launch(["-demoSkipOnboarding", "YES", "-demoHistory", "14", "-demoTrainedToday", "YES",
                          "-demoStage", "reveal"])
        tap(app.buttons["revealDone"], timeout: 10)
        XCTAssertTrue(waitForGone(app.descendants(matching: .any)["reveal"]))
        XCTAssertTrue(app.descendants(matching: .any)["todayView"].exists)
    }

    // MARK: - Review

    /// Good → rest runs, +15 s adds time, Next set goes back to setup.
    func testReviewGoodRestAndNextSet() throws {
        let app = launch(workout("squat", "clean", "review"))
        tap(app.buttons["painGood"], timeout: 30)
        let rest = app.staticTexts.matching(NSPredicate(format: "label ENDSWITH 'seconds of rest left'")).firstMatch
        XCTAssertTrue(rest.waitForExistence(timeout: 5))
        let before = try XCTUnwrap(Int(rest.label.prefix { $0.isNumber }))
        tap(app.buttons["addRest"])
        let after = try XCTUnwrap(Int(rest.label.prefix { $0.isNumber }))
        XCTAssertGreaterThan(after, before + 10, "+15 s adds about 15 seconds")
        XCTAssertTrue(app.descendants(matching: .any)["targetStepper"].exists, "the next set's target can change while resting")
        tap(app.buttons["nextSet"])
        // Demo poses pass setup within a second, so check the set number rather than the setup card.
        XCTAssertTrue(app.staticTexts.containing(NSPredicate(format: "label BEGINSWITH 'Set 2 of 3'")).firstMatch
            .waitForExistence(timeout: 10))
    }

    /// Some discomfort → the ease-off message, and Next set stays available.
    func testReviewDiscomfort() {
        let app = launch(workout("squat", "clean", "review"))
        tap(app.buttons["painDiscomfort"], timeout: 30)
        XCTAssertTrue(app.staticTexts.containing(NSPredicate(format: "label BEGINSWITH 'Ease off'")).firstMatch
            .waitForExistence(timeout: 5))
        XCTAssertTrue(app.buttons["nextSet"].exists)
    }

    /// Pain → stop message, no Next set; Finish closes the workout.
    func testReviewPainStopsAndFinish() {
        let app = launch(workout("squat", "clean", "review"))
        tap(app.buttons["painPain"], timeout: 30)
        XCTAssertTrue(app.staticTexts.containing(NSPredicate(format: "label BEGINSWITH \"Let's stop\"")).firstMatch
            .waitForExistence(timeout: 5))
        XCTAssertFalse(app.buttons["nextSet"].exists, "pain never invites another set")
        tap(app.buttons["finishWorkout"])
        XCTAssertTrue(app.descendants(matching: .any)["todayView"].waitForExistence(timeout: 5))
    }

    // MARK: - Camera states

    func testCameraDeniedOpensSettings() {
        let app = launch(workout("squat", "clean", "denied"))
        tap(app.buttons["openSettings"], timeout: 15)
        let settings = XCUIApplication(bundleIdentifier: "com.apple.Preferences")
        XCTAssertTrue(settings.wait(for: .runningForeground, timeout: 10))
    }

    func testCameraFailedRetries() {
        let app = launch(workout("squat", "clean", "failed"))
        tap(app.buttons["retryCamera"], timeout: 15)
        // Demo keeps the camera failed, so retrying lands back on the same state rather than hanging.
        XCTAssertTrue(app.buttons["retryCamera"].waitForExistence(timeout: 10))
    }

    // MARK: - Helpers

    private func launch(_ arguments: [String]) -> XCUIApplication {
        let app = XCUIApplication()
        app.launchArguments = arguments
        app.launch()
        return app
    }

    private func workout(_ id: String, _ script: String, _ stage: String) -> [String] {
        ["-demoSkipOnboarding", "YES", "-demoHistory", "14", "-demoWorkout", id, "-demoScript", script,
         "-demoStage", stage]
    }

    private func tap(_ element: XCUIElement, timeout: TimeInterval = 5, file: StaticString = #filePath, line: UInt = #line) {
        XCTAssertTrue(element.waitForExistence(timeout: timeout), "\(element) never appeared", file: file, line: line)
        element.tap()
    }

    /// Name (skipped), the four one-tap pages (goal, level, days, focus), then equipment (none).
    private func personalise(_ app: XCUIApplication, level: String, name: String? = nil, equipment: [String] = []) {
        if let name {
            let field = app.textFields["nameField"]
            XCTAssertTrue(field.waitForExistence(timeout: 5))
            field.tap()
            field.typeText(name)
        }
        tap(app.buttons[name == nil ? "nameSkip" : "nameContinue"])
        for choice in ["choice-strength", level, "choice-3", "choice-fullBody"] { tap(app.buttons[choice]) }
        for item in equipment { tap(app.buttons["equip-\(item)"]) }
        tap(app.buttons["equipmentContinue"])
    }

    /// After the safety questions: camera primer → phone setup (live check) → voice primer → plan → Today.
    private func finishFirstRun(_ app: XCUIApplication) {
        tap(app.buttons["allowCamera"])
        XCTAssertTrue(app.descendants(matching: .any)["phoneSetupReady"].waitForExistence(timeout: 20), "goes green")
        tap(app.buttons["phoneSetupContinue"])
        tap(app.buttons["voiceNotNow"])
        tap(app.buttons["planStart"])
        XCTAssertTrue(app.descendants(matching: .any)["todayView"].waitForExistence(timeout: 5))
    }

    /// Lists build rows lazily: swipe up until the element exists (or give up after a few swipes).
    private func scrollTo(_ element: XCUIElement, in app: XCUIApplication) {
        var tries = 0
        while !element.exists && tries < 6 { app.swipeUp(); tries += 1 }
    }

    private func answerAll(_ app: XCUIApplication, _ answer: String) {
        let buttons = app.buttons.matching(NSPredicate(format: "identifier BEGINSWITH 'answer-' AND identifier ENDSWITH %@", "-\(answer)"))
        XCTAssertTrue(buttons.firstMatch.waitForExistence(timeout: 5))
        for i in 0..<buttons.count { buttons.element(boundBy: i).tap() }
    }

    private func waitForGone(_ element: XCUIElement, timeout: TimeInterval = 5) -> Bool {
        let gone = expectation(for: NSPredicate(format: "exists == false"), evaluatedWith: element)
        return XCTWaiter().wait(for: [gone], timeout: timeout) == .completed
    }
}
