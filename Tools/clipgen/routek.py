#!/usr/bin/env python3
"""Route K (docs/VIDEO_PRODUCTION.md): keyframe-controlled generation, squat test.

  python3 -I Tools/clipgen/routek.py keyframes            # start, peak, lean stills, measured, up to 3 tries each
  python3 -I Tools/clipgen/routek.py segments <360p|720p> # Gemini Omni first-and-last-frame segments
  python3 -I Tools/clipgen/routek.py join <360p|720p>     # trim each segment to its motion, join two loops, QA gate

The key comes from the Keychain (secret.py). Spend is recorded per call in clips/manifest.json under the
bake-off budget; no call starts unless its worst case fits under both the bake-off cap and this key's limit.
"""
import base64, datetime, json, math, os, subprocess, sys, time

ROOT = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from secret import openrouter_key

OUT = os.path.join(ROOT, "clips", "keyframes", "squat")
MANIFEST = os.path.join(ROOT, "clips", "manifest.json")
HERO = os.path.join(ROOT, "clips", "hero", "option-1-trainers.jpg")
PHOTOS = os.path.join(ROOT, "clips", "reference", "photos", "squat")
KEYTOOL = os.path.join(ROOT, "Tools", "dominion-videocheck", ".build", "release", "dominion-keyframe")
CHECK = os.path.join(ROOT, "Tools", "dominion-videocheck", ".build", "release", "dominion-videocheck")
IMAGE_MODEL = os.environ.get("ROUTEK_IMAGE_MODEL", "google/gemini-3.1-flash-lite-image")
VIDEO_MODEL = "google/gemini-omni-1.2-flash"
BAKEOFF_CAP = 5.00          # approval point 2
KEY_LIMIT_RUN = 2.90        # this key's $3 limit, with a margin, for everything run from here
WORST = {"image": 0.25 if "banana" in IMAGE_MODEL else 0.05, "360p": 0.08, "720p": 0.22}   # list price, 3 s clips

# --- docs/VIDEO_PROMPTS.md blocks, verbatim ---
CAMERA_SIDE = "Static camera, true side profile of the athlete, lens at hip height, the athlete facing frame-right."
LOOK = ("The athlete from the reference images, same outfit, in the deep graphite studio with a matte floor, soft overhead "
        "light and a subtle cool rim light. Vertical 9:16, whole body in frame with space around the hands and feet, "
        "real-time speed, controlled tempo, seamless loop that starts and ends in the same pose.")
END = "No text, no logos, no music, no other people, no camera movement, no cuts."
KEYFRAME = ("Create one photorealistic still. Image 1 is the athlete: copy her face, hair, build, outfit (light grey top, "
            "black leggings with the thin lime line, {footwear}) and the deep graphite studio and lighting exactly. "
            "Image 2 is a pose skeleton: place her body in EXACTLY this position, matching every joint and every angle "
            "(white lines are limbs, lime dots are joints). Image 3, if present, is a different person shown only to "
            "illustrate the exercise; do not copy that person, their clothes or their room.\n"
            "{CAMERA} Vertical 9:16, whole body in frame with space around the hands and feet.\n"
            "Position: {exercise}, {keyframe}. {positions}\n"
            "No text, no numbers, no skeleton lines visible in the final image.")
SEGMENT = ("{CAMERA} {LOOK} The athlete moves smoothly from the first frame to the last frame in one continuous, "
           "controlled motion over {seconds} seconds, {direction} the {exercise}, keeping the same form throughout: "
           "{positions}. The body path stays natural; feet stay planted exactly where they are. {END}")

# Key positions in plain words, landmarks first, from the targets (VIDEO_PROMPTS "Joint and angle targets").
KEYFRAMES = {
    "start": ("start", "start.jpg", "standing tall, feet slightly wider than hip-width, toes turned slightly out, knees "
              "straight, torso upright, arms relaxed forward at chest height."),
    "peak": ("bottom of the rep", "end.jpg", "the hip crease is just below the top of the knee, thighs level with the floor, "
             "knee angle about 75 degrees, torso leaning about 35 degrees forward, heels flat, knees over the toes, "
             "arms extended forward at chest height, parallel to the floor; the arms stay extended forward at chest height the whole time."),
    "lean": ("mistake: forward lean", "end.jpg", "the chest has dropped forward so the torso leans about 65 degrees from "
             "vertical, far over the thighs, knee angle about 85 degrees, heels flat; the arms stay extended forward at chest height the whole time."),
}
SEGMENTS = {   # name: (first, last, seconds, direction, positions)
    "down": ("start", "peak", "2", "lowering into", "hips move back and down, chest stays proud, knees track over the toes, "
             "heels flat, until the hip crease is just below the top of the knee; arms stay extended forward at chest height the whole time"),
    "up": ("peak", "start", "1.5", "rising out of", "drive up through the whole foot, chest proud, knees over the toes, to "
           "standing tall; arms stay extended forward at chest height the whole time"),
    "lean-down": ("start", "lean", "2", "lowering into", "hips move back and down while the chest drops forward, so at the "
                  "bottom the torso leans far over the thighs; heels flat; arms stay extended forward at chest height the whole time"),
    "lean-up": ("lean", "start", "1.5", "rising out of", "the chest lifts as the athlete drives up to standing tall, heels flat; arms stay extended forward at chest height the whole time"),
}


def http(method, url, body=None, binary=False):
    cmd = ["curl", "-sS", "-L", "-X", method, url, "-H", "Authorization: Bearer " + openrouter_key()]
    if body is not None:
        cmd += ["-H", "Content-Type: application/json", "--data-binary", "@-"]
    r = subprocess.run(cmd, input=json.dumps(body).encode() if body is not None else None, capture_output=True)
    if binary: return r.stdout
    try: return json.loads(r.stdout)
    except Exception: raise RuntimeError(r.stdout[:300].decode(errors="replace"))


def data_url(path):
    raw = open(path, "rb").read()
    mime = "image/jpeg" if raw[:3] == b"\xff\xd8\xff" else ("image/png" if raw[:4] == b"\x89PNG" else "video/mp4")
    return f"data:{mime};base64," + base64.b64encode(raw).decode()


def manifest():
    m = json.load(open(MANIFEST))
    m.setdefault("bakeoff_spend_usd", 0.0)
    m.setdefault("routek_key2_spend_usd", 0.0)   # spend on the current key (limit $3)
    return m


def guard(worst):
    m = manifest()
    if m["bakeoff_spend_usd"] + worst > BAKEOFF_CAP:
        sys.exit(f"stop: bake-off at ${m['bakeoff_spend_usd']:.3f}; the next call (≤ ${worst:.2f}) could cross ${BAKEOFF_CAP:.2f}")
    if m["routek_key2_spend_usd"] + worst > KEY_LIMIT_RUN:
        sys.exit(f"stop: ${m['routek_key2_spend_usd']:.3f} spent on this key; the next call could cross its $3 limit")


def record(entry, cost):
    m = manifest()
    entry.update({"date": datetime.date.today().isoformat(), "cost_usd": round(cost, 5), "route": "K"})
    m["items"].append(entry)
    for k in ("bakeoff_spend_usd", "routek_key2_spend_usd", "spend_usd"):
        m[k] = round(m.get(k, 0) + cost, 5)
    json.dump(m, open(MANIFEST, "w"), indent=2)
    print(f"  ${cost:.4f} · bake-off ${m['bakeoff_spend_usd']:.3f} of ${BAKEOFF_CAP:.2f} · this key ${m['routek_key2_spend_usd']:.3f}")


def keyframes(only=None, first=1):
    results = {}
    for name, (label, photo, positions) in KEYFRAMES.items():
        if only and name not in only: continue
        skeleton = os.path.join(OUT, f"skeleton-{name}.png")
        prompt = KEYFRAME.format(footwear="plain black trainers", CAMERA=CAMERA_SIDE, exercise="bodyweight squat",
                                 keyframe=label, positions=positions)
        refs = [HERO, skeleton] + ([os.path.join(PHOTOS, photo)] if os.path.exists(os.path.join(PHOTOS, photo)) else [])
        for attempt in range(first, 4):
            guard(WORST["image"])
            body = {"model": IMAGE_MODEL, "modalities": ["image", "text"], "usage": {"include": True},
                    "image_config": {"aspect_ratio": "9:16"},
                    "messages": [{"role": "user", "content": [{"type": "text", "text": prompt}] +
                                  [{"type": "image_url", "image_url": {"url": data_url(p)}} for p in refs]}]}
            d = http("POST", "https://openrouter.ai/api/v1/chat/completions", body)
            if "error" in d: sys.exit(d["error"].get("message"))
            img = base64.b64decode(d["choices"][0]["message"]["images"][0]["image_url"]["url"].split(",", 1)[1])
            ext = "jpg" if img[:3] == b"\xff\xd8\xff" else "png"
            path = os.path.join(OUT, f"{name}-try{attempt}.{ext}")
            open(path, "wb").write(img)
            m = subprocess.run([KEYTOOL, "measure", "squat", name, path], capture_output=True, text=True)
            print(m.stdout.strip())
            passed = m.returncode == 0
            record({"file": os.path.relpath(path, ROOT), "kind": "keyframe", "exercise": "squat", "keyframe": name,
                    "attempt": attempt, "model": IMAGE_MODEL, "prompt": prompt,
                    "references": [os.path.relpath(p, ROOT) for p in refs], "measured": m.stdout.strip(),
                    "passed": passed}, float(d.get("usage", {}).get("cost") or 0))
            if passed:
                final = os.path.join(OUT, f"{name}.{ext}")
                open(final, "wb").write(img)
                results[name] = os.path.relpath(final, ROOT)
                break
        else:
            results[name] = None
            print(f"{name}: no keyframe passed in 3 tries: flag the exercise")
    print(json.dumps(results, indent=2))


def keyframe_path(name):
    for ext in ("jpg", "png"):
        p = os.path.join(OUT, f"{name}.{ext}")
        if os.path.exists(p): return p
    sys.exit(f"no measured {name} keyframe yet")


def segments(resolution, only=None):
    for seg, (first, last, seconds, direction, positions) in SEGMENTS.items():
        if only and seg not in only: continue
        out = os.path.join(OUT, f"seg-{seg}-{resolution}.mp4")
        if os.path.exists(out): print(f"{seg}: already have {os.path.relpath(out, ROOT)}"); continue
        guard(WORST[resolution])
        prompt = SEGMENT.format(CAMERA=CAMERA_SIDE, LOOK=LOOK, seconds=seconds, direction=direction,
                                exercise="bodyweight squat", positions=positions, END=END)
        body = {"model": VIDEO_MODEL, "prompt": prompt, "duration": 3, "aspect_ratio": "9:16", "resolution": resolution,
                "frame_images": [
                    {"type": "image_url", "image_url": {"url": data_url(keyframe_path(first))}, "frame_type": "first_frame"},
                    {"type": "image_url", "image_url": {"url": data_url(keyframe_path(last))}, "frame_type": "last_frame"}]}
        job = http("POST", "https://openrouter.ai/api/v1/videos", body)
        if "id" not in job: sys.exit(f"{seg}: submit failed: {str(job)[:300]}")
        poll = job.get("polling_url") or f"/api/v1/videos/{job['id']}"
        if poll.startswith("/"): poll = "https://openrouter.ai" + poll
        t0 = time.time()
        while True:
            time.sleep(12)
            s = http("GET", poll)
            if s.get("status") in ("completed", "failed", "cancelled", "expired"): break
            if time.time() - t0 > 1200: sys.exit(f"{seg}: timed out")
        cost = float((s.get("usage") or {}).get("cost") or 0)
        entry = {"kind": "segment", "exercise": "squat", "segment": seg, "first": first, "last": last, "model": VIDEO_MODEL,
                 "resolution": resolution, "prompt": prompt, "job_id": job["id"], "status": s.get("status")}
        if s.get("status") != "completed":
            record(entry, cost); sys.exit(f"{seg}: {s.get('status')}: {s.get('error')}")
        open(out, "wb").write(http("GET", s["unsigned_urls"][0], binary=True))
        entry["file"] = os.path.relpath(out, ROOT)
        print(f"{seg} {resolution}: saved")
        record(entry, cost)


if __name__ == "__main__":
    step = sys.argv[1] if len(sys.argv) > 1 else ""
    if step == "keyframes":
        rest = sys.argv[2:]
        first = int(rest.pop(rest.index("--from") + 1)) if "--from" in rest else 1
        if "--from" in rest: rest.remove("--from")
        keyframes(rest or None, first)
    elif step == "segments": segments(sys.argv[2], sys.argv[3:] or None)
    else: sys.exit(__doc__)
