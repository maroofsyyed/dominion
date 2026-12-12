# Design direction: how Dominion should look and feel

The visual and interaction rules that make Dominion feel like a premium paid app and never "off".
Works with the skills `premium-experience` (journey), `design-review` (system and states) and
`product-lead` (voice). When this file and a skill disagree, fix the skill.

## The feeling
**Calm, expert, quietly confident.** A private coach in a dark, well-lit studio: no shouting, no
confetti, no clutter. Every screen has one job; the next step is always obvious.

References for the bar (study patterns, never copy assets): Apple Fitness+ (clarity, motion, summary
screens), Ladder (coach-led, plan-first Today screen), Oura (calm data, generous space), Headspace
(gentle onboarding). Apple's Human Interface Guidelines are the baseline: dark mode, typography,
workouts, Live Activities.

## Grounding from Apple's guidelines (Workouts, Dark Mode, Live Activities)
- **Legible in motion:** large type, high contrast, most important number most prominent.
- **No distractions during a workout:** only what matters now (count, cue, time).
- **An active workout looks distinct** from browsing screens.
- **Controls easy to find and tap**, with clear feedback when a session starts and stops.
- **A summary at the end** confirms what happened.
- **Discard extremely brief sessions** (a set under a few seconds isn't saved as a workout).
- **Contrast at least 4.5:1** for text. **Darken bright imagery** inside dark UI so it doesn't glow:
  this is why our videos use a graphite set.
- **Live Activities** must read well in Dark Mode, on the Always-On display, and in StandBy Night
  Mode (red tint).

## Visual system (all values live in `App/Dominion/UI/Theme.swift`)
- **Colour:** near-black background; two raised surfaces; one accent, electric lime, used sparingly for
  the primary action, progress and "good". Severity colours (blue info, amber warning, red critical)
  only for form feedback, always with an icon or word. **No gradients behind text, no second accent.**
- **Type:** SF Pro Rounded. One display size for the hero number of each screen; title, body and
  caption below it. Numbers use monospaced digits. **Never more than three sizes on one screen.**
- **Space:** 16 pt base padding, 20 pt corners, generous vertical rhythm (24–32 pt between sections).
  When in doubt, remove an element rather than shrink it.
- **Imagery:** our athlete in the graphite studio (form videos, welcome) and our ghost-coach figure.
  No stock photos, no illustrations in a different style, no emoji in the UI.
- **Icons:** SF Symbols only, one weight (semibold), filled variants for selected states.

## Motion
- Springs ≤ 0.35 s; transitions hand off related elements (a card expands into its screen).
- Numbers count with `.numericText()`; the rep counter is the most alive thing on screen.
- Video previews fade in from the start frame (no pop), and loop without a visible seam.
- Reduce Motion: cross-fades and stills. Never animate behind live camera text.

## Video inside the UI (form previews and welcome)
- Full-bleed 9:16 on the preview screen, corners matching the device; a soft dark gradient only at the
  bottom where captions sit (captions always on `Theme.scrim`, never on bare video).
- Our skeleton overlay draws on the video from the clip's keypoints: white bones, lime joints, the faulty
  segment amber on mistake cards. The same overlay code as the live workout, so the preview and the
  real session look like one product.
- Captions: ✓ watch points in lime, ✕ mistake in amber with the fix underneath; two lines maximum,
  `Theme.title`.
- Controls: a single "Got it" capsule at the bottom; a small replay button; the mute state follows the
  workout. No scrubber, no playback chrome: it's a demonstration, not a video player.
- Loading: show the start frame instantly (bundled poster image), then play.

## Screen rules (the "does it look odd?" checklist)
Reject a screen if any of these is true:
1. More than one primary button, or the primary action isn't the most prominent thing.
2. More than three type sizes, or text smaller than `caption` anywhere a person reads mid-exercise.
3. Any text directly on video or camera without the scrim.
4. A colour that isn't a Theme token, or lime used for more than one kind of thing on the screen.
5. Anything misaligned to the 16 pt grid, uneven corner radii, or a stray divider.
6. An empty, loading or error state that's blank or a bare spinner.
7. Mixed imagery styles (stock photo next to our athlete, or an illustration next to the ghost coach).
8. Copy longer than it needs to be, generic ("Let's get started on your journey"), or anything medical.
9. A sheet or alert where an inline change would do.
10. Different spacing or headers on screens that are siblings (all onboarding steps share one layout).

## Copy voice (on screen and spoken)
Short, warm, specific, second person. Verbs first. "Prop your phone at hip height." "Nice depth." "Let's go."
No exclamation marks except "Target hit". No jargon, no blame, no medical words. Numbers on screen; in the
voice, only reps and seconds.

## Onboarding layout (every step identical in structure)
Top: a thin progress bar (lime fill). Middle: one large title (two lines max), one line of supporting text,
then the content (cards, choices or a video). Bottom: one primary capsule button, plus "Skip" only where
the step is optional. Choice cards: full-width, 72 pt tall, SF Symbol on the left, title and one-line
detail, lime border when selected.
