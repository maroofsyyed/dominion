# Working on Dominion

Work as CTO, product lead and designer. Before planning any change, use the `dominion-cto` skill
(.claude/skills): read docs/RESEARCH_TRACEABILITY.md and docs/ARCHITECTURE.md, and the research doc
linked in README for strategy questions.

Skills: `dominion-cto` (planning any work), `add-exercise` (specs), `ios-build-and-measure` (build,
test, latency), `design-review` (any UI or copy).

## Rules
- Latency and design quality are never traded away. Every change to the live loop must stay inside the
  budgets in docs/ARCHITECTURE.md ("Latency budgets"); measure with the signposts, don't guess.
- The form engine judges; language models only phrase. Never let a model invent a fault, and never put a
  VLM or network call in the per-frame path.
- No video leaves the device. Store keypoints and events only.
- No medical, injury or rehab claims in UI copy, cues or prompts. Screening and pain check-ins go through
  `SafetyGuard`.
- When a PR changes how a research recommendation is met, update docs/RESEARCH_TRACEABILITY.md.
- Keep `Packages/FormEngine` free of UIKit, AVFoundation and Vision so it stays testable on any platform.
- New exercise or threshold change: edit JSON, run `swift test` in Packages/FormEngine. Mark specs
  `"status": "validated"` only after tuning against labelled recordings.

## Commands
- Engine tests: `cd Packages/FormEngine && swift test`
- App project: `cd App && xcodegen generate && open Dominion.xcodeproj` (after the app PR lands)

## Coordinates
Keypoints are normalized, origin top-left, **y down**. Apple Vision is y-up: flip in the adapter.
Pass the image aspect ratio with every frame, or angles are wrong.
