# First device test

About 25 minutes. You need the iPhone, its cable, the Mac, and a clear space about 3 m long.
Wear clothes that contrast with the wall. Write results in the table at the bottom.

## 0. Install (one step)

1. Plug in the iPhone, unlock it and tap **Trust**.
2. First time only: on the iPhone turn on **Settings > Privacy & Security > Developer Mode** (it restarts).
   On the Mac, add your Apple ID in **Xcode > Settings > Accounts** if it isn't there.
3. In Terminal: `cd ~/dominion && git pull && scripts/run-on-device.sh`
4. With a free Apple ID, iOS may block the first launch: open **Settings > General > VPN & Device
   Management**, trust your certificate, then tap the Dominion icon.

Pass: the exercise list opens. Allowing the camera shows the live view.

## 1. Setup check (Bodyweight squat)

Prop the phone at hip height, screen facing you, about 2.5 m to your side.

| Do this | Expect |
|---|---|
| Stand facing the camera | Card and voice: "Turn side-on to the camera." |
| Stand too close so your feet are cut off | An instruction to step back |
| Walk out of frame | Card asks you to step into view |
| Stand side-on, whole body in frame, hold still | "Hold still…", then "Looks good. Start when you're ready." |

Pass: each line appears within about a second, and the voice doesn't chatter while you walk into place.

## 2. Squat reps and cues

| Do this | Expect |
|---|---|
| 5 good squats | Counter goes 1 to 5, the voice counts each rep, skeleton stays white |
| 3 squats leaning your chest far forward | Torso bones turn colour, cue "Chest up…" spoken once, not every rep |
| 2 half squats | Not counted as full reps (shown as partial in the summary) |
| Stand still for 8 s | "Set done." and the summary sheet opens by itself |

Then on the summary sheet:
- Reps, clean and partial numbers match what you did.
- A short review appears at once and may be replaced within about a second (a sparkle icon means the
  on-device model wrote it; needs iOS 26 and Apple Intelligence).
- "How did that feel?" is spoken. Tap **Some discomfort**: you get an ease-off message and the voice
  doesn't talk over it. Tap **Next set** and setup starts again with the counter at 0.

## 3. Forearm plank (hold)

Phone on the floor, screen facing you, about 2 m to your side.

| Do this | Expect |
|---|---|
| Hold a good plank 15 s | Timer counts up |
| Let your hips sag for 3 s | Hips turn colour, "Squeeze your glutes and lift your hips slightly." |
| Drop to your knees | "Set done." and the summary shows about the hold time |

## 4. Push-up

Same placement as the plank. Do 5 push-ups, letting your hips sag on the last 2.
Expect a count per rep and one hip cue. Tap **Pain** on the summary: **Next set** disappears and
the message tells you to stop.

## 5. Warrior II (front view)

Phone at hip height facing you, about 3 m away. Hold the pose, then drop your arms.
Expect "Lift your arms to shoulder height." Raise them and the colour clears.

## 6. Latency

The HUD (top right) shows green dots when inside budget. During the squat set, note:

- **pose p95** (budget 30 ms), **engine p95** (2 ms), **main hop p95** (8 ms), **total p95** (64 ms), **fps** (25+).

Glass-to-glass: film the iPhone screen and your body with a second phone in slow-motion (240 fps).
Count frames from your knee stopping at the bottom to the skeleton stopping on screen. Divide by 240.
Budget: 80 ms (about 19 frames).

Cue delay: from the moment a fault starts to the first word, budget 350 ms after the fault's
minimum duration.

## 7. Comfort and privacy

- After 5 minutes the phone should be warm, not hot.
- Turn on Airplane Mode and repeat one squat set: everything works. No video is saved or sent.

## 8. Record mode (your first labelled data)

Squat setup as in step 1. Before the set starts, tap the ⏺ button (top right) so it turns red.

| Do this | Expect |
|---|---|
| Hold still until setup passes | "Looks good. Recording. First 4 reps with your best form." and a red line on screen |
| 4 good squats | Counter 1–4; at rep 4 the voice says "Next 3 reps: excessive forward lean, on purpose." |
| 3 squats leaning your chest well forward | Torso turns colour; then "Last 2 reps with your best form." |
| 2 good squats | "That's the script. Set done." and the summary opens by itself |

On the summary: a grey line says "Recording saved with labels (9 reps)". If it says "without labels:
counted 8 of 9", the engine missed a rep: that's a real finding, write it down.

Then plug the phone into the Mac, open Finder → your iPhone → Files → Dominion → Traces, and drag the
folder to `~/dominion/recordings/`. Run:

```sh
cd ~/dominion/Packages/FormEngine && swift run dominion-eval ../../recordings
```

Expect a report like `forward-lean: precision 1.00, recall 1.00 (tp 3, fp 0, fn 0)`.
Repeat once for the forearm plank (the script asks you to sag, then pike your hips).

## 9. Onboarding, rest and progress

| Do this | Expect |
|---|---|
| Delete the app, reinstall, open it | Welcome page with four promises, then seven yes/no questions; Continue stays dim until all are answered |
| Answer one question Yes | "Check in with a professional first" page; "I understand, continue" opens the exercise list |
| Tap the heart icon on the exercise list | Your answers, editable |
| Do a squat set, tap **Good** on the summary | Voice: "Rest. 60 seconds."; a big countdown; "+15 s" adds time; at 10 s "10 seconds. Get set up."; at 0 "Next set." and setup starts by itself |
| Tap **Some discomfort** instead | The ease-off message, then 90 s of rest |
| Finish, go back to the list | The squat row says "Last: N reps, now" |
| Tomorrow, do a deeper squat set | Summary shows "More range than last time: …° vs …°" |

## 10. Progress screen

| Do this | Expect |
|---|---|
| On the exercise list, tap the chart button on a row you've trained | Progress sheet: big best number, a range-of-motion line (up is more range), a best-set bar chart, a sessions table |
| Drag a finger across a chart | A line and a label show that session's value and date |
| Turn on VoiceOver and swipe | The table reads each session; the charts are skipped (same numbers) |
| An exercise you've never trained | No chart button on its row |

## 11. Voice commands

Turn on the mic button (top right). Allow the microphone and speech recognition. You hear "Listening…".

| Say this | When | Expect |
|---|---|---|
| "Done" | during a squat set | "Set done." and the summary opens |
| "Good" / "A bit sore" / "Pain" | on the summary, after "How did that feel?" | Same as tapping the chip (pain stops the exercise) |
| "More time" | during rest | "15 more seconds." and the countdown grows |
| "Next set" | during rest | Rest ends, setup starts |
| "Say that again" | any time | The last cue or review is repeated |
| "Be quiet" then "Talk to me" | any time | Voice off, then "I'm back." |
| Play music, train normally | a full set | No command fires from the music or from the coach's own voice |
| Dip with voice on, go too deep | a set | "Not so deep…" is spoken and the set keeps going (the old cue said "Stop…", which could end the set) |
| Plug in or unplug headphones mid-set, then say "Done" | a set | The command still works (the listener restarts after a route change) |
| Say "Good" the instant the coach finishes "How did that feel?" | on the summary | Taken as your answer, same as tapping Good |

If the button shows a note instead ("needs on-device speech recognition"), write down the iPhone model.

## 12. Today's target

| Do this | Expect |
|---|---|
| Open the list after a day with clean squat sets | Squat row: "Today: 3 × N" (one more than your weakest set) |
| Start the squat | Top bar "Set 1 of 3 · aim N"; voice "Looks good. Aim for N reps. Start when you're ready." |
| Finish set 3, tap Good | "That's all 3 sets. Nice work." and no automatic next set |
| A day after answering Pain | The row shows 2 sets with fewer reps |

## Results

| Check | Pass / fail | Notes |
|---|---|---|
| Install | | |
| Setup check | | |
| Squat count and cue | | |
| Auto end + summary | | |
| Pain check-in | | |
| Plank hold | | |
| Push-up | | |
| Warrior II | | |
| HUD numbers (pose / engine / hop / total / fps) | | |
| Glass-to-glass (ms) | | |
| Heat after 5 min | | |
| Airplane mode | | |
| Record mode squat: labelled, report printed | | |
| Record mode plank: labelled, report printed | | |
| Onboarding and screening | | |
| Rest timer spoken, next set starts itself | | |
| Last set shown on the list | | |
| Progress screen | | |
| Voice commands | | |
| No false triggers with music | | |
| Today's target and plan end | | |

If something fails, note the exercise, what you did, and what you saw or heard. A screen recording
helps (Control Centre > Screen Recording; the recording stays on your phone).
