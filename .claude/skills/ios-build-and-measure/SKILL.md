---
name: ios-build-and-measure
description: Use to build, test, install, launch or profile Dominion on a Mac, the Simulator or a connected iPhone, to read device logs, to triage build or signing failures, and to check the live loop against its latency budgets.
---

# Build, install and measure

Run these yourself. Never ask maroof to run a command you can run.

## Engine (any Mac; Linux in CI)
```sh
cd Packages/FormEngine && swift test
swift run dominion-eval ../../recordings --precision 0.85 --recall 0.8 --require squat,push-up
```

## Project
```sh
cd App && xcodegen generate      # or ~/.local/xcodegen/bin/xcodegen
```
`App/Dominion.xcodeproj` and `Info.plist` are generated: edit `App/project.yml`, never the project.

## Simulator (no camera: use the demo mode from `ui-verify`)
```sh
xcodebuild -project App/Dominion.xcodeproj -scheme Dominion \
  -destination 'platform=iOS Simulator,name=iPhone 16' -derivedDataPath build/sim build
xcrun simctl boot "iPhone 16" 2>/dev/null || true
xcrun simctl install booted build/sim/Build/Products/Debug-iphonesimulator/Dominion.app
xcrun simctl launch booted com.maroofsyyed.dominion
```

## iPhone
```sh
scripts/run-on-device.sh          # build, sign, install, launch the first connected iPhone
```
Console from the phone (stdout and print):
```sh
xcrun devicectl list devices
xcrun devicectl device process launch --device <id> --terminate-existing --console com.maroofsyyed.dominion
```
Crashes: Xcode → Window → Devices and Simulators → View Device Logs, or `log collect --device`.

## Failure triage
| Symptom | Fix |
|---|---|
| No signing team | Xcode → Settings → Accounts has an Apple ID; the script saves the team to `App/.team` |
| "Untrusted developer" on first launch | Phone: Settings → General → VPN & Device Management → trust (a step for maroof) |
| Device not found or locked | Phone unlocked, Trust tapped, Developer Mode on (a step for maroof) |
| Free Apple ID app expired | Re-run the script (free profiles last 7 days) |
| Swift concurrency errors | Build audio, Vision and recognizer callbacks in `nonisolated` helpers; hop to the main actor with plain values |
| `FoundationModels`, Charts or speech APIs unavailable | `#available` checks; the template review is the fallback |
| Simulator shows "Camera unavailable" | Expected: use demo mode |

## CI
Two workflows: FormEngine tests (Linux, `swift:6.0`) and the iOS build (macOS). Both must be green
before merging. If `gh` isn't installed, use the GitHub REST API with the credentials git already has,
and never print a token.

## Measuring latency (on the iPhone only)
- The gauge button shows the HUD: fps, pose p95, engine p95, main-thread hop, total p50/p95, against
  budget. Read it after 30 s of continuous movement.
- Instruments: the `os_signpost` track, subsystem `app.dominion`, intervals `pose` and `engine`.
- Glass to glass: film the screen and your knee with a 240 fps slow-motion camera; count frames.
- Report numbers with device model and iOS version in the PR. Any regression over budget blocks the PR.
