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

If something fails, note the exercise, what you did, and what you saw or heard. A screen recording
helps (Control Centre > Screen Recording; the recording stays on your phone).
