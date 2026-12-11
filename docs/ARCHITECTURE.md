# Dominion architecture

Source research and reasoning: [Dominion: VLM form coach research and plan](https://claude.ai/artifact/85NrE8NQb1DowMpLQRjcD3).

## Principles

1. **Measure, then judge, then talk.** A pose model measures the body, a deterministic engine judges it,
   a language model only talks. Benchmarks (FitAQA 2026, FormCoach 2025) show VLMs miss about half of
   real form faults from pixels, but reason well once given measured facts.
2. **Silence beats a wrong cue.** When the camera can't see what an exercise needs, say so and stop
   judging. Never guess.
3. **Latency is a feature.** A cue that arrives after the rep is over is noise. Every stage has a budget.
4. **Private by construction.** Video never leaves the phone. We store keypoints and events.
5. **Specs are data.** Exercises are JSON, not code, so a coach (or an offline VLM) can author and tune
   them without an app release.

## Live loop

```
Camera (AVCaptureSession, 30-60 fps, late frames dropped)
   │  CVPixelBuffer
   ▼
Pose adapter (Vision VNDetectHumanBodyPoseRequest; MediaPipe/RTMPose later for Android)
   │  PoseFrame: 19 joints, normalized, y-down, with confidence and aspect ratio
   ▼
FormEngine (Swift package, per frame, single serial queue)
   │  1. 1€ smoothing   2. metrics from spec   3. tracking gate   4. rep / hold state machine
   │  5. debounced fault detection → FrameResult + FormEvents
   ├──► Overlay (skeleton, faulty segments in colour, rep count, hold timer)  ── main thread
   ├──► CuePolicy (one cue at a time, cooldowns, safety first) ──► speech, pre-written lines
   └──► SetSummary ──► end of set ──► on-device LLM review (fallback: template) ──► speech + screen
```

Keypoint smoothing uses the 1€ filter (the same approach as MediaPipe's landmark smoothing): low jitter
when still, little lag when moving.

## Components

| Component | Where | Notes |
| --- | --- | --- |
| Pose types, geometry | `FormEngine/Pose`, `Geometry` | Pure Swift, no Apple frameworks |
| Exercise specs | `FormEngine/Spec` + JSON | Metrics, rep/hold definition, faults with pre-written cues |
| Engine | `FormEngine/Engine` | `FormEngine.process(_:)` per frame; `replay` for recorded traces |
| Coaching | `FormEngine/Coaching` | `CuePolicy`, `SetSummary`, `CoachPrompt` |
| App | `App/` | Camera, Vision adapter, overlay, speech, Foundation Models coach |
| Eval harness | `FormEngine/Eval`, `dominion-eval` | Scripted capture (`CaptureScript`) labels recordings at record time; `EvalSuite` replays them and reports per-fault precision/recall and rep-count accuracy per exercise |

### The exercise spec model

Each metric is computed from body landmarks without a side (`knee`, `hip`) plus a side rule (`visible`,
`min`, `max`, `mean`, `mid`), so one spec works whichever way the person faces. Metric kinds: joint
angle, segment inclination, line deviation (hip sag), width ratio (knee cave), vertical offset (chin over
bar) and left-right tilt. Reps are a hysteresis state machine on one metric (`start` → `peak` → `start`)
with partial-rep detection and a position gate. Holds are a set of conditions with a grace period.
See [EXERCISE_SPEC.md](EXERCISE_SPEC.md).

### Coaching layer

- **During a set:** only pre-written cues from the spec, chosen by `CuePolicy`: highest severity first,
  at most one cue per 2.5 s, the same cue at most every 10 s, safety (critical) cues always through.
- **Between sets:** `CoachPrompt` hands the on-device model the set's measured facts only (reps, clean
  reps, partials, tempo, fault counts). Apple Foundation Models on iOS 26+; template feedback when the
  model is unavailable or misses its budget.
- **Optional, opt-in, after the workout:** upload keypoints (not video) to a cloud model for a longer
  written critique. Never safety-critical.

## Latency budgets

Measured on iPhone 13 (our floor) unless noted. p95 targets; every stage is wrapped in `os_signpost`
intervals and shown in a debug HUD so regressions are visible on device.

| Stage | Budget (p95) | How we hit it |
| --- | --- | --- |
| Capture to pose result | ≤ 30 ms | Vision on the Neural Engine, 720p input, `alwaysDiscardsLateVideoFrames` |
| Form engine per frame | ≤ 2 ms | Pure value types, no allocation-heavy work; asserted in unit tests |
| Pose result to overlay on screen | ≤ 16 ms | One main-thread hop, Canvas/CAShapeLayer drawing |
| **Glass to glass (skeleton)** | **≤ 80 ms** | Sum of the above plus display |
| Fault onset to cue audio start | ≤ 350 ms | 150–400 ms debounce by design, then pre-warmed speech in ≤ 150 ms |
| End of set to first spoken review word | ≤ 1.5 s | Prewarmed on-device model, streamed; template if it misses |
| Thermal | no throttling in a 30 min session | LLM only between sets, capped tokens, 30 fps default |

The fault debounce is deliberate: it is what stops a coach from shouting at one noisy frame.

## Best of each competitor

What we take from each product in the research, and where it lands:

| From | Best feature | Dominion's version | When |
| --- | --- | --- | --- |
| Kemtai | On-device tracking, no video upload; huge library from per-exercise rules | Same privacy model; JSON specs plus an offline VLM pipeline that drafts new specs | MVP / Phase 2 |
| Kaia Motion Coach | Real-time audio-visual correction validated against physiotherapists | Pre-written live cues; eval harness that scores every spec against labelled reps before it ships | MVP |
| Hinge Health TrueMotion | Phone-camera range-of-motion measurement | Every rep logs its extreme angle; each set's best range is saved and compared with the last session ("More range than last time: 92° vs 101°") and charted per session on the history screen | MVP |
| Sword Health Phoenix | Conversational AI coach | On-device model that explains, adapts across sets, and answers questions | MVP (between sets), voice Q&A Phase 2 |
| Zenia | Yoga skeleton overlay that shows which body part is off | Overlay colours the faulty segment, not just text | MVP |
| Tempo | Rep and tempo tracking feeding progressive programs | Tempo per rep; rest adapts to the set; per-exercise progression from history (+1 rep, hold, back off, graduate to the harder variation); multi-exercise programs later | MVP / Phase 2 (programs) |
| QuickPose | "Limb not visible" feedback and modular feature API | Camera setup check before every set; tracking-lost events | MVP |
| FormCoach (research) | Model critique against a reference | Opt-in post-workout deep review, keypoints only | Phase 2 |
| Gemini Live builds | Natural real-time voice conversation | Hands-free voice commands ("done", "next set", "more time", "say that again", and answering "How did that feel?" by voice), recognised on the device only; open voice Q&A later | MVP (commands) / Phase 2 (Q&A) |

## Platform choices

- **iOS first**, Swift 5.9+/SwiftUI, iOS 17 minimum (iOS 26 for the on-device model).
- **Pose:** Apple Vision 2D body pose for the live loop (fast, free, on the Neural Engine). Evaluate
  `VNDetectHumanBodyPose3DRequest` for depth-sensitive faults, and MediaPipe Pose Landmarker (33 points,
  heels and toes) if Vision's 19 points limit us.
- **Android later:** the engine logic ports directly (or via Kotlin Multiplatform); MediaPipe Pose
  Landmarker + LiteRT-LM (Gemma-class) for the coach.

## Patterns drawn from

- Apple sample: *Detecting human body poses in an image* and *Building a feature-rich app for sports analysis*
  (camera pipeline, Vision request handling, overlay drawing).
- MediaPipe Pose Landmarker iOS sample (live-stream mode, landmark smoothing).
- QuickPose iOS SDK and its FitCount sample (feature API shape, visibility feedback, overlay styling).
- Casiez et al., "1€ Filter", CHI 2012.

## The data loop

Accuracy is the product, so every set can become test data:

1. **Record mode** (the ⏺ button before a set). The app speaks a script built from the spec: clean
   reps, then a short block of each fault done on purpose, then clean reps again. Safety-critical
   faults are never scripted.
2. The pipeline keeps every frame the engine judged (`TraceRecorder`, one append per frame, well inside
   the 2 ms engine budget). At the end of the set it writes a `PoseTrace` with the script and labels to
   `Documents/Traces` (keypoints only, visible in Files and Finder).
3. Labels come from the script, not the engine, so scoring isn't circular. If the engine's rep count
   differs from the script, the trace is saved unlabelled and counted as a rep-count miss.
4. `swift run dominion-eval <folder> --precision 0.8 --recall 0.8 --require squat,push-up` scores every recording per exercise; it fails below target, with no data, or when a required exercise has no recordings.
   Passing needs evidence: labelled recordings and labelled examples of every fault. A fault with none
   is reported as untested, so safety faults (never scripted) keep a spec in `draft` until a coach
   labels real reps. A spec becomes `validated` only when it passes; every threshold change re-runs it.

Known bias: faults done on purpose are bigger than real ones, so scripted recall is optimistic.
Borderline, unscripted reps get coach labels in PR 6.
