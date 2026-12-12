# Form video prompts: every exercise

Ready-to-use generation prompts for the form previews. Form content comes from `FORM_REFERENCE.md`;
the clip spec, model choice, workflow and QA gate are in `VIDEO_PRODUCTION.md`; the look follows
`DESIGN_DIRECTION.md`. **Assemble each prompt exactly as below**, so every clip shares the same
athlete, set and camera and the library looks like one product.

## Shared blocks

**HERO (image prompt, generated once, approved by maroof, then used as the reference for every clip)**
```
Photorealistic studio photograph, three views on one sheet (front, side profile, three-quarter) of the same
adult athlete: athletic but natural build, calm focused expression, short neat hair, no jewellery. Fitted
light heather-grey long-sleeve top, black full-length leggings with one thin lime-green (#C7FF3D) line down
the outer leg, {barefoot}. Deep graphite studio, walls and matte floor in dark charcoal (#1C1C1C to #2A2A2A),
soft overhead key light, subtle cool rim light separating the body from the background. Neutral standing
pose, arms relaxed. No logos, no text, no props, no other people. Sharp focus, natural skin texture.
```
Make one hero barefoot (yoga) and one in plain black trainers (calisthenics): the same person and outfit.

**CAMERA_SIDE** `Static camera, true side profile of the athlete, lens at hip height, the athlete facing
frame-right.`
**CAMERA_FRONT** `Static camera, straight-on front view, lens at hip height, the athlete facing the camera.`

**LOOK** `The athlete from the reference images, same outfit, in the deep graphite studio with a matte
floor, soft overhead light and a subtle cool rim light. Vertical 9:16, whole body in frame with space around
the hands and feet, real-time speed, controlled tempo, seamless loop that starts and ends in the same pose.`

**END** `No text, no logos, no music, no other people, no camera movement, no cuts.`

**NEGATIVE** `extra limbs, extra fingers, deformed hands or feet, morphing body, sliding or floating feet,
camera shake, zoom, cropped feet or hands, text, watermark, mirror, slow motion, fast motion, cartoon`

**KEYFRAME (image prompt; Route K, main route).** Attach three images in this order: (1) the hero sheet,
(2) the drawn skeleton for this keyframe, (3) the reference photo if one exists.
```
Create one photorealistic still. Image 1 is the athlete: copy her face, hair, build, outfit (light grey top,
black leggings with the thin lime line, {footwear}) and the deep graphite studio and lighting exactly.
Image 2 is a pose skeleton: place her body in EXACTLY this position, matching every joint and every angle
(white lines are limbs, lime dots are joints). Image 3, if present, is a different person shown only to
illustrate the exercise; do not copy that person, their clothes or their room.
{CAMERA} Vertical 9:16, whole body in frame with space around the hands and feet.
Position: {exercise}, {keyframe: start | bottom of the rep | hold | mistake: <mistake>}. {key positions in plain
words from the targets, e.g. "the hip crease is just below the top of the knee, knee angle about 75 degrees,
torso leaning about 35 degrees forward, heels flat, knees over the toes"}.
No text, no numbers, no skeleton lines visible in the final image.
```

**SEGMENT (video prompt; Route K).** First frame and last frame are the measured keyframe stills.
```
{CAMERA} {LOOK} The athlete moves smoothly from the first frame to the last frame in one continuous,
controlled motion over {2 | 1.5} seconds, {lowering into | rising out of} the {exercise}, keeping the same
form throughout: {key positions}. The body path stays natural; feet stay planted exactly where they are.
{END}
```

**START POSE (image prompt per exercise; Route T only, used as the first AND last frame)**
`{CAMERA} {LOOK, without the motion sentences} The athlete holds the start position: {start pose}. {END}`

**CORRECT CLIP** `{CAMERA} {LOOK} The athlete performs ONE {exercise} {rep | 4-second hold} with
excellent form: {correct}. Key positions: {key positions in plain words, from the targets below}. {END}`

Key positions are written as body landmarks first and angles second, because video models follow
landmarks better than numbers, for example: "at the bottom, the hip crease is just below the top of the knee
(knee angle about 75 degrees); the torso leans less than 45 degrees from vertical; the heels stay down".

**MISTAKE CLIP** `{CAMERA} {LOOK} The athlete performs ONE {exercise} {rep | hold} with exactly one
mistake: {mistake}. Everything else stays correct and identical to good form. The mistake is clearly
visible but realistic, not exaggerated. {END}`

### Fully assembled example: squat, correct clip
```
Static camera, true side profile of the athlete, lens at hip height, the athlete facing frame-right. The
athlete from the reference images, same outfit, in the deep graphite studio with a matte floor, soft overhead
light and a subtle cool rim light. Vertical 9:16, whole body in frame with space around the hands and feet,
real-time speed, controlled tempo, seamless loop that starts and ends in the same pose. The athlete performs
ONE bodyweight squat rep with excellent form: from standing, hips move back and down for about two seconds
until the thighs are about parallel to the floor, chest stays proud and upright, knees travel in line with
the toes, whole feet stay flat, then drive up in about one second to standing tall. No text, no logos, no
music, no other people, no camera movement, no cuts.
```

---

## Calisthenics (trainers hero)

### squat: Bodyweight squat
- **Camera:** side · **Equipment:** none
- **Start pose:** standing tall, feet slightly wider than hip-width, toes turned slightly out, arms extended
  forward at chest height.
- **Arms (every squat KEYFRAME and SEGMENT prompt):** "arms stay extended forward at chest height the whole
  time". The keyframe measurer and the QA gate check it: wrists within 10% of body height of the shoulders.
- **Correct:** hips move back and down for about two seconds until the thighs are about parallel to the
  floor; chest proud; knees in line with the toes; feet flat; drive up in one second to standing tall.
- **Mistake `forward-lean`:** on the way down the chest drops forward, so the torso leans far over the
  thighs at the bottom.
- **Mistake partial rep:** the athlete only bends to a quarter squat, thighs well above parallel, then stands.

### squat-front: Bodyweight squat (front view)
- **Camera:** front · **Equipment:** none
- **Start pose:** as for the squat, seen from the front.
- **Correct:** as for the squat; from the front the knees track straight over the toes and the hips stay centred.
- **Mistake `knee-valgus`:** at the bottom and on the way up, both knees cave inward toward each other.
- **Mistake `lateral-shift`:** the hips shift clearly toward one side during the squat.

### push-up: Push-up
- **Camera:** side · **Equipment:** none
- **Start pose:** high plank, hands under the shoulders, arms straight, one straight line from head to heels.
- **Correct:** lower for about two seconds until the chest is just above the floor, elbows angled back about
  45 degrees, body in one straight line, then press up in one second.
- **Mistake `hip-sag`:** the hips sag toward the floor so the lower back dips throughout the rep.
- **Mistake `hip-pike`:** the hips are raised high above the shoulder-heel line throughout the rep.

### knee-push-up: Knee push-up
- **Camera:** side · **Equipment:** yoga mat
- **Start pose:** knees on the mat, feet lifted, hands under the shoulders, one straight line from knees to head.
- **Correct:** lower the chest to just above the mat in two seconds keeping the knees-to-head line, press up in one second.
- **Mistake `hip-sag`:** the hips sag so the body bends at the waist.
- **Mistake `hip-pike`:** the hips are pushed up and back, bending at the hips.

### lunge: Reverse lunge
- **Camera:** side · **Equipment:** none
- **Start pose:** standing tall, feet hip-width, hands on hips.
- **Correct:** step one foot back and lower in two seconds until both knees are about 90 degrees, the back
  knee just above the floor, torso upright, front knee over the ankle; drive through the front foot back to standing.
- **Mistake `forward-lean`:** the torso folds forward over the front thigh at the bottom.
- **Mistake `too-deep`:** the back knee drops all the way and taps the floor hard.

### plank: Forearm plank
- **Camera:** side · **Equipment:** yoga mat · **Hold**
- **Start pose:** forearm plank, elbows under the shoulders, one straight line from head to heels, neck neutral.
- **Correct:** hold perfectly still for four seconds with steady breathing, hips level with the shoulders.
- **Mistake `hip-sag`:** the hips sink toward the floor during the hold.
- **Mistake `hip-pike`:** the hips are held high in an inverted V.

### glute-bridge: Glute bridge
- **Camera:** side · **Equipment:** yoga mat
- **Start pose:** lying on the back, knees bent about 90 degrees, feet flat hip-width, arms by the sides.
- **Correct:** drive through the heels, lift the hips in about one second until shoulders, hips and knees
  form a straight line, pause, lower in two seconds.
- **Mistake `feet-too-far`:** the feet are placed far from the hips, so the knees are nearly straight and
  the lift is small.
- **Mistake `feet-too-close`:** the heels are right under the hips, the knees sharply bent and pushed forward.

### pull-up: Pull-up
- **Camera:** front · **Equipment:** pull-up bar
- **Start pose:** hanging from the bar, hands slightly wider than the shoulders, arms straight, body still.
- **Correct:** pull up in about one second until the chin clears the bar, body steady without swinging,
  lower in two seconds to straight arms.
- **Mistake `chin-below-bar`:** the athlete pulls only until the chin is below the bar, then lowers.

### dip: Parallel bar dip
- **Camera:** side · **Equipment:** parallel dip bars
- **Start pose:** supported on straight arms between the bars, shoulders down, legs together and slightly bent.
- **Correct:** lower in two seconds until the elbows are about 90 degrees with a slight forward lean,
  shoulders down, press back to straight arms.
- **Mistake `forward-lean`:** the torso pitches far forward, nearly horizontal, at the bottom.
- **Mistake `too-deep`:** the athlete sinks until the shoulders drop well below the elbows. Shown only as
  "avoid"; never an instruction.

### pike-push-up: Pike push-up
- **Camera:** side · **Equipment:** yoga mat
- **Start pose:** inverted V, hips high, hands shoulder-width, legs nearly straight, head between the arms.
- **Correct:** bend the elbows to lower the top of the head toward the floor between the hands in two
  seconds, hips stay high, press back up.
- **Mistake `hips-low`:** the hips sit low, so the body looks more like a sloped push-up.

### hollow-hold: Hollow body hold
- **Camera:** side · **Equipment:** yoga mat · **Hold**
- **Start pose:** lying on the back, lower back pressed into the mat.
- **Correct:** shoulder blades and legs lift off the mat in a shallow banana shape, arms reaching overhead,
  legs straight and low; hold still four seconds.
- **Mistake `shoulders-down`:** the head and shoulders rest on the mat while the legs are lifted.
- **Mistake `legs-high`:** the legs point up steeply, close to vertical.

### inverted-row: Inverted row
- **Camera:** side · **Equipment:** low horizontal bar at waist height
- **Start pose:** hanging under the bar with straight arms, heels on the floor, body straight like a plank.
- **Correct:** pull the middle of the chest to the bar in one second, body rigid, lower in two seconds to straight arms.
- **Mistake `hip-sag`:** the hips sag so the body bends at the waist.
- **Mistake partial rep:** the athlete pulls only halfway; the chest stays far from the bar.

### side-plank: Side plank
- **Camera:** front (the athlete's body facing the camera) · **Equipment:** yoga mat · **Hold**
- **Start pose:** on one forearm, elbow under the shoulder, feet stacked, body in one straight line, top arm on the hip.
- **Correct:** hold still four seconds with the hips lifted in line with the shoulders and feet.
- **Mistake `hip-drop`:** the hips sag toward the floor.

### wall-sit: Wall sit
- **Camera:** side · **Equipment:** plain graphite wall · **Hold**
- **Start pose:** back flat against the wall, thighs parallel to the floor, knees over the ankles, arms relaxed.
- **Correct:** hold still four seconds in that position.
- **Mistake `too-high`:** the hips stay well above the knees, a shallow sit.
- **Mistake `too-low`:** the hips sink below the knees.

### good-morning: Bodyweight good morning
- **Camera:** side · **Equipment:** none
- **Start pose:** standing, feet hip-width, knees soft, hands lightly behind the head, elbows wide.
- **Correct:** push the hips back with a flat back until the torso is nearly parallel to the floor in two
  seconds, head in line with the spine, return by driving the hips forward.
- **Mistake `squatting`:** the knees bend deeply so it turns into a squat instead of a hip hinge.

---

## Yoga (barefoot hero)

### mountain: Mountain pose
- **Camera:** front · **Equipment:** yoga mat · **Hold**
- **Start pose:** standing tall, feet hip-width and parallel, arms by the sides, palms forward.
- **Correct:** hold four seconds: weight even, shoulders level, back and down, crown lifting, calm breathing.
- **Mistake `shoulders-uneven`:** one shoulder sits noticeably higher than the other.
- **Mistake `hips-uneven`:** weight shifted onto one leg so one hip is higher.

### tree: Tree pose
- **Camera:** front · **Equipment:** yoga mat · **Hold**
- **Start pose:** standing on the left leg, right foot pressed to the inner left thigh above the knee, hands
  at the chest in prayer.
- **Correct:** hold four seconds, hips level, torso tall, the standing knee and foot facing forward.
- **Mistake `torso-lean`:** the torso leans to the side of the standing leg.
- **Mistake `hip-hike`:** the hip of the lifted leg rises higher than the other.

### warrior-2: Warrior II
- **Camera:** front · **Equipment:** yoga mat · **Hold**
- **Start pose:** wide stance, front foot pointing to the side, front knee bent over the ankle, back leg
  straight, arms out parallel to the floor, torso centred.
- **Correct:** hold four seconds with the thigh moving toward parallel, arms level, gaze over the front hand.
- **Mistake `knee-past`:** the front knee pushes far past the ankle.
- **Mistake `arms-drop`:** the arms sag below shoulder height.

### warrior-1: Warrior I
- **Camera:** side · **Equipment:** yoga mat · **Hold**
- **Start pose:** long stance, front knee bent over the ankle, back leg straight with the heel grounded at
  an angle, hips square, arms straight overhead.
- **Correct:** hold four seconds, front knee toward 90 degrees, arms reaching up, shoulders down.
- **Mistake `shallow-knee`:** the front knee is only slightly bent.
- **Mistake `arms-forward`:** the arms reach forward at shoulder height instead of overhead.

### triangle: Triangle pose
- **Camera:** front · **Equipment:** yoga mat · **Hold**
- **Start pose:** wide stance, front leg straight, torso extended sideways over the front leg, bottom hand
  on the shin, top arm reaching up, arms in one vertical line.
- **Correct:** hold four seconds with the chest open and the arms stacked.
- **Mistake `front-knee-bent`:** the front knee is clearly bent.
- **Mistake `arms-not-stacked`:** the top arm drifts forward, out of the vertical line.

### downward-dog: Downward-facing dog
- **Camera:** side · **Equipment:** yoga mat · **Hold**
- **Start pose:** inverted V, hands shoulder-width, hips high and back, knees slightly bent, heels reaching
  toward the mat but lifted.
- **Correct:** hold four seconds with the arms and back in one long line, shoulders away from the ears.
  (Bent knees and lifted heels are correct here.)
- **Mistake `shoulders-closed`:** the upper back rounds and the shoulders hunch toward the ears.

### cobra: Cobra
- **Camera:** side · **Equipment:** yoga mat · **Hold**
- **Start pose:** lying on the front, hands under the shoulders, elbows bent close to the ribs.
- **Correct:** lift the chest using the back, elbows stay bent and close in, shoulders away from the ears,
  neck long; hold four seconds.
- **Mistake `locked-elbows`:** the arms push fully straight with the elbows locked.
- **Mistake `over-arch`:** a deep backbend with the head thrown back.

### chair: Chair pose
- **Camera:** side · **Equipment:** yoga mat · **Hold**
- **Start pose:** feet together, knees bent, hips back and down as if sitting, arms reaching up alongside the ears.
- **Correct:** hold four seconds, weight in the heels, chest lifted, gaze forward.
- **Mistake `too-high`:** the knees are only slightly bent.
- **Mistake `chest-down`:** the chest folds down toward the thighs.

### boat: Boat pose
- **Camera:** side · **Equipment:** yoga mat · **Hold**
- **Start pose:** seated on the sit bones, knees bent, shins lifted parallel to the floor, arms reaching
  forward, spine long.
- **Correct:** hold four seconds with a long spine and steady balance.
- **Mistake `leaning-back`:** the torso leans far back, close to lying down.

### bridge-pose: Bridge pose
- **Camera:** side · **Equipment:** yoga mat · **Hold**
- **Start pose:** lying on the back, knees bent, feet hip-width close to the hips, knees over the ankles.
- **Correct:** lift the hips high and hold four seconds, shoulders grounded, knees over the ankles.
- **Mistake `hips-low`:** the hips lift only slightly off the mat.

### forward-fold: Standing forward fold
- **Camera:** side · **Equipment:** yoga mat · **Hold**
- **Start pose:** standing, feet hip-width.
- **Correct:** hinge from the hips with the knees softly bent, torso folding over the thighs, head heavy,
  hands toward the floor; hold four seconds. (No mistake clips: depth isn't the goal.)

### high-lunge: High lunge
- **Camera:** side · **Equipment:** yoga mat · **Hold**
- **Start pose:** long stance, front knee bent over the ankle, back leg straight with the heel lifted,
  torso upright, arms overhead.
- **Correct:** hold four seconds, front thigh toward parallel, back leg strong, shoulders over the hips.
- **Mistake `back-knee-bent`:** the back knee bends and sinks toward the mat.
- **Mistake `torso-lean`:** the torso leans forward over the front thigh.

### goddess: Goddess pose
- **Camera:** front · **Equipment:** yoga mat · **Hold**
- **Start pose:** wide stance, toes turned out, knees bent over the toes, hips sunk toward knee height,
  torso upright, arms in cactus shape.
- **Correct:** hold four seconds, knees tracking over the toes, torso tall.
- **Mistake `knee-valgus`:** the knees cave inward past the toes.
- **Mistake `too-high`:** only a slight bend in the knees, hips well above the knees.

---

## Joint and angle targets (generated from the specs)

Generated by `scripts/pose_targets.py` from the exercise JSON: **re-run it after any spec change** and paste
the output here. The same numbers drive three things, so they can never disagree:
1. the **key positions** sentence in each correct-clip prompt (in plain words, as above);
2. the **pose videos** for motion-driven generation (`VIDEO_PRODUCTION.md`, Route M): the driving motion
   must reach the "demo aims for" value at the peak and keep every fault metric on the correct side, with
   a clear margin;
3. the **QA gate**, which judges the finished clip with these exact thresholds.

Metric words: *angle (A–B–C)* is the inside angle at B; *line from vertical/horizontal* is the tilt of the
line between the two joints; *offset* and *height relative to* are measured in body-segment lengths.

### boat: Boat pose (side)
- hold: hip angle (shoulder–hip–knee) ≥ 45° ≤ 125°
- hold: hip→shoulder line from vertical ≥ 10° ≤ 75°
- hold: hip→knee line from horizontal ≥ 15°
- fault `leaning-back` if hip→shoulder line from vertical > 55° (correct clip keeps a clear margin; mistake clip goes past it)

### bridge-pose: Bridge pose (side)
- hold: hip angle (shoulder–hip–knee) ≥ 145°
- hold: knee→shoulder line from horizontal ≤ 45°
- fault `hips-low` if hip angle (shoulder–hip–knee) < 160° (correct clip keeps a clear margin; mistake clip goes past it)

### chair: Chair pose (side)
- hold: knee angle (hip–knee–ankle) ≥ 75° ≤ 150°
- hold: hip→shoulder line from vertical ≥ 5° ≤ 65°
- fault `too-high` if knee angle (hip–knee–ankle) > 135° (correct clip keeps a clear margin; mistake clip goes past it)
- fault `chest-down` if hip→shoulder line from vertical > 50° (correct clip keeps a clear margin; mistake clip goes past it)

### cobra: Cobra (side)
- hold: hip→shoulder line from horizontal ≥ 12° ≤ 75°
- hold: hip→ankle line from horizontal ≤ 20°
- fault `over-arch` if hip→shoulder line from horizontal > 55° (correct clip keeps a clear margin; mistake clip goes past it)
- fault `locked-elbows` if elbow angle (shoulder–elbow–wrist) > 172° (correct clip keeps a clear margin; mistake clip goes past it)

### dip: Parallel bar dip (side)
- start position: elbow angle (shoulder–elbow–wrist) ≥ 155°
- peak of the rep: elbow angle (shoulder–elbow–wrist) ≤ 95° (the demo aims for about 83°, clearly past the line)
- throughout: wrist height relative to hip ≥ 0.1
- fault `too-deep` if elbow angle (shoulder–elbow–wrist) < 65° (correct clip keeps a clear margin; mistake clip goes past it)
- fault `forward-lean` if hip→shoulder line from vertical > 45° (correct clip keeps a clear margin; mistake clip goes past it)

### downward-dog: Downward-facing dog (side)
- hold: hip angle (shoulder–hip–knee) ≥ 40° ≤ 115°
- hold: hip height relative to shoulder ≥ 0.3
- fault `shoulders-closed` if shoulder angle (elbow–shoulder–hip) < 150° (correct clip keeps a clear margin; mistake clip goes past it)
- fault `knees-bent` if knee angle (hip–knee–ankle) < 150° (correct clip keeps a clear margin; mistake clip goes past it)

### forward-fold: Standing forward fold (side)
- hold: hip angle (shoulder–hip–knee) ≤ 95°
- hold: hip→shoulder line from vertical ≥ 100°
- fault `shallow-fold` if hip angle (shoulder–hip–knee) > 75° (correct clip keeps a clear margin; mistake clip goes past it)

### glute-bridge: Glute bridge (side)
- start position: hip angle (shoulder–hip–knee) ≤ 140°
- peak of the rep: hip angle (shoulder–hip–knee) ≥ 165° (the demo aims for about 177°, clearly past the line)
- throughout: hip→shoulder line from horizontal ≤ 45°
- fault `feet-too-close` if knee angle (hip–knee–ankle) < 65° (correct clip keeps a clear margin; mistake clip goes past it)
- fault `feet-too-far` if knee angle (hip–knee–ankle) > 115° (correct clip keeps a clear margin; mistake clip goes past it)

### goddess: Goddess pose (front)
- hold: ankle/hip width ratio ≥ 2
- hold: knee angle (hip–knee–ankle) ≥ 75° ≤ 155°
- fault `too-high` if knee angle (hip–knee–ankle) > 125° (correct clip keeps a clear margin; mistake clip goes past it)
- fault `knee-valgus` if knee/ankle width ratio < 0.85 (correct clip keeps a clear margin; mistake clip goes past it)
- fault `torso-lean` if hip→shoulder line from vertical > 12° (correct clip keeps a clear margin; mistake clip goes past it)

### good-morning: Bodyweight good morning (side)
- start position: hip angle (shoulder–hip–knee) ≥ 160°
- peak of the rep: hip angle (shoulder–hip–knee) ≤ 110° (the demo aims for about 98°, clearly past the line)
- fault `squatting` if knee angle (hip–knee–ankle) < 140° (correct clip keeps a clear margin; mistake clip goes past it)

### high-lunge: High lunge (side)
- hold: knee angle (hip–knee–ankle) ≥ 75° ≤ 150°
- hold: knee angle (hip–knee–ankle) ≥ 145°
- hold: hip→shoulder line from vertical ≤ 35°
- fault `shallow-knee` if knee angle (hip–knee–ankle) > 125° (correct clip keeps a clear margin; mistake clip goes past it)
- fault `back-knee-bent` if knee angle (hip–knee–ankle) < 160° (correct clip keeps a clear margin; mistake clip goes past it)
- fault `torso-lean` if hip→shoulder line from vertical > 15° (correct clip keeps a clear margin; mistake clip goes past it)

### hollow-hold: Hollow body hold (side)
- hold: hip→ankle line from horizontal ≥ 3° ≤ 60°
- hold: hip→shoulder line from horizontal ≥ 3° ≤ 60°
- fault `shoulders-down` if hip→shoulder line from horizontal < 8° (correct clip keeps a clear margin; mistake clip goes past it)
- fault `legs-high` if hip→ankle line from horizontal > 40° (correct clip keeps a clear margin; mistake clip goes past it)

### inverted-row: Inverted row (side)
- start position: elbow angle (shoulder–elbow–wrist) ≥ 150°
- peak of the rep: elbow angle (shoulder–elbow–wrist) ≤ 90° (the demo aims for about 78°, clearly past the line)
- throughout: ankle→shoulder line from horizontal ≤ 60°
- fault `hip-sag` if hip offset from the shoulder–ankle line > 0.08 (correct clip keeps a clear margin; mistake clip goes past it)

### knee-push-up: Knee push-up (side)
- start position: elbow angle (shoulder–elbow–wrist) ≥ 155°
- peak of the rep: elbow angle (shoulder–elbow–wrist) ≤ 95° (the demo aims for about 83°, clearly past the line)
- throughout: knee→shoulder line from horizontal ≤ 45°
- fault `hip-sag` if hip offset from the shoulder–knee line > 0.08 (correct clip keeps a clear margin; mistake clip goes past it)
- fault `hip-pike` if hip offset from the shoulder–knee line < -0.12 (correct clip keeps a clear margin; mistake clip goes past it)

### lunge: Reverse lunge (side)
- start position: knee angle (hip–knee–ankle) ≥ 155°
- peak of the rep: knee angle (hip–knee–ankle) ≤ 105° (the demo aims for about 93°, clearly past the line)
- throughout: hip→shoulder line from vertical ≤ 60°
- fault `forward-lean` if hip→shoulder line from vertical > 25° (correct clip keeps a clear margin; mistake clip goes past it)
- fault `too-deep` if knee angle (hip–knee–ankle) < 70° (correct clip keeps a clear margin; mistake clip goes past it)

### mountain: Mountain pose (front)
- hold: knee angle (hip–knee–ankle) ≥ 160°
- hold: hip→shoulder line from vertical ≤ 15°
- fault `shoulders-uneven` if shoulder left–right tilt > 5° (correct clip keeps a clear margin; mistake clip goes past it)
- fault `hips-uneven` if hip left–right tilt > 5° (correct clip keeps a clear margin; mistake clip goes past it)

### pike-push-up: Pike push-up (side)
- start position: elbow angle (shoulder–elbow–wrist) ≥ 155°
- peak of the rep: elbow angle (shoulder–elbow–wrist) ≤ 100° (the demo aims for about 88°, clearly past the line)
- throughout: hip→shoulder line from vertical ≥ 100°
- fault `hips-low` if hip angle (shoulder–hip–knee) > 120° (correct clip keeps a clear margin; mistake clip goes past it)

### plank: Forearm plank (side)
- hold: ankle→shoulder line from horizontal ≤ 30°
- fault `hip-sag` if hip offset from the shoulder–ankle line > 0.06 (correct clip keeps a clear margin; mistake clip goes past it)
- fault `hip-pike` if hip offset from the shoulder–ankle line < -0.1 (correct clip keeps a clear margin; mistake clip goes past it)

### pull-up: Pull-up (front)
- start position: elbow angle (shoulder–elbow–wrist) ≥ 150°
- peak of the rep: elbow angle (shoulder–elbow–wrist) ≤ 80° (the demo aims for about 68°, clearly past the line)
- throughout: wrist height relative to shoulder ≥ 0.1
- fault `chin-below-bar` if nose height relative to wrist < 0 (correct clip keeps a clear margin; mistake clip goes past it)

### push-up: Push-up (side)
- start position: elbow angle (shoulder–elbow–wrist) ≥ 155°
- peak of the rep: elbow angle (shoulder–elbow–wrist) ≤ 95° (the demo aims for about 83°, clearly past the line)
- throughout: ankle→shoulder line from horizontal ≤ 40°
- fault `hip-sag` if hip offset from the shoulder–ankle line > 0.07 (correct clip keeps a clear margin; mistake clip goes past it)
- fault `hip-pike` if hip offset from the shoulder–ankle line < -0.1 (correct clip keeps a clear margin; mistake clip goes past it)

### side-plank: Side plank (front)
- hold: ankle→shoulder line from horizontal ≤ 45°
- fault `hip-drop` if hip offset from the shoulder–ankle line > 0.06 (correct clip keeps a clear margin; mistake clip goes past it)

### squat-front: Bodyweight squat (front view) (front)
- start position: hip height relative to knee ≥ 0.9
- peak of the rep: hip height relative to knee ≤ 0.3 (the demo aims for about -0.1, clearly past the line)
- fault `knee-valgus` if knee/ankle width ratio < 0.8 (correct clip keeps a clear margin; mistake clip goes past it)
- fault `lateral-shift` if hip→shoulder line from vertical > 10° (correct clip keeps a clear margin; mistake clip goes past it)

### squat: Bodyweight squat (side)
- start position: knee angle (hip–knee–ankle) ≥ 155°
- peak of the rep: knee angle (hip–knee–ankle) ≤ 100° (the demo aims for about 75°, clearly past the line)
- throughout: hip→shoulder line from vertical ≤ 80°
- fault `forward-lean` if hip→shoulder line from vertical > 55° (correct clip keeps a clear margin; mistake clip goes past it)

### tree: Tree pose (front)
- hold: knee angle (hip–knee–ankle) ≥ 160°
- hold: knee angle (hip–knee–ankle) ≤ 110°
- fault `torso-lean` if hip→shoulder line from vertical > 10° (correct clip keeps a clear margin; mistake clip goes past it)
- fault `hip-hike` if hip left–right tilt > 10° (correct clip keeps a clear margin; mistake clip goes past it)
- fault `shoulders-uneven` if shoulder left–right tilt > 8° (correct clip keeps a clear margin; mistake clip goes past it)

### triangle: Triangle pose (front)
- hold: ankle/hip width ratio ≥ 2
- hold: hip→shoulder line from vertical ≥ 30° ≤ 100°
- hold: knee angle (hip–knee–ankle) ≥ 140°
- fault `arms-not-stacked` if wrist left–right tilt < 70° (correct clip keeps a clear margin; mistake clip goes past it)
- fault `front-knee-bent` if knee angle (hip–knee–ankle) < 155° (correct clip keeps a clear margin; mistake clip goes past it)

### wall-sit: Wall sit (side)
- hold: knee angle (hip–knee–ankle) ≥ 65° ≤ 130°
- hold: hip→shoulder line from vertical ≤ 30°
- fault `too-high` if knee angle (hip–knee–ankle) > 105° (correct clip keeps a clear margin; mistake clip goes past it)
- fault `too-low` if knee angle (hip–knee–ankle) < 75° (correct clip keeps a clear margin; mistake clip goes past it)

### warrior-1: Warrior I (side)
- hold: knee angle (hip–knee–ankle) ≤ 155°
- hold: knee angle (hip–knee–ankle) ≥ 145°
- hold: hip→shoulder line from vertical ≤ 35°
- fault `shallow-knee` if knee angle (hip–knee–ankle) > 130° (correct clip keeps a clear margin; mistake clip goes past it)
- fault `arms-forward` if shoulder→wrist line from vertical > 25° (correct clip keeps a clear margin; mistake clip goes past it)
- fault `torso-lean` if hip→shoulder line from vertical > 20° (correct clip keeps a clear margin; mistake clip goes past it)

### warrior-2: Warrior II (front)
- hold: ankle/hip width ratio ≥ 2
- hold: knee angle (hip–knee–ankle) ≥ 150°
- hold: knee angle (hip–knee–ankle) ≤ 155°
- fault `shallow-knee` if knee angle (hip–knee–ankle) > 130° (correct clip keeps a clear margin; mistake clip goes past it)
- fault `knee-past` if knee angle (hip–knee–ankle) < 80° (correct clip keeps a clear margin; mistake clip goes past it)
- fault `arms-drop` if shoulder→wrist line from horizontal > 15° (correct clip keeps a clear margin; mistake clip goes past it)
- fault `torso-lean` if hip→shoulder line from vertical > 12° (correct clip keeps a clear margin; mistake clip goes past it)

