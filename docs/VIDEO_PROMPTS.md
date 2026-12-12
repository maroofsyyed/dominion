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

**START POSE (image prompt per exercise, used as the first AND last frame)**
`{CAMERA} {LOOK, without the motion sentences} The athlete holds the start position: {start pose}. {END}`

**CORRECT CLIP** `{CAMERA} {LOOK} The athlete performs ONE {exercise} {rep | 4-second hold} with
excellent form: {correct}. {END}`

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
- **Start pose:** standing tall, feet slightly wider than hip-width, toes turned slightly out, arms relaxed
  forward at chest height.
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
