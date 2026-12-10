---
name: design-review
description: Use when building or changing any Dominion screen, overlay, cue copy or spoken line.
---

# Design review

Dominion is used mid-workout, 2–3 m from the phone, often sweaty and out of breath. Design for that.

- **Glanceable at 3 m:** the one number that matters (reps or seconds) is huge (≥ 80 pt, rounded,
  monospaced digits). Everything else is secondary.
- **Show where, not just what:** colour the faulty body segment on the skeleton; text is a backup.
- **One message at a time:** never stack banners; cues fade after ~3 s.
- **Voice first:** every important state change is also spoken; mute is one tap.
- **Calm, expert tone:** short, positive instructions ("Chest up"), no blame, no jargon, no medical words.
- **System:** colours, type and spacing only from `Theme.swift`; dark UI; SF Symbols; respect Dynamic Type
  for non-workout screens and VoiceOver labels on controls.
- **Motion:** springs ≤ 0.3 s, numeric content transitions for counters; nothing that competes with the
  camera feed.
- **States:** design loading, camera denied, no person, setup issues, tracking lost and review.
- Check on a real device at arm's length and at 3 m before calling it done.
