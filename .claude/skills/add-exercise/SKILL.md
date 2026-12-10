---
name: add-exercise
description: Use when adding a new exercise or tuning thresholds in a Dominion exercise spec JSON.
---

# Add or tune an exercise spec

1. Read `docs/EXERCISE_SPEC.md`. Copy the closest existing spec in
   `Packages/FormEngine/Sources/FormEngine/Resources/Exercises/`.
2. Choose `cameraView` deliberately: side for depth and hip-line faults, front for knee cave and symmetry.
   Write `setup` as spoken instructions (phone height, distance, starting position).
3. Metrics: prefer side-agnostic landmarks with `visible`, `min`/`max` for front/back leg, `mid` for
   front-view torso lines. Keep 2–5 metrics.
4. Reps: pick `start`/`peak` with margin from the real range; add a `gate` so look-alike movements
   (standing arm bends for push-ups) don't count; write a `partialCue`.
5. Faults: 1–4 per exercise, each with a short, positive, spoken `cue`, a `severity` (critical only for
   safety), and a `minDuration` (0.15–0.4 s for reps, 0.4–0.8 s for holds).
6. Add a synthetic test in `FormEngineTests` when the geometry is new.
7. `cd Packages/FormEngine && swift test`. Keep `"status": "draft"` until `FormEval` on labelled recordings
   meets the agreed precision/recall; then set `validated` and record the report in the PR.
