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
6. Progression: set `harder` to the next variation up the ladder when one exists (same `mode`; the
   ladder test rejects unknown ids and cycles).
7. Add a synthetic test in `FormEngineTests` when the geometry is new. Check the standard record-mode
   script (`CaptureScript.standard`) reads well aloud for the new faults; critical faults are never scripted.
8. `cd Packages/FormEngine && swift test`.
9. Tuning against recordings: run `swift run dominion-eval ../../recordings --precision P --recall R
   --require <id>` before and after every threshold change and paste both reports in the PR. Change one
   threshold at a time; prefer moving a threshold over adding a metric.
10. Keep `"status": "draft"` until the eval gate passes for every fault, including safety faults labelled
    from real (unscripted) reps; then set `validated` and record the report in the PR.
