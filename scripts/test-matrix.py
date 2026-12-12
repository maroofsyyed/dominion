#!/usr/bin/env python3
"""Generates docs/TEST_MATRIX.md from the code and fails if any row has no test.

Rows come from the source, not from memory:
- interactive elements: every accessibilityIdentifier in App/Dominion, with the UI tests that use it;
- screens and states: the design-review inventory, each mapped to the tests that reach it;
- voice: every phrase in VoiceCommand.phrases, every command in every moment, spoken rep targets;
- fixed strings: every Text/Label/Button/say("…") literal in App/Dominion, plus the engine's lines;
- engine behaviours: each mapped to unit tests.
A row is covered when every test it names exists. App strings are also checked for medical words.

Usage: scripts/test-matrix.py [--write]   (without --write it only checks)
"""
import pathlib
import re
import sys

ROOT = pathlib.Path(__file__).resolve().parent.parent
APP = ROOT / "App" / "Dominion"
UI_TESTS = ROOT / "App" / "DominionUITests"
UNIT_TESTS = ROOT / "Packages" / "FormEngine" / "Tests"
ENGINE = ROOT / "Packages" / "FormEngine" / "Sources" / "FormEngine"

MEDICAL = re.compile(r"\b(injur\w*|rehab\w*|treat\w*|diagnos\w*|pain-free|therap\w*|cure\w*|heal(s|ing)?|"
                     r"recover\w*|symptom\w*|patient\w*)\b", re.I)


def test_bodies(folder):
    """{test name: body} for every `func test…` under folder."""
    out = {}
    for f in folder.rglob("*.swift"):
        text = f.read_text()
        starts = [(m.start(), m.group(1)) for m in re.finditer(r"func (test\w+)\(", text)]
        for i, (pos, name) in enumerate(starts):
            end = starts[i + 1][0] if i + 1 < len(starts) else len(text)
            out[name] = text[pos:end]
    return out


UI = test_bodies(UI_TESTS)
UNIT = test_bodies(UNIT_TESTS)
ALL = {**UNIT, **UI}

# The design-review inventory plus the set-flow states. Each maps to tests that reach and check it.
STATES = [
    ("Onboarding: welcome with the ghost coach squatting", ["testOnboarding", "testOnboardingAllNo"]),
    ("Onboarding: personalise in 4 taps (goal, level, days, focus), Back", ["testPersonalise", "testOnboardingAllNo", "testOnboardingBack"]),
    ("Onboarding: answers feed Progression and Today", ["testOnboardingAllNo", "testLevelShapesTheFirstTargets", "testFirstSessionIsThreeValidationPathExercisesTwoSetsEach"]),
    ("Onboarding: camera primer before the system prompt", ["testCameraPrimer", "testOnboardingAllNo"]),
    ("Onboarding: optional first name, used only in praise", ["testPersonalise", "testNameEquipmentVoiceAndPlan", "testNameIsFirstWordOnlyAndOptional", "testPraiseUsesTheNameAndCorrectionsNever"]),
    ("Settings: equipment can change later", ["testNameEquipmentVoiceAndPlan"]),
    ("Onboarding: equipment hides what they can't do", ["testNameEquipmentVoiceAndPlan", "testNoEquipmentHidesBarExercises", "testEquipmentHidesWhatTheyCantDo"]),
    ("Onboarding: set up your phone, live check turns green (or skip)", ["testCameraPrimer", "testOnboardingAllNo", "testNameEquipmentVoiceAndPlan"]),
    ("Onboarding: voice primer (optional; permissions only if turned on)", ["testCameraPrimer", "testNameEquipmentVoiceAndPlan"]),
    ("Onboarding: plan reveal, 3 exercises and about N minutes", ["testCameraPrimer", "testNameEquipmentVoiceAndPlan", "testFirstSessionEstimateIsAboutTwelveMinutes"]),
    ("Today: first run (first session, Start, streak to begin)", ["testTodayFirstRun", "testTodayStartOpensWorkout"]),
    ("Today: with history (streak, last highlight)", ["testTodayWithHistory", "testStreakFollowsTheirRhythm"]),
    ("Today: done for today", ["testTodayDone"]),
    ("Guided first session: Up next with rest, Start now, Stop for today", ["testUpNext", "testUpNextStopAndStart"]),
    ("First-session reveal: baseline, best clean streak, fault to work on", ["testReveal", "testRevealDone", "testRevealIsBuiltFromMeasuredFactsOnly", "testNoFaultsMeansNoFocusAndNoSetsMeansNoReveal"]),
    ("Settings: voice coaching, voice commands, haptics persist and reach the workout", ["testSettingsTogglesPersistAndReachTheWorkout"]),
    ("Settings: health answers, What we store", ["testSettingsHealthAnswersAndWhatWeStore"]),
    ("Settings: delete all (confirm, cancel) → day one", ["testDeleteAllReturnsToDayOne", "testAllRecordsAndDeleteAll"]),
    ("Onboarding: questions, Continue disabled until all answered", ["testOnboardingAllNo"]),
    ("Onboarding: advice after a yes", ["testOnboardingAdviceChangeAndAcknowledge", "testCompletenessNeedsEveryAnswerAndAcknowledgement"]),
    ("List: no history", ["testExerciseListFirstRun"]),
    ("List: with history (last, today's plan, ready for harder)", ["testExerciseListWithHistory", "testSeededHistoryGivesEveryExerciseAPlanFromItsLastSession", "testGraduatesToTheHarderVariation"]),
    ("List: progress button", ["testListCategoryProgressAndHealthAnswers"]),
    ("List: health-answers sheet", ["testListCategoryProgressAndHealthAnswers"]),
    ("Workout: starting → setup", ["testRowOpensWorkoutAndCloseReturns"]),
    ("Workout: camera denied (Open Settings)", ["testCameraDeniedOpensSettings"]),
    ("Workout: camera failed (Try again)", ["testCameraFailedRetries"]),
    ("Workout setup: body parts hidden / cut off", ["testWorkoutSetup", "testHiddenFeetAndCutOff"]),
    ("Workout setup: no person", ["testNoPerson"]),
    ("Workout setup: wrong view", ["testWrongCameraAngle"]),
    ("Workout setup: too far", ["testTooFar"]),
    ("Workout setup: Hold still… then ready", ["testMonitorNeedsAStableSecond", "testSideViewSquatIsReady"]),
    ("Workout setup: target stepper", ["testTargetStepper"]),
    ("Workout: live reps", ["testWorkoutLiveClean", "testEndSet"]),
    ("Workout: live hold", ["testWorkoutHold", "testPlankHoldIsTimedAndSagIsFlagged"]),
    ("Workout: cue banner (warning) and faulty segment", ["testWorkoutLiveFault", "testPicksTheMostSevereCue"]),
    ("Workout: critical cue interrupts", ["testSafetyCuesBypassTheGap"]),
    ("Workout: praise cue", ["testPraisesCleanStreaks"]),
    ("Workout: tracking lost", ["testWorkoutTrackingLost", "testStaysSilentAndReportsWhenTrackingIsLost"]),
    ("Workout: countdown 3 left, 2 left, last one", ["testCountsDownToTheTargetThenAsksForBonus", "testSmallTargetsStillCountDown"]),
    ("Workout: target hit and bonus counter", ["testBonusReps", "testCleanBonusRepsCountAndTheSetEndsFiveSecondsLater"]),
    ("Workout: clean-streak flame", ["testBonusReps", "testStreakResetsOnAFaultAndKeepsTheBest"]),
    ("Workout: never ends early, breather, idle end", ["testNeverEndsBeforeTheTargetWhileWorking", "testNoPromptsOrAutoEndBeforeTheFirstRep"]),
    ("Workout: record-mode script line", ["testStandardRepScriptBracketsFaultsWithCleanReps", "testRepLabelsFollowTheScript"]),
    ("Workout: voice-command notice (permission refused)", ["testVoiceToggleWithoutPermission"]),
    ("Workout: latency HUD on and off", ["testWorkoutToggles"]),
    ("Workout: ghost coach intro, once per exercise, tap to skip", ["testGhostIntro", "testGhostIntroPlaysOnce", "testShowFormInSetupAndSkip"]),
    ("Workout: ghost inset during a set, closes on the next rep or after one pass (holds)", ["testShowFormDuringSetClosesOnNextRep", "testShowFormDuringHoldClosesAfterOnePass"]),
    ("Workout: ghost stills with Reduce Motion", ["testEveryReferenceIsACleanFullRep"]),
    ("Review: template text", ["testReview", "testSetSummaryAndTemplateFeedback"]),
    ("Review: best clean streak and bonus", ["testReviewWithBonus", "testSummaryRecordAndPromptCarryStreakAndBonus"]),
    ("Review: progress headline", ["testReview", "testDeeperThanLastSession"]),
    ("Review: pain chips, ease-off and stop (no next set after pain)", ["testReviewDiscomfort", "testReviewPainStopsAndFinish", "testScreeningAndPainCheckIn"]),
    ("Review: rest countdown with +15 s", ["testRest", "testReviewGoodRestAndNextSet", "testAddingTimeRearmsTheMarks"]),
    ("Review: plan line and next set", ["testReviewGoodRestAndNextSet", "testCleanSessionAddsARep"]),
    ("History: empty", ["testProgressEmpty"]),
    ("History: many sessions, selected point", ["testProgressWithHistory", "testListCategoryProgressAndHealthAnswers"]),
    ("History: one point per day, discomfort marker", ["testOnePointPerDayOldestFirst", "testHeadlines"]),
]

BEHAVIOURS = [
    ("Rep counting", ["testCountsFullReps", "testCleanSquatsAreCountedWithoutFaults", "testBouncingAtTheBottomIsOneRep", "testDoesNotCountUntilStartPositionSeen", "testTooFastRepsAreRejected"]),
    ("Partial reps", ["testShallowRepIsReportedAsPartial", "testShallowSquatsArePartialNotCounted"]),
    ("Holds", ["testHoldEndsAfterGraceAndReportsDuration", "testPlankHoldIsTimedAndSagIsFlagged"]),
    ("Faults (debounced, measured values)", ["testForwardLeanIsFlaggedOnEveryRepWithMeasuredValues", "testBriefSpikeShorterThanMinDurationIsIgnored", "testPushUpHipSag"]),
    ("Tracking lost, silence", ["testStaysSilentAndReportsWhenTrackingIsLost", "testLowConfidenceMeansMissing"]),
    ("Setup check", ["testHiddenFeetAndCutOff", "testWrongCameraAngle", "testTooFar", "testNoPerson", "testEveryExercisePassesSetup"]),
    ("Cue policy (one per rep, no nagging, safety first)", ["testAtMostOneCorrectionPerRep", "testDoesNotNag", "testSafetyCuesBypassTheGap"]),
    ("SafetyGuard screening and pain check-in", ["testScreeningAndPainCheckIn", "testCompletenessNeedsEveryAnswerAndAcknowledgement"]),
    ("Progression", ["testFirstPlan", "testCleanSessionAddsARep", "testDiscomfortHoldsAndPainBacksOff", "testGraduatesToTheHarderVariation", "testHoldsAddFiveSeconds"]),
    ("Set target, countdown, bonus, streak", ["testCountsDownToTheTargetThenAsksForBonus", "testCleanBonusRepsCountAndTheSetEndsFiveSecondsLater", "testStreakResetsOnAFaultAndKeepsTheBest", "testTargetIsClamped"]),
    ("History and progress", ["testSaveLoadAndReplaceById", "testDeeperThanLastSession", "testOnePointPerDayOldestFirst", "testHeadlines"]),
    ("Old history and trace JSON still decode", ["testOldHistoryRecordDecodes", "testOldTraceDecodes", "testOldRecordsWithoutStreaksStillDecode", "testOldTracesWithoutScriptStillDecode"]),
    ("Eval gate", ["testGateNeverPassesWithoutData", "testUntestedFaultsFailTheGate", "testPhantomRepFailsTheGate", "testShortSetFailsTheCountGate"]),
    ("Coach prompt: facts only", ["testPromptOnlyContainsMeasuredFaults", "testPromptCarriesProgressFacts", "testPromptCarriesTheTarget", "testSummaryRecordAndPromptCarryStreakAndBonus"]),
    ("Echo guard", ["testEverythingIsIgnoredWhileTheCoachSpeaks", "testLateTranscriptOfACueIsRejected", "testImmediateAnswerAfterTheReviewQuestionIsAccepted"]),
    ("Engine per-frame budget (2 ms)", ["testEngineIsFastEnoughForTheFrameBudget"]),
    ("FORM_REFERENCE: two watch points for every exercise", ["testEveryExerciseHasTwoWatchPoints"]),
    ("FORM_REFERENCE: downward dog never asks for heels down; bent knees aren't a fault", ["testDownwardDogNoLongerAsksForHeelsDown"]),
    ("FORM_REFERENCE: forward fold cue is about the hinge", ["testForwardFoldCueIsAboutTheHinge"]),
    ("Tree: foot on the knee (new fault, draft until validated)", ["testFootOnTheKneeIsFlagged", "testFootOnTheThighOrCalfIsFine", "testCrossVerticalGapMeasuresTheLiftedFootAgainstTheOtherKnee"]),
    ("Progression: pain after a zero-rep set still eases off", ["testPainAfterAZeroRepSetBacksOff"]),
    ("Spec public initializer keeps watch points and equipment", ["testPublicInitKeepsWatchPointsAndEquipment"]),
    ("Ghost references: a clean full rep, every core exercise", ["testEveryReferenceIsACleanFullRep", "testLoopsAndPicksFrames", "testBottomStillSkipsFramesWithMissingJoints"]),
    ("Coach video hook: ≤ 500 KB and passed eval", ["testCoachVideoNeedsEvalAndSize"]),
    ("Rest timer lines", ["testSuggestedRestAdaptsToTheSet", "testNeverSays30AfterJumpingPast10", "testShortRestSkipsThe30SecondMark"]),
]

# Which UI tests render each app file's strings (screenshot + audit), for the strings table.
FILE_TESTS = {
    "OnboardingView.swift": ["testOnboarding", "testOnboardingAdviceChangeAndAcknowledge"],
    "ExercisePickerView.swift": ["testExerciseListFirstRun", "testExerciseListWithHistory"],
    "HistoryView.swift": ["testProgressWithHistory", "testProgressEmpty"],
    "WorkoutView.swift": ["testWorkoutSetup", "testWorkoutLiveClean", "testReview", "testRest", "testCameraDeniedOpensSettings", "testCameraFailedRetries"],
    "WorkoutModel.swift": ["testLiveLinesNeverEndTheSet", "testReviewLinesNeverAnswerForThePerson", "testNoMedicalWordsInCoachLines"],
    "LatencyHUD.swift": ["testWorkoutToggles"],
    "PhoneSetupView.swift": ["testCameraPrimer"],
    "OnboardingStep.swift": ["testPersonalise", "testCameraPrimer", "testOnboardingBack"],
    "SettingsView.swift": ["testSettingsTogglesPersistAndReachTheWorkout", "testSettingsHealthAnswersAndWhatWeStore", "testDeleteAllReturnsToDayOne"],
    "SessionViews.swift": ["testUpNext", "testReveal"],
    "TodayView.swift": ["testTodayFirstRun", "testTodayWithHistory", "testTodayDone"],
    "GhostCoachView.swift": ["testGhostIntro", "testShowFormDuringSetClosesOnNextRep"],
    # Shown only if the bundled library fails to load; this test proves it loads and validates.
    "DominionApp.swift": ["testBundledLibraryLoadsAndValidates"],
}


def status(tests):
    missing = [t for t in tests if t not in ALL]
    present = [t for t in tests if t in ALL]
    return (not missing and bool(present)), present, missing


def fmt(tests):
    return ", ".join(f"`{t}`" + (" (UI)" if t in UI else "") for t in tests)


def main():
    write = "--write" in sys.argv
    rows_total = rows_ok = 0
    out = ["# Test matrix", "",
           "Generated by `scripts/test-matrix.py` from the code. Every row names the tests that cover it; "
           "CI fails if any is missing. (UI) marks demo-mode UI tests; the rest are `swift test`.", ""]
    problems = []

    def table(title, header, rows):
        nonlocal rows_total, rows_ok
        out.extend([f"## {title}", "", f"| {header} | Covered by | Status |", "|---|---|---|"])
        for label, tests in rows:
            ok, present, missing = status(tests)
            rows_total += 1
            rows_ok += ok
            if not ok:
                problems.append(f"{title}: {label} (missing {missing or 'tests'})")
            out.append(f"| {label} | {fmt(present)}{' — missing ' + ', '.join(missing) if missing else ''} | {'✅' if ok else '❌'} |")
        out.append("")

    # 1. Interactive elements.
    ids = set()
    for f in APP.rglob("*.swift"):
        for m in re.finditer(r'\.accessibilityIdentifier\(\s*"((?:[^"\\]|\\.)*)"', f.read_text()):
            ids.add(m.group(1).split("\\(")[0])
        for m in re.finditer(r'accessibilityIdentifier\([^"\n]*\?\s*"(\w+)"\s*:\s*"(\w+)"\)', f.read_text()):
            ids.update([m.group(1), m.group(2)])
    screens = {"exerciseList", "onboarding", "historyView", "reviewSheet", "setupCard", "liveCounter",
               "cueBanner", "restCountdown", "cleanStreak", "latencyHUD", "targetStepper", "ghostCoach"}
    elements = []
    for i in sorted(ids):
        tests = sorted(n for n, body in UI.items() if f'"{i}' in body or f"'{i}" in body)
        kind = "view" if i in screens else "control"
        elements.append((f"`{i}` ({kind})", tests))
    table("Interactive elements and views", "Identifier", elements)

    # 2. Screens and states.
    table("Screens and states", "State", STATES)

    # 3. Voice.
    vc = (ENGINE / "Coaching" / "VoiceCommand.swift").read_text()
    phrases = re.findall(r'\("([a-z ]+)", \.(\w+)\)', vc)
    commands = sorted(set(c for _, c in phrases))
    voice = [(f'"{p}" → {c}', ["testEveryPhraseParses"]) for p, c in phrases]
    voice += [(f"{c} acts only in its moments", ["testEveryCommandInEveryMoment"]) for c in commands]
    voice += [("Spoken target (\"twelve reps\", digits, \"aim for\")", ["testParsesASpokenTarget"]),
              ("No fixed line can end a set, change the target or answer the check-in",
               ["testLiveLinesNeverEndTheSet", "testReviewLinesNeverAnswerForThePerson"]),
              ("\"next set\" never skips the check-in or a stop", ["testNextSetNeverSkipsTheCheckInOrAStop"])]
    table("Voice commands", "Phrase or rule", voice)

    # 4. Fixed strings shown or spoken by the app.
    strings = []
    pattern = re.compile(r'(?:Text|Label|Button|Toggle|LabeledContent|say|primaryButton|chip|stat|promise|row|ContentUnavailableView)\(\s*"((?:[^"\\]|\\.){3,})"')
    for f in sorted(APP.rglob("*.swift")):
        if "/Demo/" in str(f):
            continue
        for m in pattern.finditer(f.read_text()):
            s = m.group(1)
            if MEDICAL.search(s):
                problems.append(f"Medical word in {f.name}: {s}")
            strings.append((f"{f.name}: “{s[:70]}”", FILE_TESTS.get(f.name, [])))
    strings += [("Engine lines (spec cues, setup, script, set flow, rest, templates)",
                 ["testNoMedicalWordsInCoachLines", "testLiveLinesNeverEndTheSet", "testSpokenLinesComeOnceEach"])]
    table("Fixed strings", "String", strings)

    # 5. Engine behaviours.
    table("Engine behaviours", "Behaviour", BEHAVIOURS)

    pct = 100 * rows_ok / max(rows_total, 1)
    out.insert(4, f"**Coverage: {rows_ok}/{rows_total} rows ({pct:.0f}%). Tests: {len(UNIT)} unit, {len(UI)} UI.**\n")
    if write:
        (ROOT / "docs" / "TEST_MATRIX.md").write_text("\n".join(out) + "\n")
    print(f"{rows_ok}/{rows_total} rows covered ({pct:.0f}%); {len(UNIT)} unit tests, {len(UI)} UI tests")
    for p in problems:
        print("  ✗ " + p)
    return 0 if not problems else 1


if __name__ == "__main__":
    sys.exit(main())
