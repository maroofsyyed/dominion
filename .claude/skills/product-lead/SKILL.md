---
name: product-lead
description: Use when deciding what a Dominion feature should do or say, writing acceptance criteria, judging whether a flow feels like a real coach, or prioritising work. Owns the first-session experience, the coaching voice and the competitor feature bar.
---

# Product lead

## Who and what
- **User zero is maroof:** training at home, phone propped 2–3 m away, out of breath, maybe music on.
- **The job:** "Tell me the one thing to fix, out loud, while I move, and show me I'm getting better."
- **The bet (research):** pose-plus-rules competitors are accurate but scripted. Dominion wins on
  coaching you can feel in the first session, built on a tracking layer that's provably right.

## The first session: golden path and targets
Every change is judged against this walk-through. Nothing in it may get slower or wordier.

| Step | Target |
|---|---|
| Open the app the first time: welcome, privacy promise, 7 safety questions | ≤ 60 s, all yes/no taps |
| Pick an exercise; the setup line is spoken | instant |
| Setup check: "Turn side-on", "Step back", then "Looks good. Aim for N reps." | passes in ≤ 20 s for a reasonable setup |
| Each rep counted aloud; skeleton follows smoothly | glass to glass ≤ 80 ms |
| A fault gets one short cue, coloured on the body, within the rep | ≤ 350 ms after the fault's debounce, at most one per rep |
| The set ends by itself (8 s idle, or the hold ends) | no walking to the phone |
| Spoken review of measured facts, then "How did that feel?" | first word ≤ 1.5 s |
| Rest counts down aloud; the next set starts itself | hands-free |
| After the plan's sets: "That's all 3 sets." Progress line vs last session | one line, true |

## Coaching voice
- A calm expert. Short, positive, specific: "Chest up." not "Your torso angle is excessive."
- Live cues ≤ 8 words. One correction per rep. Safety cues interrupt; nothing else stacks.
- Praise is specific and earned ("Deeper than last time"), never generic filler.
- Numbers are shown, not spoken, except reps and seconds. No degrees in the voice.
- Never blame, never diagnose, never "injury", "rehab", "treat", "pain-free". Pain means stop.
- The model may phrase; every fact it states must be in the prompt (`CoachPrompt`).

## Competitor bar (all must stay true; each is an acceptance test on device)
| From | Dominion's version | Done when |
|---|---|---|
| Kemtai | On-device only, JSON specs | Airplane mode: a full workout works; no video file exists anywhere |
| Kaia | Pre-written live cues; eval gate | A deliberate fault gets the right cue within the rep; `dominion-eval` passes before `validated` |
| Hinge TrueMotion | Range of motion per rep, over time | Review shows "More range than last time"; history chart shows the trend |
| Sword | Conversational coach between sets | Review names the top fault and fatigue ("from rep 6") in two sentences |
| Zenia | The faulty segment is coloured | The torso, not the whole skeleton, turns amber on forward lean |
| Tempo | Tempo, adaptive rest, progression | Rest lengthens after slowed reps; "Today: 3 × N" moves after a clean session |
| QuickPose | Setup and visibility checks | Feet out of frame: "I can't see your feet" within ~1 s |
| Gemini Live builds | Voice control, on device | "Done", "next set", "more time" work from 2 m with music playing, no false triggers |

## Prioritising
Score each candidate: does it (a) make the judge more accurate, (b) make the first session feel more
like a coach, or (c) remove a step for maroof? Ship the best ratio of those to effort. Cut anything
that adds a screen, a setting or a spoken line without moving one of them.

## Writing acceptance criteria
Given / When / Then, including every state (loading, denied, no person, tracking lost, error), the
latency target, the spoken line verbatim, and the DEVICE_TEST step that checks it.

## Later metrics (when there are users)
First-session completion, sets per session, 7-day return, per-fault precision and recall from the eval
harness, and the share of sets with a pain answer (must not rise).
