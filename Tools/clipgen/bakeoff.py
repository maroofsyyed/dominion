#!/usr/bin/env python3
"""Phase D approval point 2: the budget bake-off on the squat (correct + forward-lean).

Prompts are assembled exactly from docs/VIDEO_PROMPTS.md's shared blocks. The key comes from the process
environment (set for one run only) or launchctl, and is never printed or stored. A hard cap across runs is
kept in clips/manifest.json ("bakeoff_spend_usd"); no call starts unless the worst case for it fits.

usage: python3 -I Tools/clipgen/bakeoff.py <step> [--cap 5.00]
steps: startpose | gemini-draft | gemini-final | gemini-mistake-draft | gemini-mistake-final |
       seedance-correct | seedance-mistake
"""
import base64, datetime, json, os, subprocess, sys, time

ROOT = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
OUT = os.path.join(ROOT, "clips", "bakeoff")
MANIFEST = os.path.join(ROOT, "clips", "manifest.json")
HERO = os.path.join(ROOT, "clips", "hero", "option-1-trainers.jpg")
IMAGE_MODEL = "google/gemini-3.1-flash-lite-image"
GEMINI = "google/gemini-omni-1.2-flash"
SEEDANCE = "bytedance/seedance-2.0-mini"
CAP = float(sys.argv[sys.argv.index("--cap") + 1]) if "--cap" in sys.argv else 5.00
# Retries (VIDEO_PRODUCTION: "adjust the prompt", up to 3 tries): the documented prompt stays word for word,
# with one added sentence, and the attempt number goes in the file name.
ATTEMPT = int(sys.argv[sys.argv.index("--attempt") + 1]) if "--attempt" in sys.argv else 1
EXTRA = sys.argv[sys.argv.index("--extra") + 1] if "--extra" in sys.argv else ""
EDIT_SOURCE = sys.argv[sys.argv.index("--edit-source") + 1] if "--edit-source" in sys.argv else None
# Worst case per call (list price, 5 s): image 0.05; Omni 360p 0.12, 720p 0.35; Seedance 720p 0.20.
WORST = {"image": 0.05, "360p": 0.13, "720p-omni": 0.36, "720p-seedance": 0.25}

# --- docs/VIDEO_PROMPTS.md shared blocks, verbatim ---
CAMERA_SIDE = "Static camera, true side profile of the athlete, lens at hip height, the athlete facing frame-right."
LOOK_STILL = ("The athlete from the reference images, same outfit, in the deep graphite studio with a matte floor, "
              "soft overhead light and a subtle cool rim light. Vertical 9:16, whole body in frame with space around "
              "the hands and feet.")
LOOK = (LOOK_STILL + " real-time speed, controlled tempo, seamless loop that starts and ends in the same pose.").replace(
    "feet. real-time", "feet, real-time")
END = "No text, no logos, no music, no other people, no camera movement, no cuts."
SQUAT_START = ("standing tall, feet slightly wider than hip-width, toes turned slightly out, arms relaxed forward at "
               "chest height")
SQUAT_CORRECT = ("from standing, hips move back and down for about two seconds until the thighs are about parallel to "
                 "the floor, chest stays proud and upright, knees travel in line with the toes, whole feet stay flat, "
                 "then drive up in about one second to standing tall")   # the fully assembled example's wording
SQUAT_LEAN = "on the way down the chest drops forward, so the torso leans far over the thighs at the bottom"

START_POSE_PROMPT = f"{CAMERA_SIDE} {LOOK_STILL} The athlete holds the start position: {SQUAT_START}. {END}"
CORRECT_PROMPT = f"{CAMERA_SIDE} {LOOK} The athlete performs ONE bodyweight squat rep with excellent form: {SQUAT_CORRECT}. {END}"
MISTAKE_PROMPT = (f"{CAMERA_SIDE} {LOOK} The athlete performs ONE bodyweight squat rep with exactly one mistake: {SQUAT_LEAN}. "
                  "Everything else stays correct and identical to good form. The mistake is clearly visible but "
                  f"realistic, not exaggerated. {END}")
# VIDEO_PRODUCTION workflow step 4: edit the passed correct clip with a one-sentence change.
EDIT_PROMPT = f"Same video, but {SQUAT_LEAN}; everything else unchanged. {END}"


def key():
    k = os.environ.get("OPENROUTER_API_KEY", "").strip() or subprocess.run(
        ["launchctl", "getenv", "OPENROUTER_API_KEY"], capture_output=True, text=True).stdout.strip()
    if not k: sys.exit("OPENROUTER_API_KEY not available")
    return k


def http(method, url, body=None, binary=False):
    cmd = ["curl", "-sS", "-L", "-X", method, url, "-H", "Authorization: Bearer " + key()]
    if body is not None:
        cmd += ["-H", "Content-Type: application/json", "--data-binary", "@-"]
    r = subprocess.run(cmd, input=json.dumps(body).encode() if body is not None else None, capture_output=True)
    if binary: return r.stdout
    try: return json.loads(r.stdout)
    except Exception: raise RuntimeError(r.stdout[:300].decode(errors="replace"))


def data_url(path, mime):
    return f"data:{mime};base64," + base64.b64encode(open(path, "rb").read()).decode()


def load_manifest():
    m = json.load(open(MANIFEST)) if os.path.exists(MANIFEST) else {"spend_usd": 0.0, "items": []}
    m.setdefault("bakeoff_spend_usd", 0.0)
    return m


def guard(m, worst):
    if m["bakeoff_spend_usd"] + worst > CAP:
        sys.exit(f"stop: ${m['bakeoff_spend_usd']:.3f} spent, the next call (up to ${worst:.2f}) could cross the ${CAP:.2f} cap")


def record(m, entry, cost):
    entry.update({"date": datetime.date.today().isoformat(), "cost_usd": round(cost, 5)})
    m["items"].append(entry)
    m["bakeoff_spend_usd"] = round(m["bakeoff_spend_usd"] + cost, 5)
    m["spend_usd"] = round(m.get("spend_usd", 0) + cost, 5)
    json.dump(m, open(MANIFEST, "w"), indent=2)
    print(f"  cost ${cost:.4f} · bake-off total ${m['bakeoff_spend_usd']:.4f} of ${CAP:.2f}")


def startpose(model=IMAGE_MODEL, suffix=""):
    m = load_manifest(); guard(m, WORST["image"])
    body = {"model": model, "modalities": ["image"] if "seedream" in model else ["image", "text"], "usage": {"include": True},
            "image_config": {"aspect_ratio": "9:16"},
            "messages": [{"role": "user", "content": [
                {"type": "text", "text": START_POSE_PROMPT},
                {"type": "image_url", "image_url": {"url": data_url(HERO, "image/jpeg")}}]}]}
    d = http("POST", "https://openrouter.ai/api/v1/chat/completions", body)
    if "error" in d: sys.exit(d["error"].get("message"))
    img = base64.b64decode(d["choices"][0]["message"]["images"][0]["image_url"]["url"].split(",", 1)[1])
    ext = "jpg" if img[:3] == b"\xff\xd8\xff" else "png"
    path = os.path.join(OUT, f"squat-start{suffix}.{ext}"); open(path, "wb").write(img)
    print("start pose:", os.path.relpath(path, ROOT))
    record(m, {"file": os.path.relpath(path, ROOT), "kind": "start-pose", "exercise": "squat", "model": model,
               "prompt": START_POSE_PROMPT, "reference": os.path.relpath(HERO, ROOT)}, float(d.get("usage", {}).get("cost") or 0))


def start_pose_path(suffix=""):
    for ext in ("jpg", "png"):
        p = os.path.join(OUT, f"squat-start{suffix}.{ext}")
        if os.path.exists(p): return p, "image/jpeg" if ext == "jpg" else "image/png"
    sys.exit("run startpose first")


def video(name, model, prompt, worst, resolution, frames=True, edit_from=None, audio_off=False, start_suffix="",
          hero_reference=True):
    m = load_manifest(); guard(m, worst)
    if ATTEMPT > 1: name = f"{name}-try{ATTEMPT}"
    if EXTRA: prompt = prompt.replace(" " + END, f" {EXTRA} {END}") if prompt.endswith(END) else prompt + " " + EXTRA
    body = {"model": model, "prompt": prompt, "duration": 5, "aspect_ratio": "9:16", "resolution": resolution}
    if audio_off: body["generate_audio"] = False
    if frames:
        sp, mime = start_pose_path(start_suffix)
        url = data_url(sp, mime)
        body["frame_images"] = [{"type": "image_url", "image_url": {"url": url}, "frame_type": "first_frame"},
                                {"type": "image_url", "image_url": {"url": url}, "frame_type": "last_frame"}]
        if hero_reference:
            body["input_references"] = [{"type": "image_url", "image_url": {"url": data_url(HERO, "image/jpeg")}}]
    if edit_from:
        body["task"] = "edit"
        body.pop("aspect_ratio", None)   # an edit keeps the source clip's shape; the API rejects aspect_ratio here
        body["input_references"] = [{"type": "video_url", "video_url": {"url": data_url(edit_from, "video/mp4")}}]
    job = http("POST", "https://openrouter.ai/api/v1/videos", body)
    if "id" not in job: sys.exit(f"submit failed: {str(job)[:400]}")
    print(f"{name}: job {job['id']} submitted")
    poll = job.get("polling_url") or f"/api/v1/videos/{job['id']}"
    if poll.startswith("/"): poll = "https://openrouter.ai" + poll
    started = time.time()
    while True:
        time.sleep(15)
        s = http("GET", poll)
        st = s.get("status")
        if st in ("completed", "failed", "cancelled", "expired"): break
        if time.time() - started > 1200: sys.exit("timed out after 20 min")
    cost = float((s.get("usage") or {}).get("cost") or 0)
    entry = {"kind": "video", "exercise": "squat", "name": name, "model": model, "prompt": prompt, "resolution": resolution,
             "job_id": job["id"], "status": st, "attempt": ATTEMPT}
    if st != "completed":
        record(m, entry, cost); sys.exit(f"{name}: {st}: {s.get('error')}")
    raw = os.path.join(OUT, f"{name}.mp4")
    open(raw, "wb").write(http("GET", s["unsigned_urls"][0], binary=True))
    entry["file"] = os.path.relpath(raw, ROOT)
    record(m, entry, cost)
    print(f"{name}: saved {entry['file']} ({os.path.getsize(raw) // 1024} KB)")


STEPS = {
    "startpose": startpose,
    "gemini-draft": lambda: video("gemini-correct-360p", GEMINI, CORRECT_PROMPT, WORST["360p"], "360p"),
    "gemini-final": lambda: video("gemini-correct-720p", GEMINI, CORRECT_PROMPT, WORST["720p-omni"], "720p"),
    "gemini-mistake-draft": lambda: video("gemini-forward-lean-360p", GEMINI, EDIT_PROMPT, WORST["360p"], "360p", frames=False,
                                          edit_from=EDIT_SOURCE or os.path.join(OUT, "gemini-correct-360p.mp4")),
    "gemini-mistake-final": lambda: video("gemini-forward-lean-720p", GEMINI, EDIT_PROMPT, WORST["720p-omni"], "720p", frames=False,
                                          edit_from=os.path.join(OUT, "gemini-correct-720p.mp4")),
    # Seedance's provider rejects realistic faces unless the image came from ByteDance's Seedream and is sent
    # unchanged, so its start pose is made by Seedream (with the option 1 hero as reference) and it gets no hero image.
    "seedream-startpose": lambda: startpose("bytedance-seed/seedream-5-0-lite", "-seedream"),
    "seedance-correct": lambda: video("seedance-correct-720p", SEEDANCE, CORRECT_PROMPT, WORST["720p-seedance"], "720p",
                                      audio_off=True, start_suffix="-seedream", hero_reference=False),
    # Text-only fallback: no start frame or reference (Seedance rejects ours), so no athlete consistency or loop control.
    "seedance-text-correct": lambda: video("seedance-text-correct-720p", SEEDANCE, CORRECT_PROMPT, WORST["720p-seedance"], "720p",
                                           audio_off=True, frames=False),
    "seedance-mistake": lambda: video("seedance-forward-lean-720p", SEEDANCE, MISTAKE_PROMPT, WORST["720p-seedance"], "720p",
                                      audio_off=True, start_suffix="-seedream", hero_reference=False),
}

if __name__ == "__main__":
    os.makedirs(OUT, exist_ok=True)
    step = sys.argv[1] if len(sys.argv) > 1 else ""
    if step == "prompts":
        for n, p in (("START", START_POSE_PROMPT), ("CORRECT", CORRECT_PROMPT), ("MISTAKE", MISTAKE_PROMPT), ("EDIT", EDIT_PROMPT)):
            print(f"--- {n}\n{p}\n")
        sys.exit(0)
    if step not in STEPS: sys.exit(__doc__)
    STEPS[step]()
