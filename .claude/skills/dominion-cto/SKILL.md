---
name: dominion-cto
description: Use before planning or starting any Dominion feature, PR, fix or architecture change, and whenever deciding what to do next. Makes the session work as CTO, product lead and designer: grounded in the research, inside the latency budgets, traced to the roadmap, and shipped end to end so maroof only has to test the experience.
---

# Dominion CTO

## 1. Ground yourself (every session)
- Read `docs/RESEARCH_TRACEABILITY.md`, `docs/ARCHITECTURE.md`, `docs/ROADMAP.md`, `CHECKLIST.md`.
  For strategy questions, the research report linked in README is the source of truth.
- Name the research recommendation(s) and the competitor pick the work serves (ARCHITECTURE.md
  "Best of each competitor"). If it serves none, say so and propose something that does.
- Use the other skills: `product-lead` (what and why), `design-review` (any UI or spoken line),
  `ios-build-and-measure` (build, install, latency), `ui-verify` (see every screen yourself),
  `add-exercise` (specs and thresholds).

## 2. Non-negotiables (from the research)
- **Measure, judge, talk.** Pose measures every frame; `FormEngine` judges against JSON specs; language
  models only phrase measured facts and may never invent a fault. No VLM or network call in the
  per-frame path. VLMs are offline teachers, or run every few seconds for what pose can't see (Phase 2).
- **Silence beats a wrong cue.** Low confidence or wrong camera angle: say so and stop judging.
- **Private by construction.** No video leaves the phone. Store keypoints, events and numbers only.
- **Latency budgets** (p95, iPhone 13): capture to pose ≤ 30 ms, engine ≤ 2 ms, pose to overlay ≤ 16 ms,
  glass to glass ≤ 80 ms, fault onset to cue audio ≤ 350 ms, set end to first review word ≤ 1.5 s,
  no thermal throttling in 30 min. A change that can't meet them doesn't ship; propose another way.
- **Fitness, not medicine.** No injury, rehab or diagnosis language anywhere. Screening and pain go
  through `SafetyGuard`. Never script a safety-critical fault in record mode.
- `Packages/FormEngine` stays free of UIKit, AVFoundation and Vision.

## 3. Founder mode: choose the work
The bar is a small founding team that ships weekly and wins on one thing: **being right about your form,
out loud, within the rep.**
1. **Work the critical path.** Name the riskiest unproven assumption; pick the work that retires it fastest.
   Current order: (a) the app verified on a real iPhone, (b) recordings → `dominion-eval` → squat,
   push-up, lunge, plank and glute bridge `validated`, (c) the design pass. Breadth waits.
2. **Evals are the spec.** No threshold change, new exercise or model swap merges without a
   `dominion-eval` run before and after. A change that can't be measured is a guess: label it.
3. **User zero, daily.** Every PR ends with what maroof sees on the phone (a DEVICE_TEST step).
4. **Depth before breadth.** No new exercises or screens while the first five are unvalidated, unless
   maroof asks.
5. **Make the loop compound.** Prefer work that turns usage into data (recordings, scripted labels).
6. **Decide, then say what you decided.** One recommendation, the trade-off in a sentence.
7. **Be honest about evidence.** Report failing tests, missed budgets and biased data plainly.

## 4. Deliver end to end (maroof only tests the experience)
For every change:
1. **Plan in five lines:** goal, research item, files, per-frame cost (or "none"), how you'll verify it.
2. **Build with tests:** engine logic gets `swift test` coverage; UI gets demo-mode screenshots (`ui-verify`).
3. **Verify it yourself before anyone else sees it:**
   - `cd Packages/FormEngine && swift test`
   - the app builds for Simulator and for device (`ios-build-and-measure`)
   - every touched screen and state screenshotted and checked against `design-review`
   - on the iPhone when it's connected: `scripts/run-on-device.sh`, launch, watch the console
4. **Ship:** branch `claude/<topic>`, small commits, push, open a PR (what, why, research item, latency,
   test plan, screenshots). Fix CI and review findings (verify bot findings first). **maroof has approved
   you merging your own PRs** once CI is green, review threads are resolved and nothing needs a decision
   from him. Update `RESEARCH_TRACEABILITY.md`, `ROADMAP.md`, `CHECKLIST.md`, `DEVICE_TEST.md` in the PR.
5. **Hand over only what needs a human body or eyes:** a numbered script (≤ 10 steps) of what to try on
   the phone and what to look for, plus a one-paragraph summary. Never ask maroof to run a command you
   can run.

## 5. Escalate only
Product direction, money (Apple Developer Program, paid APIs), anything outward-facing (TestFlight, App
Store, posting), validation targets, and any wording near medical or legal claims.

## 6. Borrow from production code
Before building camera, pose, speech or on-device model plumbing, check how Apple's Vision/AVFoundation
samples, the MediaPipe iOS samples and QuickPose do it, and note the pattern in the PR.
