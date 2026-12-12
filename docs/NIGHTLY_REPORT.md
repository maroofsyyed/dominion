# Nightly report — 11–12 Dec 2026

Live log of the overnight run. Newest status first in each section. If this file stops mid-way,
the last "Now" line says exactly where work stopped.

## Phase D log (12 Dec)
| Step | State | Spend |
|---|---|---|
| 1 QA gate (`Tools/dominion-videocheck`, `ClipJudge`) | done, PR 30 (selftest on a synthetic clip passes) | $0 |
| AP1 hero sheets | done: option 1 chosen by maroof | $0.20 |
| AP2 bake-off, prompt-only route | Gemini: 3 half-squat drafts fail the gate, edit had no effect; Seedance rejects our athlete. Superseded by Route K; the prompt-tweak experiments were declined | $0.91 |
| AP2 Route K squat test | keyframes: start PASS (1 try), peak PASS (2 tries: knee 77°, torso 37°), forward-lean FLAGGED (3 tries, torso never past 40°). Correct clip PASSES the QA gate at 360p and 720p (1 rep, 0 faults, seam 0.002, 348 KB). Mistake clip not made. See clips/keyframes/squat/RESULTS.md. Key now read from the Keychain. 90 reference photos, all PD / CC0 / CC BY | $0.76 |
| Last step | Rotate the OpenRouter key (maroof) | — |

Phase D spend so far: **$1.88** (bake-off budget $5: $1.68 used, $3.32 left). Waiting for maroof's yes before the pilot.

## Morning hand-over (MASTER_BRIEF §6), 12 Dec 08:55

**On your phone now: main b991ac3, fully gated, installed 08:52** (the phone was locked, so it wasn't launched;
tap the icon). What's new since your preview test:
1. The whole day one: new icon, welcome with the ghost coach, optional name, goal/level/days/focus, equipment,
   safety, camera primer, phone setup with a live green check, voice primer, "3 exercises, about 10 minutes".
2. Today: one Start button runs a guided first session (3 exercises × 2 sets, "Up next" with rest between),
   then "Your baseline is set."
3. A form preview before each exercise: one clean rep by the ghost coach, two watch points, "Got it";
   "show me" replays it mid-set.
4. Settings: voice, voice commands, haptics, equipment, health answers, "What we store", "Delete all my data".
5. Haptics and sounds across rest, target and personal bests. Because you answered safety before personalise
   existed, the app walks you through day one once (your answers are pre-filled).

**Release gate (main b991ac3)**
| # | Item | Result |
|---|---|---|
| 1 | `swift test`; Linux CI | ✅ 169 passed; Linux green |
| 2 | Full local UI suite + audit, posted on the PR | ✅ 48/48 (47 in the full run, the 48th after fixing a test race); audit 0 unaccepted findings |
| 3 | TEST_MATRIX 100% + guard | ✅ 320/320 rows; 65 identifiers, 0 missing, 0 untested |
| 4 | Code review (high) since last install | ✅ 3 reviews, 11 findings + 13 bot threads, all fixed or answered |
| 5 | Live loop | ✅ nothing new per camera frame; engine 2 ms test passes |
| 6 | Strict concurrency | ✅ 0 warnings in the app target (ghost PR) |
| 7 | Privacy and copy greps | ✅ no network APIs, no video writes, no medical words |
| 8 | Screenshots vs "does it look odd?" | ✅ onboarding rebuilt on one layout (progress bar, 72 pt cards, one primary); lime only for primary + progress |
| 9 | Smoke run | ✅ covered by the UI suite end to end in demo mode; device console not checked (phone locked) |

**Merged tonight:** #11 demo mode · #14 set flow + every-button tests · #15 ghost coach · #27 day one complete
(carrying #23–#26, closed). Screenshots: `docs/nightly/form-preview.png`, `docs/nightly/icon-options.png`.

**The icon:** B, the D monogram with a squatting figure. It's the only option that says both "Dominion" and
"body" at a glance and still reads at 29 pt. Veto if you prefer A or C: it's one file.

**Spend:** $0 of $42. No OpenRouter calls. **Waiting on you:** only the icon veto. Phase D's first approval
point (≤ $2 hero sheets) comes after Phase B.

**Still open, and why**
- Phase B: `claude/form-research` (local) has watch points for all 28 exercises, the downward-dog and
  forward-fold cue fixes and the tree foot-on-knee fault (173 engine tests). It needs a rebase on main and
  its own gate. Remaining faults (bridge arch, head dropping, pull-up hang, wall-sit knees) not started.
- The form preview uses the ghost figure; real coach video waits for Phase D.
- Phases E and F not started. Dynamic Type, contrast and clipping on the workout screen are still reported
  rather than failing (roadmap 8).
- Rotate the OpenRouter key: it was pasted into the chat (never written anywhere).

**Hands-on test (about 15 minutes, phone propped side-on, 2.5 m away)**
1. Open Dominion. Good: the welcome shows the ghost figure squatting; "Your form coach. Out loud, in real time."
2. Type your first name, then pick Build strength → I train sometimes → 3 days → Full body. Good: one tap each, a lime progress bar fills.
3. Equipment: tap Pull-up bar, Continue. Answer the safety questions as before.
4. Phone setup: prop the phone, step back side-on. Good: the frame turns lime and says "Perfect. That's the spot." with a chime.
5. Voice primer: "Turn on voice commands", allow both prompts. Plan reveal: "3 exercises, about 10 minutes" → Let's go.
6. Today shows "Start your streak today". Tap Start. Good: a full-screen clean squat with "Chest up" and "Knees over toes", then Got it.
7. Squat 8. Good: "3 left, 2 left, Last one", chime, "Target hit. Bonus reps?". After 5 clean in a row you hear "Nice, <your name>. 5 clean reps in a row."
8. Mid-set say "show me". Good: a small figure appears and disappears on your next rep; the set doesn't pause.
9. Answer "Good", let the rest run. Good: a firm tap at 10 s left (phone in hand), the chime when rest ends.
10. Finish both squat sets. Good: "Up next: Push-up" with the ghost and a 60 s rest that starts it by itself.
11. After the third exercise. Good: "Your baseline is set." with your reps, best clean streak and the thing to work on.
12. Settings (gear on Today): All exercises now shows pull-ups (you have a bar). Turn Haptics off, start a set, and feel nothing on a rep.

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
