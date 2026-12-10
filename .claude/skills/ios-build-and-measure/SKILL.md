---
name: ios-build-and-measure
description: Use to build, test or profile Dominion on a Mac or iPhone, and to check the live loop against its latency budgets.
---

# Build, test and measure

Engine (any Mac, also Linux CI):
```sh
cd Packages/FormEngine && swift test
```

App:
```sh
cd App && xcodegen generate
xcodebuild -project Dominion.xcodeproj -scheme Dominion -destination 'generic/platform=iOS' \
  -configuration Debug CODE_SIGNING_ALLOWED=NO build | xcbeautify || true
```
(`brew install xcodegen xcbeautify` once.) To run on a phone, open the project in Xcode, set the team,
pick the device, ⌘R.

Measuring latency:
- On device, the gauge button shows the HUD: fps, pose p95, engine p95, total p50/p95 against budget.
- In Instruments, use the os_signpost track (subsystem `app.dominion`, intervals `pose`, `engine`).
- Report numbers in the PR with device model and iOS version. A regression over budget blocks the PR.
