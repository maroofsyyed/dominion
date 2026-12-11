---
name: design-review
description: Use when building or changing any Dominion screen, overlay, component, cue copy or spoken line, and before merging any UI PR. Holds the design system, the full screen-and-state inventory, and a screenshot review procedure.
---

# Design review

Dominion is used mid-workout, 2–3 m from the phone, sweaty and out of breath. Design for that first.

## Principles
- **Glanceable at 3 m.** The one number that matters (reps or seconds) is huge: `Theme.display(88)`,
  rounded, monospaced digits. Everything else is secondary.
- **Show where, not just what.** Colour the faulty body segment on the skeleton; text is the backup.
- **One message at a time.** Never stack banners. Cues fade after ~3 s.
- **Voice first.** Every important state change is also spoken; mute is one tap.
- **Calm and expert.** Short, positive instructions; no blame, jargon or medical words (see `product-lead`).

## System (only from `App/Dominion/UI/Theme.swift`)
- Colour: `background` black, `surface` 11 % white, `surfaceRaised` 16 %, `textSecondary` 62 %, `accent`
  electric lime (text on it uses `onAccent` black). Severity: info blue, warning amber, critical red,
  always with an icon or label too.
- Type: `display(_)` rounded bold for numbers, `title`, `body`, `caption`, `cue` (30 pt bold),
  `setupLine` (32 pt bold).
- Shape and space: `corner` 20, `padding` 16, capsule buttons, 44 pt minimum touch targets.
- **Text over the camera always sits on `Theme.scrim`** (black 72 %), never directly on video.
- Motion: springs ≤ 0.3 s, `.numericText()` for counters, nothing competing with the camera feed. Every
  animation checks `accessibilityReduceMotion`.
- Contrast: text ≥ 4.5:1, large text and graphics ≥ 3:1. Charts follow the `dataviz` method: one
  measure per axis, one series per chart, the table as the accessible view.
- No new colour, font or radius without adding it to `Theme` first.

## Screen and state inventory (every state must exist and be reviewed)
- **Onboarding:** welcome, questions (Continue disabled until all answered), advice after a yes.
- **Exercise list:** no history; with history ("Last: …", "Today: 3 × N", "Ready for …"); progress
  button; health-answers sheet.
- **Workout:** starting; camera denied (with an Open Settings button); camera failed (with Try again);
  setup (no person, wrong view, too far, cut off, body parts hidden, "Hold still…"); live reps; live hold;
  cue banner (info, warning, critical); tracking lost; record-mode script line; voice-command notice;
  latency HUD on and off.
- **Review sheet:** template text, then model text (sparkles icon); progress headline; pain chips;
  ease-off and stop messages (no "another set" after pain); rest countdown with +15 s; plan line and
  "That's all N sets"; recording status.
- **History:** empty, one session, many sessions, a selected point, discomfort marker.

## Checks for every UI change
1. Layout on iPhone 13 mini (small) and iPhone 16 Pro Max (large) sizes.
2. Dynamic Type at default and `accessibility-extra-extra-extra-large` on non-workout screens: nothing
   clipped or overlapping; the workout screen keeps fixed workout sizes.
3. VoiceOver: every control has a label; decorative charts are hidden behind an equivalent table.
4. Reduce Motion path present in code for every animation.
5. Copy: every visible and spoken string read aloud. Live lines take ≤ 2 s to say.
6. States: none of the inventory above is missing or blank.

## Procedure
Use the `ui-verify` skill to put the app in each state in the Simulator and take screenshots. Open each
screenshot, check it against this file, fix, and re-shoot. List the screenshots in the PR and note
anything that can only be judged on the phone (camera, audio, motion feel) as a DEVICE_TEST step.
Check on a real device at arm's length and at 3 m before calling a design pass done.
