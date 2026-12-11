# Nightly report — 11–12 Dec 2026

Live log of the overnight run. Newest status first in each section. If this file stops mid-way,
the last "Now" line says exactly where work stopped.

**Now (23:55):** Phase 1. PR 11 merged. Step 1 (set flow) under final UI checks before its PR.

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
| Step 1 set flow | local UI tests pass | New UI tests: `testTargetStepper`, `testBonusReps`, `testReviewWithBonus`. Design fixes from screenshots: workout title no longer hyphenates (controls on their own row); review stats never truncate (one row or a 2×2 grid). |

## Open issues
- The UI test runner sometimes aborts before any test runs (XCTest stall handler under memory pressure,
  8 GB Mac). Not a code fault: retried after `simctl shutdown all`, passes.
