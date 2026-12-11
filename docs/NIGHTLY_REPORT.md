# Nightly report — 11–12 Dec 2026

Live log of the overnight run. Newest status first in each section. If this file stops mid-way,
the last "Now" line says exactly where work stopped.

**Now (00:50):** PR 14 (set flow) open, macOS CI queued. Phases 2–3 on `claude/test-coverage`: identifiers, guard, matrix done; 12 interaction UI tests running locally.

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

## Open issues
- The UI test runner sometimes aborts before any test runs (XCTest stall handler under memory pressure,
  8 GB Mac). Not a code fault: retried after `simctl shutdown all`, passes.
