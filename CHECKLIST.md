# Builder checklist (maroof)

Work top to bottom. Tick items as you go.

## Setup (once)
- [ ] Xcode 16 or newer installed, opened once, command line tools selected (`xcode-select -p`)
- [x] XcodeGen installed (done in ~/.local/xcodegen; `brew install xcodegen` also works)
- [ ] iPhone 13 or newer, Developer Mode on (Settings → Privacy & Security → Developer Mode)
- [ ] Apple ID added in Xcode → Settings → Accounts (free account is fine for your own phone)

## PR 1: Foundation
- [ ] Review the PR: docs/ARCHITECTURE.md (latency budgets, competitor picks), docs/ROADMAP.md
- [ ] `cd Packages/FormEngine && swift test` passes
- [ ] Merge

## PR 3: App, first device test
- [ ] Plug in the iPhone and run `scripts/run-on-device.sh` (builds, signs, installs, launches)
- [ ] Walk through docs/DEVICE_TEST.md and fill in its results table
- [ ] Skeleton follows you smoothly; latency HUD p95 within budget
- [ ] Merge

## Data (starts with PR 5)
- [ ] Record 200 reps of squats and push-ups (good and deliberately bad), side-on, good light
- [ ] Label faults with a coach (or yourself, using the spec definitions)
- [ ] Run the eval report; agree targets before tuning

## Product decisions waiting on you
- [ ] Confirm the hybrid architecture (pose + rules + on-device LLM) as the MVP direction
- [ ] Confirm the first 5 exercises to validate: squat, push-up, lunge, plank, glute bridge
- [ ] Coach voice and personality (calm expert by default)
