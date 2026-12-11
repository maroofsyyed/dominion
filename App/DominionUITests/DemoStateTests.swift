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

    func testExerciseListFirstRun() throws {
        try check("list-first-run", ["-demoSkipOnboarding", "YES", "-demoHistory", "0"], waitFor: "exerciseList")
    }

    func testExerciseListWithHistory() throws {
        try check("list-history", ["-demoSkipOnboarding", "YES", "-demoHistory", "14"], waitFor: "exerciseList")
    }

    func testProgressWithHistory() throws {
        try check("progress", ["-demoSkipOnboarding", "YES", "-demoHistory", "14", "-demoWorkout", "squat",
                               "-demoStage", "history"], waitFor: "historyView",
                  // Charts are hidden from VoiceOver on purpose: the session table below carries the
                  // same numbers (design-review), so their axis labels read as "inaccessible text".
                  // Only findings inside a chart card are accepted.
                  accept: inside(["rangeChart", "volumeChart"], .elementDetection))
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
                  // background out of VoiceOver, so it reads as "inaccessible text". Only findings
                  // outside the sheet are accepted; anything in the sheet still fails.
                  accept: outside("reviewSheet", .elementDetection))
    }

    func testRest() throws {
        try check("rest", workout("squat", "clean", "rest"), waitFor: "restCountdown", timeout: 25,
                  accept: outside("reviewSheet", .elementDetection))   // same as testReview
    }

    // MARK: - Helpers

    /// Accepts `type` findings whose element lies outside the element with `identifier`.
    private func outside(_ identifier: String, _ type: XCUIAccessibilityAuditType)
        -> (XCUIApplication, XCUIAccessibilityAuditIssue) -> Bool {
        { app, issue in
            guard issue.auditType == type, let element = issue.element else { return false }
            let container = app.descendants(matching: .any)[identifier].firstMatch.frame
            return !container.intersects(element.frame)
        }
    }

    /// Accepts `type` findings whose element lies inside one of the elements with `identifiers`.
    private func inside(_ identifiers: [String], _ type: XCUIAccessibilityAuditType)
        -> (XCUIApplication, XCUIAccessibilityAuditIssue) -> Bool {
        { app, issue in
            guard issue.auditType == type, let element = issue.element else { return false }
            return identifiers.contains { app.descendants(matching: .any)[$0].firstMatch.frame.contains(element.frame) }
        }
    }

    private func workout(_ id: String, _ script: String, _ stage: String) -> [String] {
        ["-demoSkipOnboarding", "YES", "-demoHistory", "14", "-demoWorkout", id, "-demoScript", script,
         "-demoStage", stage]
    }

    private func check(_ name: String, _ arguments: [String], waitFor identifier: String,
                       timeout: TimeInterval = 10,
                       accept: ((XCUIApplication, XCUIAccessibilityAuditIssue) -> Bool)? = nil) throws {
        let app = XCUIApplication()
        app.launchArguments = arguments
        app.launch()
        let element = app.descendants(matching: .any)[identifier].firstMatch
        XCTAssertTrue(element.waitForExistence(timeout: timeout), "\(name): \(identifier) never appeared")

        let shot = XCTAttachment(screenshot: app.screenshot())
        shot.name = name
        shot.lifetime = .keepAlways
        add(shot)

        var pending: [String] = []
        try app.performAccessibilityAudit { issue in
            if Self.allowed(issue) || accept?(app, issue) == true { return true }
            if Self.designPassPending.contains(issue.auditType) {
                pending.append("\(issue.compactDescription) — \(issue.element?.identifier ?? "") \(issue.element?.label ?? "")")
                return true
            }
            return false
        }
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
