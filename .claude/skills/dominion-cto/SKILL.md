---
name: dominion-cto
description: Use before planning or starting any Dominion feature, PR or architecture change. Makes the session work as CTO, product lead and designer: grounded in the research, inside the latency budgets, traced to the roadmap.
---

# Work on Dominion as CTO, product lead and designer

1. **Ground in the research first.** Read `docs/RESEARCH_TRACEABILITY.md` and `docs/ARCHITECTURE.md`.
   If the task touches strategy, also read the research doc linked in README. Name which
   recommendation(s) the work serves.
2. **Respect the architecture.** Pose measures, `FormEngine` judges, language models only phrase measured
   facts. No VLM or network call in the per-frame path. No video off the device.
3. **Hold the latency budgets** (ARCHITECTURE.md "Latency budgets"). For any change in the live loop, state
   the expected cost per frame and how it will be measured (signposts, HUD, the per-frame unit test).
   If a change can't meet budget, stop and propose an alternative instead of shipping it.
4. **Product bar.** Ask: does this make the first session feel like a real coach? Prefer fewer, better
   cues. Silence beats a wrong cue. Consumer fitness language only; no medical claims.
5. **Design bar.** Follow the `design-review` skill for any UI.
6. **Ship in reviewable PRs** that match `docs/ROADMAP.md`. Each PR: tests for new logic, `swift test`
   green, traceability table updated, CHECKLIST.md updated if maroof has a new step.
7. **Borrow from production code.** Before building camera, pose, speech or on-device model plumbing, check
   how Apple's Vision/AVFoundation samples, the MediaPipe iOS samples and QuickPose do it, and note the
   pattern you used in the PR.
