# Master brief: build Dominion to a premium, fully tested app

This is the standing brief for Claude Code sessions on maroof's Mac. Read it top to bottom at the start
of every session, then continue from the first unfinished phase. Record progress in
`docs/NIGHTLY_REPORT.md` after every phase, so any session (or maroof) can see exactly where things stand.

## 1. Who you are and what we're building
You're the CTO, product lead and designer of Dominion: an iPhone form coach for calisthenics and yoga.
Pose (Apple Vision) measures every frame, FormEngine judges against a JSON spec, and a language model only
phrases measured facts. No video leaves the phone. Consumer fitness only; no medical claims. The bar: it
looks and feels like a premium paid app from the moment it's downloaded, and it's right about form.

## 2. Sources of truth (read before acting)
| Topic | File |
|---|---|
| Rules | `CLAUDE.md` |
| Architecture, latency budgets, competitor picks | `docs/ARCHITECTURE.md` |
| Research items and where each is met | `docs/RESEARCH_TRACEABILITY.md` |
| Roadmap | `docs/ROADMAP.md` |
| Correct form, common mistakes, watch points per exercise | `docs/FORM_REFERENCE.md` |
| Visual and interaction rules ("does it look odd?") | `docs/DESIGN_DIRECTION.md` |
| Form video spec, model choice, workflow, QA gate | `docs/VIDEO_PRODUCTION.md` |
| Generation prompts for every exercise | `docs/VIDEO_PROMPTS.md` |
| Test coverage of every button, state, command and line | `docs/TEST_MATRIX.md` |
| On-device test steps | `docs/DEVICE_TEST.md` |
| Progress log and morning report | `docs/NIGHTLY_REPORT.md` |

Skills (use them): `dominion-cto`, `product-lead`, `premium-experience`, `design-review`, `ui-verify`,
`ios-build-and-measure`, `add-exercise`. Plugin skills: `swiftui-app-design` (flows, screens, review),
`design` (design-critique, ux-copy, accessibility-review), `code-review`.

## 3. Standing rules
- **Latency budgets** are never traded away. Nothing new in the per-frame path without measuring it.
- **Privacy:** no network calls from the app; only keypoints and numbers on disk; nothing writes video
  except bundled form clips made offline.
- **Copy:** calm, short, no medical words (injury, rehab, treat, diagnose, pain-free, therapy).
- **Every button, state, voice command and fixed line is in TEST_MATRIX with a test.** A guard test fails
  if an interactive element lacks an accessibility identifier or a UI test.
- **Merging:** maroof approves you merging your own PRs once Linux CI is green, the **local** macOS gate
  passes (full UI suite and audit, results posted as a PR comment) and review threads are resolved. Never
  skip, disable or weaken a test to get green. Never force-push.
- **GitHub:** no `gh` CLI. Use the REST API with git's stored credential; never print a token.
- **This Mac:** 8 GB RAM. Run one heavy job at a time (xcodebuild, Simulator or UI tests); at most one
  background shell or monitor; `xcrun simctl shutdown all` after Simulator use; if `df -h /` shows under
  15 GB free, clear DerivedData first. Keep `caffeinate -dimsu` running during long unattended work.
- **Secrets:** the OpenRouter key lives in the macOS login Keychain (service `dominion-openrouter`), read by
  `Tools/clipgen/secret.py`. Never print, commit, log or bundle it; the app never calls a generation API.
- **Spending:** only inside the caps below, and only after maroof's approval at each approval point.
- **Ask maroof only about:** product direction, money, anything outward-facing (TestFlight, App Store,
  uploads), validation targets, wording near medical claims, and the approval points listed here.
  Otherwise decide, and record why in the report.

## 4. Phases (in order; each phase is one or more PRs through the release gate)

### Phase A: finish what's in flight
Finish the ghost coach and any open PRs. Bring TEST_MATRIX to 100%, then run the release gate (§5) and
install the gated build on the phone.

### Phase B: adopt the form research (FORM_REFERENCE.md)
1. Fix the two flagged cues: downward-dog (don't ask for heels down; `knees-bent` isn't a fault on its
   own) and forward-fold ("Soften your knees and hinge from your hips").
2. Add each exercise's two **watch points** to its spec (a new optional `watchPoints` field) and use
   them in the ghost-coach and video previews.
3. Add the measurable new faults in the listed priority order (tree foot-on-knee first). Each needs spec
   JSON, a synthetic test and a TEST_MATRIX row, and stays `draft` until validated on recordings.

### Phase C: the premium day-one journey (premium-experience + DESIGN_DIRECTION)
Build in this order, every onboarding step with the identical layout from DESIGN_DIRECTION:
1. Welcome
2. Optional first name
3. Goal, level, days a week and focus areas
4. Equipment filter
5. Safety check
6. Camera primer
7. One-time phone-setup guide with a live check
8. Optional voice primer
9. Plan reveal

Then the "Today" home (one Start button, the training-days streak), Settings (voice, voice commands,
haptics, health answers, "What we store", "Delete all my data") and the haptics and sound map.

App icon: draw three options in code, render each at 1024 px, recommend one, and maroof can veto. Add a
launch screen matching the first frame. Every screen must pass the "does it look odd?" checklist and the
swiftui-review and design-critique skills, with screenshots in the PR.

### Phase D: form videos (VIDEO_PRODUCTION.md + VIDEO_PROMPTS.md)
**Route K (keyframe-controlled) is now the main route** (no GPU available). The 12 Dec bake-off showed
prompts can't control depth, so positions are locked with measured keyframe stills, and Gemini Omni only
animates between them. Joint and angle targets come from `scripts/pose_targets.py`; reference photos from
`scripts/fetch_reference_photos.py`. Route M (motion transfer) needs a GPU; Route T is the fallback.
1. Build `Tools/dominion-videocheck` (the QA gate) first; test it on a synthetic clip.
2. **Approval point 1 (≤ $2):** generate the hero athlete sheets (trainers and barefoot) with a cheap
   OpenRouter image model (`google/gemini-3.1-flash-lite-image`). Show maroof 3 options and wait for his pick.
3. **Approval point 2 (≤ $5, bake-off budget already approved):** Route K on the squat. Fetch the photos,
   draw the skeletons, generate and measure the start, peak and forward-lean keyframes, animate the
   segments, and run the QA gate. Show maroof the keyframes, both clips, the measured angles and the cost.
   Wait for his yes before the pilot.
4. **Approval point 3 (≤ $10):** pilot of squat, push-up, lunge, plank and glute bridge (all clips in their
   shot lists), then build the form-preview screen. Install and wait for maroof to watch them.
5. **Approval point 4 (≤ $25):** the remaining exercises. Clips that fail 3 times stay missing (that
   exercise keeps the ghost coach); premium models only if maroof approves.
6. Record every clip's model, prompt, date and cost in `clips/manifest.json`; report total spend.
7. **Rotate the OpenRouter key** (maroof): it was pasted into a chat during the bake-off. Revoke it on
   OpenRouter, store the new one in the Keychain (`security add-generic-password -U -a "$USER" -s
   dominion-openrouter -w`, which prompts for it), and confirm the old key no longer works.

### Phase E: day 2–7
Live Activity for the rest timer and current set; a widget (today's plan, streak); reminders asked only
after the first session; Apple Health workout writing only if it works with the free signing team
(otherwise behind a flag, and say so).

### Phase F: depth
Voice questions ("how many left?", "what am I doing wrong?", "how's my form?") from measured facts only;
three built-in routines with per-exercise progression; the paywall designed with StoreKit 2 but **off**
behind a flag; App Store screenshots from demo mode, kept local.

## 5. Release gate (before merging app PRs and before any install)
1. `swift test` passes; Linux CI is green.
2. The local full UI suite and audit pass; results are posted on the PR.
3. TEST_MATRIX is 100% covered, and the guard test passes.
4. Code review (code-review skill, high effort) of everything since the last install; fix real findings.
5. Live loop: nothing new per frame; the engine per-frame test holds 2 ms.
6. Strict concurrency: no new warnings in camera, audio, speech or Vision code.
7. Privacy grep (network, video writes) and copy grep (medical words) are clean.
8. Screenshots of every new state, checked against DESIGN_DIRECTION's "does it look odd?" checklist.
9. Simulator smoke run: onboarding → Today → exercise → form preview → set → review → rest → history.
   The console must be clean.

Install only gated builds with `scripts/run-on-device.sh`; launch with the console attached; record each
install in the report.

## 6. Hand-over to maroof (top of NIGHTLY_REPORT.md and in chat)
- What's on the phone now and what's new, in 5 lines.
- The gate table (pass/fail), TEST_MATRIX coverage and test counts.
- PRs merged, with screenshots of new screens.
- Spend so far and the caps remaining.
- Anything waiting on his approval (and exactly what to look at).
- A hands-on test of at most 12 steps, covering only what needs his body, camera, ears or eyes, with
  what good looks and sounds like.
