# Working on Dominion

Read before changing code. Product context: docs/ARCHITECTURE.md and the research doc linked in README.

## Rules
- Latency and design quality are never traded away. Every change to the live loop must stay inside the
  budgets in docs/ARCHITECTURE.md ("Latency budgets"); measure with the signposts, don't guess.
- The form engine judges; language models only phrase. Never let a model invent a fault, and never put a
  VLM or network call in the per-frame path.
- No video leaves the device. Store keypoints and events only.
- No medical, injury or rehab claims in UI copy, cues or prompts.
- Keep `Packages/FormEngine` free of UIKit, AVFoundation and Vision so it stays testable on any platform.
- New exercise or threshold change: edit JSON, run `swift test` in Packages/FormEngine. Mark specs
  `"status": "validated"` only after tuning against labelled recordings.

## Commands
- Engine tests: `cd Packages/FormEngine && swift test`
- App project: `cd App && xcodegen generate && open Dominion.xcodeproj` (after the app PR lands)

## Coordinates
Keypoints are normalized, origin top-left, **y down**. Apple Vision is y-up: flip in the adapter.
Pass the image aspect ratio with every frame, or angles are wrong.
