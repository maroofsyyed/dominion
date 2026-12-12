# Approval point 2: budget bake-off (squat, correct + forward-lean)

Hero: option 1. Prompts assembled exactly from docs/VIDEO_PROMPTS.md (retries add one sentence, recorded
per clip in clips/manifest.json). Every clip ran through Tools/dominion-videocheck. Side by side:
`bakeoff-side-by-side.png`. Encoded clips (HEVC, no audio): `*.mov`. Spend: **$0.91 of $5**.

| Clip | Model | QA | Why | Cost |
|---|---|---|---|---|
| gemini-correct-360p | Gemini Omni 1.2 Flash | FAIL | half squat: deepest knee ~98° on one side, engine counts a partial rep | $0.116 |
| gemini-correct-360p-try2 (+ "full depth") | Gemini Omni 1.2 Flash | FAIL | same half squat | $0.116 |
| gemini-correct-360p-try3 (+ "hips below knees, pause") | Gemini Omni 1.2 Flash | FAIL | same half squat | $0.116 |
| gemini-forward-lean-360p (edit of try3) | Gemini Omni 1.2 Flash | FAIL | the edit barely changed the clip; forward-lean never fired | $0.116 |
| seedance-correct-720p (start frame + hero) | Seedance 2.0 Mini | not generated | provider rejects realistic faces unless made by ByteDance Seedream; a Seedream start pose was rejected too | $0 |
| seedance-text-correct-720p (text only) | Seedance 2.0 Mini | PASS (engine) | one deep rep, zero faults, seam 0.006, 404 KB, but the wrong athlete and set (no reference allowed) | $0.381 |
| start poses | Gemini 3.1 Flash Lite Image / Seedream 5.0 Lite | — | stills | $0.034 / $0.035 |

**Cost per passing, usable clip:** none yet. Gemini: $0.46 spent on correct attempts, 0 passes (perfect
athlete, set and loop; motion too shallow; editing too weak). Seedance: $0.38 per engine pass, but it can't
use our athlete, so its passes aren't usable.

Findings worth keeping: the gate works (it caught a convincing-looking half squat three times, and an edit
that didn't do anything); the 4–5 s, 9:16, loop and ≤ 500 KB specs are met by both models after encoding.
