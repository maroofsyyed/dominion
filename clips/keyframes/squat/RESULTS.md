# Route K squat test (approval point 2, bake-off budget)

Hero option 1 + drawn skeleton + free-exercise-db photo, KEYFRAME prompt. Stills measured with
`dominion-keyframe measure` (Vision + the squat spec's metrics + the arm check). Segments:
`google/gemini-omni-1.2-flash` first-and-last-frame, SEGMENT prompt. Every call, prompt and cost is in
`clips/manifest.json`. v1 (arms-down start, accepted 720p clip) is kept in `v1/`.

## Keyframes (v2: "arms stay extended forward at chest height the whole time")
| Keyframe | Model | Tries | Measured | Result |
|---|---|---|---|---|
| start | Gemini 3.1 Flash Lite Image | 2 | knee 179°, torso 4°, wrists 3% of body height below the shoulders | PASS (try 1: wrists 12% low) |
| peak | Gemini 3.1 Flash Lite Image | 2 (v1) | knee 77°, torso 37°, hip crease at the knee, wrists 7% low | PASS |
| forward-lean peak | Gemini 3.1 Flash Lite Image | 3 (v1) | best torso 40°, knee 111° | FAIL |
| forward-lean peak | Gemini Nano Banana 2.1 | 3 | torso 26° / 28° / 29°, knee 102° / 104° / 117°, wrists 2–4% low | **FAIL: stopped** |

Both image models ignore the lean skeleton and draw a tidy, upright half squat (`lean-attempts.png`:
skeleton, best flash-lite try, three nano-banana tries).

## Clips
| Clip | Cuts | QA gate | Size |
|---|---|---|---|
| squat-correct-360p.mov (draft) | down 0–1.75 s + up 0.4–2.96 s = 4.31 s | PASS: 1 rep, 0 faults, seam 0.015, arm drop ≤ 8% (bottom 91°) | 160 KB |
| squat-correct-720p.mov (final) | down 0.1–2.55 s + up 0.15–2.6 s = 4.90 s | PASS: 1 rep, 0 faults, seam 0.003, arm drop ≤ 7% (bottom 78°) | 389 KB |
| squat forward-lean | — | not made: no lean keyframe passed | — |

## Spend
Route K squat so far $1.52. Bake-off $2.43 of $5. Phase D $2.63.
