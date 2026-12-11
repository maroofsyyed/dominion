# Exercise spec format

One JSON file per exercise in `Packages/FormEngine/Sources/FormEngine/Resources/Exercises`.
`swift test` validates every file.

```json
{
  "id": "push-up",
  "name": "Push-up",
  "category": "calisthenics",          // calisthenics | yoga
  "mode": "reps",                      // reps | hold
  "cameraView": "side",                // side | front | any
  "setup": "Prop the phone on the floor, screen facing you, about 2 m to your side...",
  "status": "draft",                   // draft | validated
  "harder": "push-up",                 // optional: next variation up the ladder, same mode
  "minConfidence": 0.3,                // optional, keypoints below this are ignored
  "metrics": {
    "elbow":     { "type": "angle", "points": ["shoulder", "elbow", "wrist"] },
    "bodyLine":  { "type": "lineDeviation", "points": ["shoulder", "hip", "ankle"] },
    "bodyAngle": { "type": "inclination", "points": ["ankle", "shoulder"], "reference": "horizontal" }
  },
  "reps": {
    "metric": "elbow", "start": 155, "peak": 95, "minDuration": 0.5,
    "partialCue": "Lower until your elbows reach about ninety degrees.",
    "gate": [ { "metric": "bodyAngle", "max": 40 } ]
  },
  "faults": [
    { "id": "hip-sag", "title": "Hips sagging", "severity": "warning",
      "cue": "Squeeze your glutes and brace. Don't let your hips sag.",
      "metric": "bodyLine", "above": 0.07, "minDuration": 0.25 }
  ]
}
```

## Coordinates

Normalized image coordinates, origin top-left, **y down**, x scaled by the image aspect ratio so angles
are true. "Above" means higher on screen.

## Landmarks

`nose, eye, ear, neck, shoulder, elbow, wrist, root, hip, knee, ankle`. Paired landmarks get a side from
the metric's `side` rule; `nose`, `neck` and `root` are unpaired (`neck`/`root` fall back to the
shoulder/hip midpoints).

## Side rules (`side`, default `visible`)

| Rule | Meaning | Use for |
| --- | --- | --- |
| `visible` | Side the model is most confident about | Side-view exercises |
| `left`, `right` | That side only | Unilateral drills |
| `min`, `max`, `mean` | Over the visible sides | Front knee in a lunge (`min`), back knee (`max`) |
| `mid` | Midpoints of left and right | Front-view torso lines |

## Metric types

| Type | Points | Value |
| --- | --- | --- |
| `angle` | a, vertex, c | Interior angle at the vertex, 0–180° |
| `inclination` | from, to + `reference` | From `vertical`: 0° = straight up … 180° = straight down. From `horizontal`: 0–90° |
| `lineDeviation` | a, p, c | Distance of p from line a–c ÷ length of a–c. Positive = below the line (sag) |
| `widthRatio` | l1, l2 | Left–right width of l1 ÷ width of l2 (knee cave: `knee, ankle`) |
| `verticalOffset` | a, b + optional `normalizeBy` | Height of a above b ÷ reference length (default torso; one landmark = its width) |
| `tilt` | l | Angle of the left–right line from horizontal, 0–90° (uneven shoulders) |

## Reps

The rep metric goes from `start` to `peak` and back. Either direction works (`start` 155 → `peak` 100 for
a squat's knee; `start` 140 → `peak` 165 for a bridge's hip). Counting starts only after the person is
seen in the start position. Turning back after at least 35 % of the way produces a partial rep and the
`partialCue`. `gate` conditions must hold or counting and faults pause.

Phases: `setup` (never judged) → `start` → `moving` → `peak` → `returning` → `start`.

## Holds

`conditions` define being in the pose; a 0.6 s grace period stops a wobble from ending the hold.
`targetSeconds` triggers a "target reached" cue.

## Faults

Triggered when `metric` goes `above` or `below` a threshold for `minDuration` seconds (default 0.2).
Rep faults fire at most once per rep and can be limited to `phases`; hold faults fire again after they
clear. `severity`: `info` (refinement), `warning` (fix now), `critical` (safety, always spoken).
Write cues as a coach would say them: short, positive instruction, no jargon, no medical language.

## Tuning workflow

1. Record sets in the app's debug mode (saves a `PoseTrace` JSON, keypoints only).
2. Label reps and faults.
3. Replay through the engine (`FormEngine.replay`), compare with labels, adjust thresholds.
4. When precision and recall meet the target for every fault, set `"status": "validated"`.
