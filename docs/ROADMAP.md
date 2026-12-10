# Roadmap and PR plan

Each item is one reviewable PR. Owners: Claude Code builds, maroof reviews and tests on device.

## Phase 1: MVP (iPhone, you are user zero)

| # | PR | Done when |
| --- | --- | --- |
| 1 | Foundation: repo reset, docs, FormEngine package, 28 draft specs, tests | `swift test` passes on Mac |
| 2 | iPhone app shell: XcodeGen project, camera pipeline, Vision adapter, skeleton overlay, latency HUD | Skeleton tracks at 30 fps on device, HUD shows p95 inside budget |
| 3 | Live coaching: exercise picker, setup check, rep/hold UI, faulty-segment colouring, speech cues | Full squat and plank sets coached end to end |
| 4 | Set review: on-device Foundation Models coach with template fallback, rest timer | Spoken review starts within 1.5 s |
| 5 | Recording + eval harness: PoseTrace capture, labelling format, replay report (precision/recall per fault) | First 200 labelled reps scored |
| 6 | Spec tuning round 1: squat, push-up, lunge, plank, glute bridge to `validated` | Targets met on labelled data |
| 7 | History: sessions, ROM and tempo trends (SwiftData) | Progress visible across a week |
| 8 | Design pass: onboarding, workout flow, typography, motion, accessibility | Design review sign-off |

## Phase 2

Remaining specs validated; workout programs and progression; voice commands; opt-in post-workout deep
review; offline VLM teacher pipeline that drafts new specs from labelled clips; TestFlight beta.

## Phase 3

Android (MediaPipe + LiteRT-LM); B2B clinician pilot with validation study before any clinical claim.
