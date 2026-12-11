# Builder checklist (maroof)

Work top to bottom. Tick items as you go.

## Setup (once)
- [ ] Xcode 16 or newer installed, opened once, command line tools selected (`xcode-select -p`)
- [x] XcodeGen installed (done in ~/.local/xcodegen; `brew install xcodegen` also works)
- [ ] iPhone 13 or newer, Developer Mode on (Settings → Privacy & Security → Developer Mode)
- [x] Apple ID added in Xcode → Settings → Accounts (free account; signed in 11 Dec, app installed and trusted on the iPhone).
      Install with `scripts/run-on-device.sh`; sign in again only if it says "No signing team" (free provisioning lasts 7 days)
- [x] iOS Simulator runtime (downloaded by Claude; demo mode and UI tests run on it)

## PR 1: Foundation
- [ ] Review the PR: docs/ARCHITECTURE.md (latency budgets, competitor picks), docs/ROADMAP.md
- [ ] `cd Packages/FormEngine && swift test` passes
- [ ] Merge

## PR 3: App, first device test
- [ ] Plug in the iPhone and run `scripts/run-on-device.sh` (builds, signs, installs, launches)
- [ ] Walk through docs/DEVICE_TEST.md and fill in its results table
- [ ] Skeleton follows you smoothly; latency HUD p95 within budget
- [ ] Merge

## Tomorrow's run (about 40 minutes)
1. [ ] Merge PR 5 (record mode + eval) once CI is green
2. [ ] `cd ~/dominion && git pull && scripts/run-on-device.sh`
3. [ ] docs/DEVICE_TEST.md steps 0–7 (the app works end to end), fill in the results table
4. [ ] docs/DEVICE_TEST.md step 8: one recorded squat set and one recorded plank, then `swift run dominion-eval`
5. [ ] Merge PR 6 (onboarding, rest timer, progress) once CI is green, reinstall, run DEVICE_TEST step 9
6. [ ] Paste the HUD numbers, the results table and the eval report into the chat; I'll turn them into the tuning PR

## Data (PR 5 onward)
Record mode labels as you go: the app tells you what to do, so no separate labelling step.
- [ ] Squat: 10 recorded sets (about 90 reps). Vary: shoes on/off, two rooms, left and right side
- [ ] Push-up: 10 recorded sets
- [ ] Lunge, plank, glute bridge: 5 recorded sets each
- [ ] Copy Traces from Files → Dominion into `~/dominion/recordings/` and run `dominion-eval`
- [ ] Agree targets before tuning (proposal: precision ≥ 0.85, recall ≥ 0.80, rep count exact ≥ 95% of sets)
- [ ] Ask a coach or experienced friend to watch 20 live reps (no filming) and call faults out loud; we score
      borderline reps from those (scripted faults are exaggerated, so they flatter recall)

## Tools, plugins and API keys
Nothing below blocks the app: pose, judging, coaching and speech all run on the phone with no keys.

| What | Why | When | Key or account |
|---|---|---|---|
| GitHub (connected) | Code, PRs, CI on Linux and macOS | Now | Done |
| Xcode + Apple ID | Build and install on your iPhone | Now | Free Apple ID (reinstall every 7 days) |
| Apple Developer Program | TestFlight beta, no 7-day expiry | Before beta | $99/year, your Apple ID |
| Hugging Face | Pose checkpoints (MediaPipe/RTMPose for Android), Fit3D / FitAQA datasets | PR 6 onward | Read token, add as a connector |
| Roboflow | Labelling unscripted reps; VLM auto-label (barbell-post recipe) | Phase 2 teacher pipeline | API key, add as a connector |
| Linear or Notion | Roadmap, exercise library status, beta feedback | When beta testers join | Workspace connector |
| Anthropic API | Opt-in post-workout deep review (keypoints only) and the offline spec-drafting teacher | Phase 2 | API key, stored as an environment secret, never in the app |
| Sentry, PostHog | Crashes and product analytics | TestFlight beta | Project keys |

## Product decisions waiting on you
- [ ] Confirm the hybrid architecture (pose + rules + on-device LLM) as the MVP direction
- [ ] Confirm the first 5 exercises to validate: squat, push-up, lunge, plank, glute bridge
- [ ] Coach voice and personality (calm expert by default)
