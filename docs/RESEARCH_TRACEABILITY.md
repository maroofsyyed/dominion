# Research traceability

Every recommendation in [Dominion: VLM form coach research and plan](https://claude.ai/artifact/85NrE8NQb1DowMpLQRjcD3)
mapped to where it lives. Update this table in the same PR that changes the answer.

Status: ✅ in code and tested · 🟡 partly in code · ⏳ planned (PR from [ROADMAP.md](ROADMAP.md))

## Architecture

| Recommendation | Status | Where |
| --- | --- | --- |
| Hybrid: pose model measures, rules judge, small LLM only talks | ✅ | `FormEngine` (judge), `CoachPrompt` (talk); docs/ARCHITECTURE.md |
| Pose tracking every frame, on device | ✅ | `App/Dominion/Pose/VisionPoseDetector.swift`, `Camera/CameraPipeline.swift` (30 fps, late frames dropped) |
| Smooth keypoints over time | ✅ | `Engine/OneEuroFilter.swift` (1€ filter), `GeometryTests` |
| Score confidence; stay silent when the camera angle is bad | ✅ | `MetricEvaluator` (min confidence), `FormEngine` tracking gate, `TrackingState`, test `testStaysSilentAndReportsWhenTrackingIsLost` |
| Exercise = small JSON spec: phases, angles, safe ranges, named faults | ✅ | `Spec/ExerciseSpec.swift`, `Resources/Exercises/*.json`, docs/EXERCISE_SPEC.md |
| Outputs rep counts, tempo and fault events with numbers | ✅ | `RepSummary` (duration, time to peak, extreme value), `FaultEvent` (value, threshold) |
| Coach model picks the one cue that matters, in plain words | ✅ | `CuePolicy` (live), `App/Dominion/Coach/SetReviewer.swift` (Foundation Models, 1.2 s budget inside the 1.5 s first-word target, template fallback) |
| Urgent safety cues use pre-written lines, instantly | ✅ | `FaultSpec.cue`, `Severity.critical` bypasses gaps in `CuePolicy`; e.g. `dip.json` `too-deep` |
| Model may phrase but not invent | ✅ | `CoachPrompt.instructions`, prompt lists measured faults only, test `testPromptOnlyContainsMeasuredFaults` |
| Adaptive, conversational coaching ("knee caves on rep 6 as you fatigue") | ✅ / ⏳ | `SetSummary.trend`, `FaultCount.firstRep`, FATIGUE line in `CoachPrompt`; voice Q&A Phase 2 |
| Teacher layer: frontier VLMs label clips and draft specs offline | ⏳ | Phase 2 pipeline; specs are JSON and `PoseTrace` holds labels so drafts slot straight in |
| VLM in the live loop only every few seconds (exercise ID, equipment) | ⏳ | Phase 2; never per frame (CLAUDE.md rule) |
| Optional opt-in deep review after the workout (keypoints only) | ⏳ | Phase 2 |
| Use vendor runtimes (Core ML / Vision / LiteRT), not llama.cpp | ✅ | Apple Vision + Foundation Models chosen; docs/ARCHITECTURE.md "Platform choices" |

## MVP scope

| Recommendation | Status | Where |
| --- | --- | --- |
| iPhone first | ✅ | `App/` (XcodeGen, SwiftUI) |
| ~25 exercises: squat, push-up, lunge, plank, glute bridge, pull-up, dip, pike push-up, hollow hold, ~15 yoga | ✅ (draft) | 28 specs; all `draft` until tuned |
| Live rep counting, tempo, 3–5 named faults, skeleton overlay | ✅ | Engine + `App/Dominion/UI/SkeletonOverlay.swift` (faulty segments coloured) |
| One cue per rep at most | ✅ | `CuePolicy` per-rep rule, test `testAtMostOneCorrectionPerRep` |
| Short spoken summary after each set | ✅ | `SetReviewer` + `SpeechCoach`; sets end hands-free ("Set done.") after a finished hold, on "done", or as `SetFlow` decides, so nobody walks to the phone |
| Form cues and watch points grounded in coaching sources (docs/FORM_REFERENCE.md) | 🟡 | Every spec carries FORM_REFERENCE's two `watchPoints` (`FormReferenceTests`); downward dog no longer asks for heels down and bent knees aren't a fault; forward fold cue "Soften your knees and hinge from your hips"; new measurable fault `tree` `foot-on-knee` via the new `crossVerticalGap` metric (draft until validated on recordings). Remaining priority gaps (bridge arch, head dropping, pull-up hang, wall-sit knees) next |
| Show the clean rep before and during a set (FormCoach's "critique against a reference", made visual) | ✅ | `FormEngine/Ghost/GhostReference.swift` + `Resources/Ghost/*.json`: one clean reference rep (keypoints) for squat, push-up, lunge, plank and glute bridge, generated synthetically for now and replaced by recorded clean reps; `GhostReferenceTests` requires each to replay through `FormEngine` with zero faults and one full rep. `App/Dominion/UI/GhostCoachView.swift` draws a stylised figure with the judged joints in lime; one full-screen loop at an exercise's first set, on demand by voice ("show me", "show form", "how do I do this"; `VoiceAction.showForm`) or the figure button, 60 % inset during a set that closes on the next rep; stills with Reduce Motion. `CoachVideoReference`: hook for real coach video (HEVC, ≤ 500 KB, must pass eval); no AI-generated people |
| Sets run against a target, like a coach counting you in (Tempo's rep tracking, made audible) | ✅ | `Coaching/SetFlow.swift` (`SetFlowTests`): target pre-filled from `Progression`, −/+ on the setup card and between sets, or said ("twelve reps", `RepTarget`); never ends before the target while working ("Take a breath. N to go." after 8 s, ends after 30 s idle); "3 left, 2 left, Last one"; chime + "Target hit. Bonus reps?"; clean bonus reps count as +1, +2 (`Theme.bonus`) and the set ends 5 s after the last; `CleanStreak` flame resets on a fault. BEST CLEAN STREAK and BONUS go to the review, `CoachPrompt` and history (`SetRecord`, `SessionPoint`). Sounds and haptics: `App/Dominion/Coach/Feedback.swift` |
| Whole body always visible to the person and the coach | ✅ | Aspect-fit preview and overlay (`CameraPreview`, `OverlayGeometry`) |
| Progression advice across sessions | ✅ | `History/SetRecord`, `HistoryStore` (Documents/History, numbers only), `SessionProgress` compares each set with the last session (range, reps, clean rate, hold); shown on the review sheet and passed to the coach as PROGRESS facts it may phrase but not invent (test `testPromptCarriesProgressFacts`); `SessionHistory` + `App/Dominion/UI/HistoryView.swift` chart range of motion and best set per session. `Coaching/Progression.swift` plans today's sets from history (double progression: +1 rep after clean sets, hold on slipping form or discomfort, back off after pain, graduate to the spec's `harder` variation at 15 clean reps); shown on the exercise list and workout, spoken at set start, TARGET fact to the coach. Multi-exercise programs: Phase 2 |
| Camera setup check before every set ("I can't see your feet") | ✅ | `Setup/SetupCheck.swift`, `SetupMonitor`; app `setup` stage with spoken fixes before every set |
| Prescribed camera angle per exercise, checked | ✅ | `cameraView` in every spec, `SetupCheck.detectView`, test `testWrongCameraAngle` |
| Coverage of non-standing positions | ✅ | Lying/supine/prone specs: plank, glute bridge, hollow hold, cobra, bridge pose, boat |
| No video leaves the phone; only angles and events saved | ✅ | No networking in the package; `PoseTrace` stores keypoints only; CLAUDE.md rule |
| Not in MVP: physio claims, "any exercise", barbells, multi-person, wearables | ✅ | Consumer copy only; `CoachPrompt` forbids diagnosis |
| Coaching quality you can feel in the first session (design never traded away): every screen checked | ✅ | Debug-only demo mode drives the real `WorkoutModel` and `FormEngine` from synthetic poses (`PoseSource` seam; `App/Dominion/Demo/DemoMode.swift`; `FormEngine/Demo/` shared with tests, `DemoTests`); `App/DominionUITests` launches every state, keeps a screenshot and runs `performAccessibilityAudit()`; `scripts/check-release-clean.sh` proves Release ships no demo code (CI) |

## Risks and mitigations

| Risk mitigation | Status | Where |
| --- | --- | --- |
| Cues only from measured fault events | ✅ | `CuePolicy` takes `FormEvent`s only |
| Test every exercise spec against labelled reps | ✅ | `Eval/FormEval.swift`, `Eval/EvalSuite.swift` (per-exercise precision/recall and rep-count accuracy across recordings), `swift run dominion-eval <folder> --precision P --recall R --require squat,push-up` exits non-zero below target, when nothing was scored, or when a required exercise has no recordings. Exercises without recordings are not yet tested: that is the PR 5/6 data work |
| First step: record 200 reps of squats and push-ups, label, measure | 🟡 | Record mode in the app (`CaptureScript`, `TraceRecorder`, `CameraPipeline.resetEngine(recording:)`): the app speaks a script, so recordings arrive labelled when the engine's rep count matches the script (and holds run the full script); otherwise they're saved unlabelled and scored as rep-count misses; traces land in Files → Dominion → Traces. Recording the 200 reps is on maroof (CHECKLIST.md) |
| 2D camera limits: prescribe angle, setup check, "can't judge from here" | ✅ | `SetupCheck`, tracking gate; 3D pose evaluation noted in ARCHITECTURE |
| Pre-workout screening questions | ✅ | `SafetyGuard.screeningQuestions`, `ScreeningRecord`; `App/Dominion/UI/OnboardingView.swift` asks on first launch, the app is gated until answered, and a yes needs the advice acknowledged; answers editable from the exercise list, stored on the phone only |
| Pain check-ins that stop the session | ✅ | `SafetyGuard.checkIn`; review sheet asks (and says) "How did that feel?" after every set and blocks "Next set" on pain; the review voice never talks over the answer |
| No injury or disease language; physio only via B2B with clinicians | ✅ | CLAUDE.md rule, `CoachPrompt.instructions`, README scope |
| Hands-free voice commands, on-device recognition only (Gemini Live builds' best feature, without the cloud) | ✅ | `Coaching/VoiceCommand.swift` (parser, tests), `App/Dominion/Coach/VoiceCommandListener.swift` (`requiresOnDeviceRecognition`; `Coaching/EchoGuard.swift` ignores words heard while the coach speaks, and after a line only words that all come from what it just said (transcripts arrive late) plus a 0.15 s tail, so an immediate "Good" after "How did that feel?" still counts (`EchoGuardTests`); restarts after a route change or interruption), `SpokenLinesTests` (no fixed live line can end a set, no review line can answer the pain check-in), opt-in mic button; commands act only where they fit the stage |
| Rest between sets, spoken and hands-free, adapted to the set | ✅ | `Coaching/RestTimer.swift` (60 s reps / 45 s holds, +30 s when reps slowed or discomfort reported); app starts the next set by itself |
| Heat and battery: LLM only between sets, capped tokens, 30 fps | ✅ | 30 fps capture; Vision paused on the review sheet (`CameraPipeline.setDetecting`); one short LLM call per set |
| Older phones: cloud model for text only (angles up, never video) | ⏳ | Phase 2 fallback |
| Liability: clear terms, insurance | ⏳ | Before TestFlight beta (business task, CHECKLIST.md) |

## Competitor features adopted

See the table in docs/ARCHITECTURE.md ("Best of each competitor").

## Later

| Recommendation | Status | Where |
| --- | --- | --- |
| Android: MediaPipe Pose Landmarker / RTMPose + LiteRT-LM (Gemma 4 E2B) | ⏳ | Phase 3; engine is pure logic and ports directly |
| B2B clinical channel, validation study before any clinical claim | ⏳ | Phase 3 |
| Hugging Face (pose checkpoints, Fit3D/FitAQA), Roboflow (labelling) | ⏳ | Scripted capture replaces hand labelling for the first 200 reps; Roboflow/VLM labelling returns for unscripted, borderline reps (PR 6, Phase 2 teacher pipeline) |
