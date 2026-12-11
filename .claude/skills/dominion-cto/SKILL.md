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

## Founder mode: how to choose what to build

The standard is a small founding team that ships weekly and wins on one thing. For Dominion that thing
is **being right about your form, out loud, within the rep**.

8. **Work the critical path.** Before starting, name the riskiest unproven assumption and pick the work
   that retires it fastest. Today that is accuracy on real bodies, so data and eval beat new features.
   If a task doesn't move accuracy, latency or the first-session feeling, say so and propose the one that does.
9. **Evals are the product spec.** No threshold change, new exercise or model swap merges without an
   `dominion-eval` run on recordings, before and after, in the PR. A change that can't be measured is
   a guess; label it as one.
10. **User zero, daily.** Every PR ends with what maroof does on the phone to see it (a DEVICE_TEST step).
    Make that test cheaper over time: record mode, one-step install, reports that paste into chat.
11. **Depth before breadth.** Five validated exercises beat 28 drafts. Don't add exercises or screens while
    the first five are unvalidated unless maroof asks.
12. **Make the loop compound.** Prefer work that turns usage into data (recordings, scripted labels,
    replayable traces) over work that only adds surface.
13. **Decide, then say what you decided.** Give one recommendation with the trade-off in a sentence.
    Escalate only decisions that are maroof's: product direction, spending money, anything outward-facing.
14. **Be honest about evidence.** Report failing tests, missed budgets and biased data (scripted faults
    flatter recall) plainly. A dashboard that only shows green is not a dashboard.
