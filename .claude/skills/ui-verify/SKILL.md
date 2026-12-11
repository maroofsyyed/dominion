---
name: ui-verify
description: Use to see and check every Dominion screen and state yourself, without a camera or a person: debug-only demo mode, Simulator screenshots, accessibility audits and UI tests. Run it before handing any UI work to maroof, so he only tests what needs a real body, camera or ears.
---

# Verify the UI yourself

The Simulator has no camera, so the workout screen can't be reached normally. The app has (or must
get) a **debug-only demo mode** that drives the real `WorkoutModel` and real `FormEngine` from
synthetic poses. With it you can reach every state in `design-review`'s inventory and screenshot it.

## Demo mode contract (build it if missing; `#if DEBUG` only, never in Release)
Launch arguments (read through `UserDefaults`, so `-key value` works):

| Argument | Effect |
|---|---|
| `-demoResetOnboarding YES` | Clear screening answers: onboarding shows |
| `-demoSkipOnboarding YES` | Store a complete "all no" screening: straight to the list |
| `-demoHistory 14` | Seed 14 days of plausible history (separate demo store under Caches, never Documents/History) |
| `-demoWorkout squat` | Open that exercise with poses from a synthetic generator instead of the camera |
| `-demoScript clean\|faults\|lost\|hold` | Which motion to play: clean reps, reps with the spec's faults, tracking lost mid-set, a hold with a sag |
| `-demoStage setup\|live\|review\|rest\|history` | Jump to and freeze a state for a screenshot |

Implementation rules:
- A `PoseSource` seam: the camera pipeline is one source; `DemoPoseSource` emits `PoseFrame`s at 30 fps
  through the same `FormEngine` and the same `PipelineOutput` path, so the UI under test is the real UI.
- Synthetic geometry lives in FormEngine as pure Swift (move the test `Synthetic` generator into
  `Sources/FormEngine/Demo/`), so tests and the demo share it and FormEngine stays UIKit-free.
- The coach review falls back to the template in demo mode unless the on-device model is available.
- Nothing from demo mode may ship: wrap in `#if DEBUG`, and run `scripts/check-release-clean.sh` (builds
  Release and scans every binary for demo symbols; CI runs it too).

## Screenshot loop
```sh
APP=build/sim/Build/Products/Debug-iphonesimulator/Dominion.app
xcrun simctl boot "iPhone 16" 2>/dev/null || true
xcrun simctl install booted "$APP"
xcrun simctl terminate booted com.maroofsyyed.dominion 2>/dev/null || true
xcrun simctl launch booted com.maroofsyyed.dominion -demoSkipOnboarding YES -demoWorkout squat -demoScript faults -demoStage live
sleep 4
xcrun simctl io booted screenshot screenshots/workout-live-fault.png
```
Then open the PNG with the Read tool and judge it against `design-review`. Repeat for every inventory
state, on a small size ("iPhone 13 mini" or "iPhone SE (3rd generation)") and a large one ("iPhone 16 Pro Max").
Keep screenshots in `screenshots/` (gitignored) and list them in the PR.

Other Simulator controls:
```sh
xcrun simctl ui booted content_size accessibility-extra-extra-extra-large   # Dynamic Type
xcrun simctl ui booted content_size large                                   # back to default
xcrun simctl ui booted increase_contrast enabled
xcrun simctl privacy booted grant microphone com.maroofsyyed.dominion
```

## UI tests and accessibility audit
Add a `DominionUITests` target in `App/project.yml` (type `bundle.ui-testing`). For each demo state:
launch with its arguments, wait for a key element, attach a screenshot, and run
`try app.performAccessibilityAudit()` (iOS 17+). Run:
```sh
xcodebuild test -project App/Dominion.xcodeproj -scheme Dominion \
  -destination 'platform=iOS Simulator,name=iPhone 16' -derivedDataPath build/sim
```
Fix audit failures (contrast, labels, hit areas, clipped text) or justify each exception in the PR.

## What you can't verify, so it goes to maroof
Real camera tracking and the skeleton's feel, glass-to-glass latency and the HUD on an iPhone 13-class
device, speech and voice commands in a real room with music, audio ducking, heat after 30 min, and
whether the coaching *feels* right. Write these as the numbered DEVICE_TEST steps you hand over.
