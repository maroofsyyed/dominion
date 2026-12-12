# Form videos: production spec

Each exercise gets a short **form preview** before the person starts it: one clip of correct form, then
one or two clips of the most common mistakes and how to fix them. The clips are AI-generated, so
**no clip ships until our own form engine agrees with it** (see "QA gate"). This is the rule that makes
AI video safe for a coach whose whole promise is being right about form.

Form content comes from `docs/FORM_REFERENCE.md`. Mistakes map to fault ids in the exercise specs.

## What the person sees (≤ 20 s, skippable at any point)
1. **Good rep** (loops twice, ~4 s): the correct clip, with our own skeleton overlay drawn in the app
   from the clip's keypoints, and the two watch points as captions. Voice: the two watch points.
2. **Watch out for** (one card per mistake, ~4 s each): the mistake clip; the faulty body segment coloured
   amber by the same overlay code as the live workout; ✕ caption with the mistake, then ✓ with the fix
   cue from the spec. Voice: the fix cue only.
3. **"Got it"** (or say "got it", or simply start moving): straight into the setup check.
Re-open any time with "show me" / "show form" or the figure button.

Captions, overlays and voice are added **by the app**, never baked into the video: they stay sharp,
translatable, accessible (VoiceOver reads the captions), and match the live coaching exactly.

## Clip specification (every clip, every exercise)
| Property | Value | Why |
|---|---|---|
| Camera angle | The spec's `cameraView`: true side profile or straight-on front, lens at hip height | It must match how the person films themselves, so the preview teaches the setup too |
| Framing | Whole body in frame with ~10 % margin; feet and hands never cropped; static camera, no cuts, no zoom | Pose detection and comparison need the full body |
| Aspect / size | 9:16 vertical, 1080×1920 source; ship 720×1280 HEVC, ≤ 500 KB per clip | Fits the phone; keeps the app small |
| Length | 4–5 s, one clean rep (or 4 s of a hold), seamless loop: same first and last pose | Loops without a jump |
| Speed | Real time, controlled tempo (about 2 s down, 1 s up); no slow motion | Shows a tempo the person can copy |
| Athlete | One adult, athletic but not extreme, calm focused expression; fitted light heather-grey long-sleeve top and black leggings with one thin lime (#C7FF3D) accent line; barefoot (yoga) or plain black trainers (calisthenics); no logos, no loose fabric | Light top on a dark set gives pose detection clear joints; the lime accent ties the clips to the app |
| Consistency | The same athlete, outfit, room and lighting across all clips (use the generator's reference-image / character feature) | Feels like one premium product |
| Set | Deep graphite studio (walls and matte floor about #1C1C1C–#2A2A2A, matching the app's surfaces), soft overhead key light plus a subtle cool rim light so the body separates from the background; no mirrors, no props beyond the equipment, no other people | Sits inside the dark app without a bright flash; premium and calm |
| Equipment | Only what the exercise needs: parallel bars, pull-up bar, low bar for rows, yoga mat, wall | Matches the equipment filter |
| Audio | None (the app speaks) | Voice stays in sync with the coach |
| Mistake clips | The same athlete, angle and set as the correct clip; exactly **one** fault, clearly visible but realistic, not cartoonish | The overlay can point at it; the person learns one thing at a time |

## Route K: keyframe-controlled generation (main route, no GPU needed)
The 12 Dec bake-off showed that prompts alone can't control depth (no Gemini squat got the hips below the
knee). There's no GPU for motion transfer, so the positions are **locked with keyframes** instead:

```
hero athlete (identity) ─┐
drawn skeleton (exact angles, exact camera view) ─┼─► image model ─► keyframe still ─► MEASURED with Vision
public-domain photo (natural body position) ─┘                                       │ must hit the targets
                                                                                     ▼
start still ──► Gemini Omni (first frame = start, last frame = peak) ──► segment A
peak still  ──► Gemini Omni (first frame = peak,  last frame = start) ──► segment B ──► A+B = one looping rep
                                                                                     ▼
                                                                                 QA gate (FormEngine)
```

1. **Reference photos:** `python3 scripts/fetch_reference_photos.py` (11 calisthenics exercises from
   free-exercise-db, public domain; yoga and the rest from Wikimedia Commons, public domain, CC0 and CC BY
   only). Pick the candidate whose camera angle matches the spec. Every source is logged in
   `clips/reference/photos/SOURCES.md`. Photos are references only: never shipped, never shown.
2. **Drawn skeletons:** `Tools/clipgen` renders, for each exercise, a clean skeleton PNG per keyframe
   (start, peak, and each mistake's peak) at the spec's camera view, 9:16, on the graphite background,
   with white limbs and lime joints, scaled to the hero's height. The joint positions come from the
   synthetic generator posed to the targets in `VIDEO_PROMPTS.md` ("Joint and angle targets"), e.g. squat
   peak with the knee at 75 degrees and the torso under 45 degrees. No text or numbers drawn on it.
3. **Keyframe stills:** an image model (`google/gemini-3.1-flash-lite-image`; step up to
   `google/gemini-nano-banana-2.1` if poses drift) with three references: hero sheet (identity, outfit,
   studio), drawn skeleton (exact pose), photo (natural body position). Prompt: KEYFRAME template in
   VIDEO_PROMPTS.md.
4. **Measure every still:** run Vision body pose on it, compute the spec's metrics (the QA gate tool does
   this for stills too), and accept only if it hits the targets: correct keyframes clear every fault
   threshold with margin and reach the peak target; mistake keyframes cross exactly their fault's
   threshold. Regenerate up to 3 times; otherwise flag the exercise.
5. **Animate between fixed frames:** `google/gemini-omni-1.2-flash` first-and-last-frame interpolation.
   Reps: segment A start → peak (about 2 s, down), segment B peak → start (about 1–1.5 s, up), joined into
   one loop. Holds: start = end = the hold still, 4 s, with breathing only. Mistake clips: start → mistake
   peak → start. Draft at 360p; render 720p only for segments whose draft passes.
6. **QA gate** on the joined clip (unchanged), then HEVC 720p ≤ 500 KB, audio stripped.

Cost (Dec 2026 prices): stills ≈ $0.03 each, about 90 with retries ≈ $3; video ≈ 335 s total, mostly 360p
drafts at $0.023/s plus 720p finals ≈ $20–35. Total ≈ $25–40.

## Route M: motion transfer (only if a GPU becomes available)
The bake-off (12 Dec 2026) showed that text and image prompts can't reliably control depth: every Gemini
squat stopped short of parallel and failed the gate. So the motion is no longer asked for; it's **given**:

```
driving motion (keypoints that pass FormEngine) → pose video ─┐
                                                               ├→ Wan 2.2 Animate (animation mode) → clip
approved hero athlete (Option 1 sheets)  ─────────────────────┘
```

- **Model:** Wan 2.2 Animate 14B (`Wan-AI/Wan2.2-Animate-14B`, Apache-2.0, open weights; diffusers
  `WanAnimatePipeline`, mode `animate`): a reference image plus a pose video gives the reference person
  performing that motion. Its successor Wan 2.2 Animate-2 (Aug 2026, Apache-2.0) takes a driving video
  directly; try it if the pose route struggles.
- **Driving motion, in order of preference:**
  1. **maroof's own record-mode traces** (`Documents/Traces` on his phone): real reps, already labelled by
     the script. A clean rep drives the correct clip; his scripted fault reps drive the mistake clips.
     Use only traces that pass the gate (`dominion-eval`).
  2. **Synthetic reference reps** (the ghost coach's traces, `Sources/FormEngine/Demo`), shaped to hit
     the "demo aims for" targets in `VIDEO_PROMPTS.md`.
- **Pose video:** render the trace as a skeleton video in the format Wan's preprocessing expects
  (COCO-style body keypoints, its colour convention, 9:16 at the clip's frame rate), mapping our 19 Vision
  joints to COCO. Keep the camera angle the spec prescribes. Faces aren't needed (neutral expression).
- **Prompt:** only the look (LOOK + END blocks); the motion comes from the pose video.
- **Compute:** a GPU with 24 GB or more (80 GB+ is comfortable for 14B). maroof has access to an
  AMD MI300X (192 GB). Run it on ROCm PyTorch; AMD has published a Wan 2.2 on ROCm guide. Verify the
  attention kernels on ROCm before batch runs. The model is free; only compute time is spent. The 8 GB Mac
  can't run it.
- **QA gate:** unchanged. The finished clip must pass FormEngine, and the mistake clip must fire only its fault.

The text-to-video route below stays as a fallback for exercises where no good driving motion exists.

## Route T: text and image to video (fallback; OpenRouter, December 2026)
There's no public benchmark for exercise-form accuracy, so the model is chosen on the capabilities this
job needs, then confirmed by a bake-off through the QA gate:
- **Same athlete in every clip:** multi-reference generation from one hero image.
- **Perfect loops:** first-and-last-frame control (same start pose for both).
- **Mistake clips identical to the correct clip except for one fault:** video editing of the correct clip.
- 9:16, 720p or more, 4–5 s.

| Candidate (OpenRouter slug) | Why it's on the shortlist | Price (Dec 2026) |
|---|---|---|
| **Seedance 2.5** `bytedance/seedance-2.5` (lead pick) | First+last frame, up to 50 references, editing and extension; the Seedance line is known for character consistency | from $0.10/s |
| **Gemini Omni 1.2 Flash** `google/gemini-omni-1.2-flash` | First+last frame, subject references, editing an uploaded video, 9:16 up to 4K; the most-used video model there | token-priced (measure in the bake-off) |
| **Veo 3.1 Fast** `google/veo-3.1-fast` | Strong realism, first+last frame, 9:16 | from $0.10/s |
| Fallbacks: Runway Gen-4.5 `runway/gen-4.5`, FLUX 3.1 Video `black-forest-labs/flux-3.1-video` | Good motion; fewer of the controls above | $0.05–0.08/s |

**Budget route (maroof's choice, December 2026), tried first:** the start-pose image (first and last frame)
carries most of the instruction, so cheaper models can work. The metric is **cost per clip that passes
the QA gate**, not price per second.

| Budget candidate | Price | Notes |
|---|---|---|
| **Gemini Omni 1.2 Flash** `google/gemini-omni-1.2-flash` (lead, maroof's pick) | $0.023/s at 360p, rising to $0.21/s at 4K | First+last frame, subject references, **edits an uploaded video** (mistake clips from the correct clip), 360p drafts, 9:16 |
| **Seedance 2.0 Mini** `bytedance/seedance-2.0-mini` (comparison) | ~$0.034/s at 720p | First+last frame, references, 720p, 4–15 s; no editing |

Gemini workflow: iterate each prompt at **360p draft** until it passes the QA gate, then render the final
at **720p** and run the gate again. Make mistake clips by **editing the passed correct clip**
(`previous_job_id` or by uploading it) with a one-sentence change, so everything except the fault stays
identical. Use Google's Nano Banana 2 Lite (`google/gemini-3.1-flash-lite-image`) for the hero and
start-pose stills. Strip the generated audio. Seedance 2.0 Mini, which can't edit, generates mistake
clips from the same start-pose image.
Escalate to a premium model only for clips that fail the gate 3 times on the budget model.
Budget bake-off ≈ $2–4; full set ≈ $20–35 with retries.

**Premium bake-off (only if the budget route fails, about $5–15):** for the squat, generate the correct clip and the `forward-lean` mistake (by
editing the correct clip) with each of the three candidates, run the QA gate, and look at them. Pick the
model with the most first-try passes and the best look. Record the result in `clips/manifest.json`.

**Workflow per exercise:**
1. **Hero athlete, once:** generate one reference still with an image model (front, side and three-quarter
   views of the same athlete, in the outfit and set above), approved by maroof. All clips reference it.
2. **Start pose still** per exercise (image), used as **both the first and last frame** → seamless loop.
3. **Correct clip:** image-to-video from the start pose, using the prompt template below.
4. **Mistake clips:** **edit the correct clip** ("same video, but the chest drops forward on the way down;
   everything else unchanged") so only the fault differs. If editing isn't good enough on the chosen
   model, generate from the same start pose.
5. Strip any generated audio, then encode HEVC 720p ≤ 500 KB.
6. QA gate, then a human look.

The API key lives on the Mac only, in the macOS login Keychain (service `dominion-openrouter`), read at
call time by `Tools/clipgen/secret.py`. It's never printed, committed, written to a file, logged or bundled
in the app. Store or rotate it with `security add-generic-password -U -a "$USER" -s dominion-openrouter -w`
(it prompts for the key). The app never calls a video API: clips are made offline and shipped as assets.

## Prompt template (fill per clip)
```
Static camera, {side profile | front view}, lens at hip height, vertical 9:16 video, 5 seconds, real-time
speed, seamless loop starting and ending in the same pose. One adult athlete ({reference character}) in a
fitted light heather-grey long-sleeve top and black leggings with a thin lime accent line, {barefoot | plain
black trainers}, in a deep graphite studio with a matte floor, soft overhead light and a subtle cool rim
light, whole body in frame with space around the feet and hands.
The athlete performs ONE {exercise name} {rep | hold}: {movement description from FORM_REFERENCE "Good
form"}. {For mistake clips: "Performed with one clear mistake: {mistake}. Everything else stays correct."}
No text, no logos, no music, no other people, no camera movement, no cuts.
```
Negative prompt: extra limbs, deformed hands or feet, morphing body, sliding feet, camera shake, cropped
feet, text, watermark, mirror, slow motion.

## Shot list (correct + mistakes per exercise)
Angle follows the spec. Mistake ids are spec fault ids, so the app can colour the right segment.

| Exercise | Angle | Mistake clip 1 | Mistake clip 2 |
|---|---|---|---|
| squat | side | `forward-lean` (chest drops forward) | shallow depth (partial rep) |
| squat-front | front | `knee-valgus` (knees cave in) | `lateral-shift` |
| push-up | side | `hip-sag` | `hip-pike` |
| knee-push-up | side | `hip-sag` | `hip-pike` |
| lunge | side | `forward-lean` | `too-deep` (back knee slams down) |
| plank | side | `hip-sag` | `hip-pike` |
| glute-bridge | side | `feet-too-far` | `feet-too-close` |
| pull-up | front | `chin-below-bar` | (none yet) |
| dip | side | `forward-lean` | `too-deep` (shown only as "avoid", never as an instruction) |
| pike-push-up | side | `hips-low` | (none yet) |
| hollow-hold | side | `shoulders-down` | `legs-high` |
| inverted-row | side | `hip-sag` | short range (partial rep) |
| side-plank | front | `hip-drop` | (none yet) |
| wall-sit | side | `too-high` | `too-low` |
| good-morning | side | `squatting` (knees bend) | (none yet) |
| mountain | front | `shoulders-uneven` | `hips-uneven` |
| tree | front | `torso-lean` | `hip-hike` |
| warrior-2 | front | `knee-past` | `arms-drop` |
| warrior-1 | side | `shallow-knee` | `arms-forward` |
| triangle | front | `front-knee-bent` | `arms-not-stacked` |
| downward-dog | side | `shoulders-closed` (rounded back) | (none: bent knees aren't a mistake) |
| cobra | side | `locked-elbows` | `over-arch` |
| chair | side | `too-high` | `chest-down` |
| boat | side | `leaning-back` | (none yet) |
| bridge-pose | side | `hips-low` | (none yet) |
| forward-fold | side | (none: depth isn't the goal) | (none yet) |
| high-lunge | side | `back-knee-bent` | `torso-lean` |
| goddess | front | `knee-valgus` | `too-high` |

About 27 correct clips + 40 mistake clips ≈ 67 clips. When a new measurable fault is added (see the
summary in FORM_REFERENCE.md), add its mistake clip in the same PR.

## QA gate (no clip ships without passing)
A macOS command-line tool (`Tools/dominion-videocheck`, a separate Swift target outside FormEngine
because it uses Vision and AVFoundation) does this for every clip:
1. Runs Apple Vision body pose on every frame and writes the keypoint trace as JSON next to the clip.
   The app uses this trace to draw the overlay, so overlay and video can never disagree.
2. Replays the trace through `FormEngine` with the exercise's spec:
   - **correct clip:** setup check passes for the spec's camera view; exactly one full rep (or a held
     pose for ≥ 3 s); **zero** faults.
   - **mistake clip:** setup check passes; the named fault fires; **no other** fault fires.
3. Checks the technical spec: duration 4–5 s, 9:16, whole body in frame on every frame (no joint below
   minimum confidence for more than 3 frames), loop seam (first and last pose within a small distance),
   file size ≤ 500 KB after encoding.
4. Writes a report (`clips/REPORT.md`): pass or fail per clip with the reason, plus a contact sheet image
   of 6 frames per clip for a human glance.
A clip that fails is regenerated (adjust the prompt) up to 3 times; if it still fails, the exercise
ships with the ghost coach only and the clip is listed as missing.

A human (maroof) watches the passed clips once before release, because the engine checks joints, not
everything a person notices (hands, faces, uncanny motion). Outward-facing: maroof approves.

## Licensing and privacy
- Use a generator whose terms allow commercial use in an app; record the model, date and prompt per clip
  in `clips/manifest.json`.
- The athlete must not resemble a real, identifiable person. No celebrity or influencer references in prompts.
- Clips are bundled assets (or On-Demand Resources if total size grows). Nothing is fetched at runtime,
  keeping the "works offline, nothing leaves the phone" promise.
