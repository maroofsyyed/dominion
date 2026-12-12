# Route K squat test (approval point 2, bake-off budget)

Hero option 1 + drawn skeleton + free-exercise-db photo, KEYFRAME prompt, `google/gemini-3.1-flash-lite-image`.
Measured with `dominion-keyframe measure` (Vision + the squat spec's metrics). Segments: `google/gemini-omni-1.2-flash`
first-and-last-frame, SEGMENT prompt. Every call, prompt and cost is in `clips/manifest.json`.

| Keyframe | Tries | Measured | Targets | Result |
|---|---|---|---|---|
| start | 1 | knee 163°, torso 3° | knee ≥ 155°, torso ≤ 45° | PASS |
| peak | 2 | knee 77°, torso 37°, hip 0.09 thigh-lengths above the knee joint | knee about 75° (≤ 85°), torso 25–45°, hip crease at or below the knee | PASS (try 1: knee 98°, a half squat, failed) |
| forward-lean peak | 3 | best: knee 111°, torso 40° | torso > 55°, knee ≤ 100° | **FAIL ×3: flagged** (the model won't drop the chest past ~40°) |

| Clip | Cuts | QA gate | Size |
|---|---|---|---|
| squat-correct-360p.mov (draft) | down 0–2.1 s + up 0.1–2.96 s = 4.96 s | PASS: 1 rep, 0 faults, seam 0.003 | 207 KB |
| squat-correct-720p.mov (final) | down 0–1.9 s + up 0.6–2.96 s = 4.26 s | PASS: 1 rep, 0 faults, seam 0.002 | 348 KB |
| squat forward-lean | — | not made: no lean keyframe passed | — |

Cost of the Route K test: **$0.76** (5 stills $0.17, two 360p segments $0.14, two 720p segments $0.42).
Bake-off total $1.68 of $5. Phase D total $1.88.

Known quirk: in the 720p up segment the arms drop to her sides once standing and lift back to chest height in
the last ~0.3 s, so the loop has a small arm movement at the top.
