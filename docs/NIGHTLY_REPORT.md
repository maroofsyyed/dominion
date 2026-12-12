# Nightly report — 11–12 Dec 2026

Live log of the overnight run. Newest status first in each section. If this file stops mid-way,
the last "Now" line says exactly where work stopped.

## Morning hand-over (MASTER_BRIEF §6)

**On your phone now:** main e709336 (gated, installed 05:38; the phone was locked so it wasn't launched).
1. Set flow: target −/+ or "twelve reps", countdown, "Target hit. Bonus reps?", +1/+2 bonus, clean-streak flame.
2. Ghost coach: a form preview before each exercise (one clean rep, two watch points, "Got it"); "show me" replays it.
3. Review sheet: one action at a time (check-in, then Finish / Next set); rest on top; stats never truncate.
4. Every button is tested; voice "next set" can no longer skip the pain check-in; demo launches no longer touch your answers.
5. Coming next on the phone once the stack merges: the whole day one (icon, welcome, name, personalise,
   equipment, safety, camera primer, phone setup with a live check, voice primer, plan reveal, Today,
   Settings, the guided first session and its reveal).

**Spend:** $0 of $42 (no OpenRouter calls; Phase D hasn't started). **Waiting on you:** the icon (option B
recommended, below; veto if you like another). Nothing else needs a decision.

**Now (05:40, 12 Dec): following docs/MASTER_BRIEF.md, Phase A.** PR 15 (ghost coach) merged and installed
(e709336, 05:38; the phone was locked, so the launch and console check wait for the next install). The day-one
stack (PRs 23–27) is on its local gate run: the full UI suite (48 tests) on the top of the stack. Next: post
results, merge 23→27 in order, install, then Phase B (form research).

## PREVIEW build — preview, not fully gated
Requested at 00:30 so you can feel the set flow tonight. **This is a preview, not fully gated.** The final
gated build replaces it before morning.

- **Installed 01:30 on Maroof's iPhone 12** from 31b6e0c (+ the uncommitted history chart-tap change),
  Release build signed with team PW25TQ7TK4 via `scripts/run-on-device.sh`. Console attached for 25 s from
  launch: no errors, warnings or crashes printed. maroof confirmed on the phone at 01:40: it opens
  to the exercise list.
- What it is: `claude/test-coverage` at the time of install = main (PR 11) + set flow (PR 14, not yet
  merged: its macOS CI job twice got no GitHub runner and was cancelled) + coverage work + fixes from
  the code review and CodeAnt (below). You asked for "main, plus the set flow if merged"; main alone has
  no set flow to feel, so the preview carries it, clearly labelled.
- Passing before install: `swift test` (149), the set-flow and review UI tests with audits, the review fixes.
- Not yet done for it: the full UI suite after the last fixes, strict-concurrency build, design sweep.

**5-step test (about 5 minutes, phone propped side-on, 2.5 m away):**
1. **Target picker.** Open Bodyweight squat. On the setup card tap − until it says **5 reps** (or say
   "five reps" with the mic on). Good: the number changes instantly, the top line says "aim 5".
2. **Countdown.** Squat. Good: it counts "1", then **"3 left", "2 left", "Last one"**, then a chime and
   **"Target hit. Bonus reps?"** with a success buzz if the phone is in reach.
3. **Bonus reps.** Do 2 more clean squats. Good: the counter turns violet and shows **+1, +2**, label "bonus".
   Then stand still: the set ends about **5 s** after your last rep.
4. **Pause mid-set.** Next set, target 8. Do 3 reps and stand still. Good: after ~8 s **"Take a breath.
   5 to go."**; the set does **not** end. Do one more rep; the counting picks up. (Leaving it 30 s ends the set.)
5. **Clean-streak flame.** Do clean reps, then one with your chest dropping forward. Good: a lime flame
   "N clean in a row" grows with clean reps and **disappears the moment** the forward-lean cue fires; the
   review shows **best clean streak** and any **bonus**.

## Installs
| Time | Build | Gated? | What's new | Console |
|---|---|---|---|---|
| 05:38 | main e709336 | **Yes** | ghost coach: form preview before each exercise (two watch points, Got it), "show me" | phone locked: installed, not launched |
| 01:30 | 69e216e (preview) | **No: preview, not fully gated** | set flow | clean for 25 s; opens to the exercise list (maroof confirmed) |
| 02:28 | main 0c29bb2 | **Yes** | set flow + every-button tests + 12 review fixes; HUD off in Release | clean for 20 s from launch |

## Release gate (main 0c29bb2)
| # | Item | Result |
|---|---|---|
| 1 | `swift test`; Linux CI green; macOS gate local (GitHub has no macOS runners) | ✅ 149 pass; Linux green; local macOS gate posted on PR 14 |
| 2 | Full UI suite + audit locally; TEST_MATRIX 100% | ✅ 27/27 UI tests, audit 0 unaccepted findings; 207/207 rows |
| 3 | Code review (high) of everything since the last install | ✅ 6 findings + 6 CodeAnt, all fixed |
| 4 | Live loop: nothing new per frame beyond SetFlow.tick; engine 2 ms test | ✅ `testEngineIsFastEnoughForTheFrameBudget` passes; SetFlow kept out of observation |
| 5 | Strict concurrency: no new warnings in camera, audio, speech, Vision | ✅ 0 there. 6 capture-style warnings elsewhere (1 new in WorkoutModel voice setup): cleanup queued |
| 6 | Privacy: no network, no video written, keypoints and numbers only | ✅ grep clean |
| 7 | Copy: no medical words | ✅ `CopyTests` + matrix check on app strings; screening questions are SafetyGuard's own |
| 8 | Design: every state screenshotted and critiqued | ✅ set-flow states fixed (title, stats, chips, HUD); Dynamic Type / contrast / clipping still reported not failing (roadmap 8) |
| 9 | Smoke run: onboarding → list → set with countdown and bonus → review → rest → next set → finish → history | ✅ covered by the UI suite in pieces; device console clean |

## Setup
- `caffeinate -dimsu` running (pid 14880). `pmset`: **low power mode is ON** (`lowpowermode 1`),
  which slows builds and UI tests. Left on: it's a personal setting.
- Disk: 52 GB free. Mac: 8 GB RAM, so one heavy job at a time.

## Phase 1: unblock and merge
| Item | Status | Notes |
|---|---|---|
| PR 11 demo mode | ✅ merged (659f1f0) | CI green: Linux + macOS UI tests; all 4 review threads resolved. |
| | | Local: all 12 `DemoStateTests` pass with audits. Also fixed: "Some discomfort" chip was truncated to "Some disco…" (a safety answer: now reads in full, stacks when it can't fit). |
| | | Earlier: CI `build` failed on 3 audits (review, rest, history). Fixed for real: rest timer was below the fold and its caption hidden from VoiceOver (moved to the top, labels on the text); review sheet now pins one action at a time (check-in, then Finish / Next set); history charts were hidden from VoiceOver (now every point and bar reads its day and value, audio graph). Accepted only element-less findings (text behind a modal; Swift Charts axis labels), each with a reason. Latency HUD off in Release and screenshots. |
| Step 1 set flow | PR 14 open, CI running | https://github.com/maroofsyyed/dominion/pull/14 · New UI tests: `testTargetStepper`, `testBonusReps`, `testReviewWithBonus`. Design fixes from screenshots: workout title no longer hyphenates (controls on their own row); review stats never truncate (one row or a 2×2 grid). |

## Phases 2–3: coverage (`claude/test-coverage`)
- Every interactive element has an `accessibilityIdentifier` (25). `scripts/check-ui-ids.py` fails CI if a
  button, toggle, stepper, picker, link, menu or tap gesture has none, or if no UI test mentions it.
- `scripts/test-matrix.py` generates docs/TEST_MATRIX.md from the code (identifiers, the design-review
  inventory plus set-flow states, every voice phrase, every app string, engine behaviours) and fails CI if
  a row has no test, or if an app string has a medical word. **206/206 rows (100%).**
- New tests: `InteractionTests` (12 UI tests that tap every button and check the effect: onboarding answers,
  advice, change answers; category, progress, chart selection, Done, health answers; row → workout →
  close; record/mute/HUD toggles; voice with permission refused; End set; Good → rest → +15 s → Next set;
  discomfort; pain → stop, no next set → Finish; camera denied → Settings; camera failed → Try again).
  Unit: `VoiceCommandStageTests` (every command in every moment), `BackwardCompatibilityTests`, `CopyTests`.
- Behaviour fix found while testing: saying "next set" on the review skipped the pain check-in. The
  voice rules now live in FormEngine (`VoiceAction.resolve`) and "next set" waits for the answer.
- Design fixes: latency HUD on the scrim, Theme colours, no clipping.

## Release gate item 3: code review (high), b7ed7bc..HEAD
Six findings, all real, all fixed in 31b6e0c with tests where the engine owns the logic:
1. "aim for twenty five reps" set 20 then 5 (partial transcripts) → prefix-anchored numbers wait for the number to end.
2. Coach prompt TARGET used Progression's target after −/+ → uses the set's target.
3. First rep's frame paid for synthesising sounds → prepared when the workout opens.
4. Record mode could end early on the bonus window → recording sets run without SetFlow.
5. Targets over 50 diverged between counter, flow and history → one clamped target.
6. **Demo/UI-test launches overwrote the real screening answers** (a debug build on the phone could skip the
   safety advice) → demo mode has its own key.
CodeAnt on PR 14 (6 threads) also fixed: faulty rep past target showed "3 of 2"; "one hundred" read as 1;
late speech results after a restart; `-demoTarget` alone not activating demo; **"Target hit" could cut off a
critical cue**; >50 target (same as 5).

## Decision: one PR for step 1 and its tests
GitHub's macOS runners queued PR 14's job for 15 min and cancelled it twice. Each CI attempt costs up to
40 min, so `claude/set-flow` is fast-forwarded (no force-push) to include the coverage work and the review
fixes: PR 14 = set flow + every-button tests + matrix + fixes, gated by one CI run.

## Phase A status (MASTER_BRIEF)
| PR | What | State |
|---|---|---|
| 11 | Demo mode, UI tests, audit | merged |
| 14 | Set flow + every-button tests + matrix | merged |
| 15 | Ghost coach + form preview | merged (local gate 32/32; 5 review + 3 CodeAnt findings fixed, incl. a real lunge figure) |
| 23 | Day one: icon, launch, welcome, personalise, camera primer, Today | gate running |
| 24 | Settings | gate running (stacked) |
| 25 | Haptics and sound map | gate running (stacked) |
| 26 | First session + reveal | gate running (stacked) |
| 27 | Before the first workout: name, equipment, phone setup live check, voice primer, plan reveal | gate running (stacked) |

![Form preview](nightly/form-preview.png)

## Track 2: premium day one (each waits for the gate, in order)
| Step | Branch | State |
|---|---|---|
| 1 Ghost coach | `claude/ghost-coach` (4276599) | built, engine tests pass; gate pending |
| 2 Icon + launch | in `claude/day-one` | built |
| 3 Welcome → personalise → safety → camera primer → Today | `claude/day-one` (78e5d15) | built, 157 engine tests; gate pending |
| 4 Settings | `claude/settings` (f169a96) | built; gate pending |
| 5 Haptics and sound map | `claude/haptics-map` (1bea55f) | built; gate pending |
| 6 First session + reveal | — | not started |

### The icon: B, the D monogram
![Icon options](nightly/icon-options.png)
**Chosen: B.** It's the only one that says both "Dominion" and "body" at a glance, and it survives 29 pt
(the Settings size), where A reads as a play button and C's faded ghost poses disappear. Lime on
near-black matches the app. Veto in the morning if you prefer another; swapping is one file.

## Brief adoption notes
- The spec field is `watchPoints` with FORM_REFERENCE's wording for the five core exercises (Phase B 2 started
  early; the other 23 exercises follow in Phase B).
- OpenRouter: nothing generated, nothing spent ($0 of $42 caps). Phase D's first approval point comes after B and C.
- The OpenRouter key was pasted into the chat; it's never been written anywhere. Rotate it when convenient.

## Open issues
- The UI test runner sometimes aborts before any test runs (XCTest stall handler under memory pressure,
  8 GB Mac). Not a code fault: retried after `simctl shutdown all`, passes.
