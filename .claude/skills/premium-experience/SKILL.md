---
name: premium-experience
description: Use when designing or building anything a user sees from the App Store page to their first week: icon, launch, onboarding, home, workout, review, progress, settings, notifications, widgets, Live Activities, Health, paywall. Sets the bar for Dominion to look and feel like a premium paid iPhone app, and the order to build it in.
---

# Premium experience: from download to day 7

Dominion should feel like a paid app the moment it opens: calm, confident, fast, and personal. The
reference bar is Apple Fitness+, Ladder, Future, Oura and Headspace, not a demo. Use with
`design-review` (system and states), `product-lead` (voice and golden path) and `ui-verify` (screenshots).

## What "premium" means here (check every screen against it)
1. **One idea per screen.** Big type, generous space, one primary action. No clutter, no dense lists on
   first run.
2. **Personal from the first minute.** Use what the person told us ("Build strength, 3 days a week")
   in the very next screen and on Home.
3. **Motion with intent.** Screens hand off with matched geometry; numbers count up; nothing bounces for
   decoration. Springs ≤ 0.35 s. Reduce Motion gives cross-fades.
4. **Haptics and sound as feedback, not noise.** A consistent map (below). A haptics toggle in Settings.
5. **Never a blank or spinner-only state.** Empty states teach; loading shows the shape of what's coming.
6. **Native and accessible.** SF Pro Rounded, SF Symbols, Dynamic Type outside the workout screen,
   VoiceOver, 44 pt targets, dark-first. No custom UI that fights iOS.
7. **Earned trust.** Privacy promise in words a person reads ("Video never leaves your phone"), the
   camera permission asked only after we've shown why, and no medical claims anywhere.

## The journey (build in this order)
| # | Moment | Premium version |
|---|---|---|
| 1 | App icon and launch | A bold, simple mark (lime on near-black) at every size; the launch screen matches the first frame of the app, so there's no flash |
| 2 | Welcome | Full-bleed motion: the ghost-coach figure doing a clean squat with live joint lines; "Your form coach. Out loud, in real time." One button |
| 3 | Personalise (≤ 4 taps) | Goal (strength, mobility, both), level (new, regular, advanced), days a week, focus areas. Each a large tappable card. Feeds Progression and the first plan |
| 4 | Safety check | The 7 `SafetyGuard` questions as calm yes/no cards; the advice screen when needed |
| 5 | Camera primer | Why we need the camera, a 3-step "prop the phone, step back, side-on" illustration, then the system permission. Denied state has a clear way back |
| 6 | First workout | A short guided "First session" (3 exercises, 2 sets each) from their answers, with the ghost coach and the set flow (target, countdown, bonus, clean streak) |
| 7 | First-session reveal | A summary moment: reps, best clean streak, the fault we'll work on, range baseline. "Your baseline is set." Share-free, private |
| 8 | Home ("Today") | Today's plan card with one Start button, streak of training days, last session's highlight, quick access to Progress. Not an exercise catalogue first |
| 9 | Progress | Per-exercise range and reps charts (exists), plus weekly volume and clean-rep rate |
| 10 | Settings | Voice (on, mute, voice commands), haptics, units, health answers, privacy ("What we store": numbers only, delete all data), about. Version and build in the footer |
| 11 | Day 2–7 | Optional reminders on their chosen days (ask after the first session, never at first launch); a widget with today's plan and training streak; rest timer as a Live Activity on the Lock Screen and Dynamic Island |
| 12 | Paywall (designed, OFF) | Build the screen and StoreKit 2 plumbing behind a flag. Pricing, trial, what's free: **maroof decides**. Never shipped until he does |

## Before the first workout: everything a new user meets, in order
No account and no sign-up: Dominion works fully on the phone, so a sign-up screen would only add a step
and a privacy question. Add "Sign in with Apple" only when sync or subscriptions need it (maroof decides).
1. **Welcome** with the ghost coach doing a clean rep, and the promise in one line.
2. **Name** (optional, first name only, used in spoken praise: "Nice set, Maroof").
3. **Goal, level, days a week, focus areas**: large cards, ≤ 4 taps in total.
4. **Equipment**: none / pull-up bar / dip bars / mat. Hides exercises the person can't do.
5. **Safety check**: the 7 `SafetyGuard` questions, and the advice screen when needed.
6. **Camera primer**, then the system camera permission; denied state with Open Settings.
7. **Set up your phone**: a 3-step illustrated guide (hip height, 2.5 m away, side-on), then a live
   setup check that turns green: the person learns the setup once, before any exercise.
8. **Voice primer** (optional): how voice commands work, then the microphone and speech permissions only
   if they turn them on. Skippable.
9. **Plan reveal**: "Your first session: 3 exercises, about 12 minutes", built from steps 3–4.
10. **Form preview before every new exercise**: the ghost coach plays one clean rep full screen with the
    two things to watch ("Chest up", "Knees track over toes"), then "Got it". Say "show me" any time to
    see it again. A real coach video replaces the figure later, only after it passes `dominion-eval`.
Never ask for notifications, Health or reminders before the first session is done.

## Haptics and sound map
| Event | Haptic | Sound |
|---|---|---|
| Clean rep counted | light impact | soft tick (optional) |
| Fault cue | warning notification | none (the voice speaks) |
| Target hit | success notification | short chime |
| Bonus rep | light impact | higher tick |
| Rest 10 s left / rest over | rigid impact / success | none / chime |
| Personal best | success | the chime, twice |
Haptics need the phone in hand or on a hard surface; the voice is still the primary channel.

## Apple platform features (each optional, private, opt-in)
- **Live Activity** for the rest timer and the current set (ActivityKit). No network.
- **Widget** (WidgetKit): today's plan and training streak.
- **Apple Health**: write completed workouts (type, duration, energy estimate only if we can justify it).
  Never read health data we don't need. Check the capability works with maroof's signing team; if it
  needs the paid Developer Program, keep it behind a flag and say so.
- **Notifications**: only reminders the person chose. Ask after the first session.
- **App Shortcuts / Siri**: "Start my workout in Dominion."

## Brand and copy
- Name: Dominion. Voice: calm expert, short and positive. "Let's go" over "Let's get started on your journey".
- Colour stays dark-first with the lime accent; one new token at most per feature, added to `Theme`.
- App Store assets later: 6.9" and 6.5" screenshots from demo mode with captions, plus a 15 s preview
  video recorded from the demo. Outward-facing: maroof approves before anything is uploaded.

## Done means
Every journey step has its screens and states in `ui-verify` screenshots, passes `design-review`, and a
first-time user can go from opening the app to finishing their first set in under 3 minutes without
reading anything twice.
