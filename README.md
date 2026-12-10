# Dominion

An AI form coach on your phone. Point the camera at yourself, train, and Dominion counts your reps,
times your holds, and tells you the one thing to fix, out loud, while you move. Calisthenics and yoga
first, iPhone first. Nothing you film leaves the phone.

> Status: foundation. Form engine, 28 exercise specs and the first iPhone app build are in.
> Exercise thresholds are **draft** values until we tune them against labelled recordings.

## How it works

Three layers, each doing what it's good at (full detail in [docs/ARCHITECTURE.md](docs/ARCHITECTURE.md)):

1. **Pose** (every frame, on device): Apple Vision finds 19 body keypoints.
2. **Form engine** (every frame, on device): this repo's Swift package turns keypoints into joint
   angles and judges them against a JSON spec per exercise: reps, holds, partial reps and named faults
   with measured numbers. Deterministic and unit-tested; this is where accuracy comes from.
3. **Coach** (between reps and sets, on device): pre-written cues play instantly during a set; Apple's
   on-device language model turns the set's measured facts into a short spoken review. It may phrase,
   never invent.

Big vision-language models stay out of the live loop: they're too slow per frame and miss about half of
real form faults ([research](https://claude.ai/artifact/85NrE8NQb1DowMpLQRjcD3)). They come back offline,
as teachers that help label recordings and draft new exercise specs.

## Repository layout

| Path | What |
| --- | --- |
| `Packages/FormEngine` | Swift package: pose types, geometry, the engine, coaching policy, exercise specs, tests |
| `Packages/FormEngine/Sources/FormEngine/Resources/Exercises` | One JSON spec per exercise |
| `App/` | The iPhone app (SwiftUI, camera, Vision pose, overlay, spoken cues) |
| `docs/` | Architecture, latency budgets, exercise spec format, roadmap |
| `CHECKLIST.md` | Builder checklist: what to do, in order |

## Run the tests (Mac)

Needs Xcode 16 or newer.

```sh
cd Packages/FormEngine
swift test
```

Or open `Packages/FormEngine/Package.swift` in Xcode and press ⌘U.

## Run the app on your iPhone

Needs Xcode 16+, [XcodeGen](https://github.com/yonaskolb/XcodeGen) (`brew install xcodegen`) and an
iPhone with Developer Mode on.

```sh
cd App
xcodegen generate
open Dominion.xcodeproj
```

In Xcode: select the Dominion target → Signing & Capabilities → pick your Team (change the bundle id if
it's taken), choose your iPhone and press ⌘R. The gauge button toggles the latency HUD.

## Add or tune an exercise

Edit or add a JSON file in `Resources/Exercises`, then run `swift test`; the library test validates
every spec. The format is documented in [docs/EXERCISE_SPEC.md](docs/EXERCISE_SPEC.md).

## Scope

Consumer fitness and mobility only. Dominion makes no medical, injury or rehabilitation claims; physio
comes later through clinicians, with validation and regulatory work first.
