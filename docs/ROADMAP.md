# Roadmap and PR plan

Each item is one reviewable PR. Owners: Claude Code builds, maroof reviews and tests on device.

## Phase 1: MVP (iPhone, you are user zero)

| # | PR | Done when |
| --- | --- | --- |
| 1 | Foundation: repo reset, docs, FormEngine package, 28 draft specs, tests | `swift test` passes on Mac |
| 2 | Research audit: setup and camera-angle check, one cue per rep, screening and pain check-in, eval harness, fatigue facts, traceability doc, Claude Code skills | `swift test` passes |
| 3 | iPhone app: XcodeGen project, camera pipeline, Vision adapter, skeleton overlay with faulty-segment colour, latency HUD, setup check UI, speech cues, pain check-in, on-device coach review | Squat and plank sets coached end to end; HUD p95 inside budget |
| 4 | Onboarding with screening, rest timer, history and progress vs last session (workout plans move to Phase 2 programs) | Screening stored; rest timer spoken; "vs last time" shown after a set |
| 5 | Recording + eval harness: scripted record mode (labels come from the script), PoseTrace capture to Files, `dominion-eval` CLI with per-exercise precision/recall and rep-count accuracy | First 200 labelled reps scored |
| 6 | Spec tuning round 1: squat, push-up, lunge, plank, glute bridge to `validated` | Targets met on labelled data |
| 7 | History screen: range-of-motion and best-set charts per session, session table, headline (JSON store from PR 4, not SwiftData: same code on Linux CI and Android) | Progress visible across a week |
| 8 | Design pass: onboarding, workout flow, typography, motion, accessibility | Design review sign-off |
| 8a | Demo mode, UI tests, accessibility audit (prerequisite for 8: every state reachable in the Simulator) | `DominionUITests` green in CI; Release build has no demo code |

## Phase 1b: premium experience (premium-experience skill)

| # | PR | Done when |
| --- | --- | --- |
| 9 | Set flow: target before the set (−/+, voice), never ends early, countdown, target chime and bonus reps, clean streak | `SetFlowTests` green; setup, live, bonus and review states screenshotted |
| 10 | Ghost coach: reference reps for the five core exercises, `GhostCoachView`, "show me" | Every reference replays with zero faults and a full rep |
| 11 | Day one: icon, launch, welcome, personalise, safety, camera primer, Today, Settings, haptics map | Open to first finished set in under 3 minutes in the Simulator |
| 12 | First session, reveal, three routines | |
| 13 | Day 2–7: Live Activity, widget, reminders, Apple Health (flagged if the free team can't sign it) | |
| 14 | Voice questions from measured facts ("how many left?", "how's my form?") | |
| 15 | Paywall designed with StoreKit 2, off behind a flag; App Store screenshots kept local | maroof decides pricing |

## Phase 2

Remaining specs validated; workout programs and progression; voice commands; opt-in post-workout deep
review; offline VLM teacher pipeline that drafts new specs from labelled clips; TestFlight beta.

## Phase 3

Android (MediaPipe + LiteRT-LM); B2B clinician pilot with validation study before any clinical claim.
