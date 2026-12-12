#!/usr/bin/env python3
"""Approval point 1: hero athlete sheets (docs/VIDEO_PROMPTS.md HERO prompt, exactly as written).
Three options; each is a trainers sheet, then the barefoot sheet of the same person (the trainers image is
passed back as the reference). The key is read from launchctl at call time and never printed or stored.
Stops before any call that could cross the cap. Records every image in clips/manifest.json.
usage: python3 -I Tools/clipgen/hero.py [--cap 2.00] [--options 3]"""
import base64, datetime, json, os, subprocess, sys

ROOT = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
MODEL = "google/gemini-3.1-flash-lite-image"
HERO = ("Photorealistic studio photograph, three views on one sheet (front, side profile, three-quarter) of the same\n"
        "adult athlete: athletic but natural build, calm focused expression, short neat hair, no jewellery. Fitted\n"
        "light heather-grey long-sleeve top, black full-length leggings with one thin lime-green (#C7FF3D) line down\n"
        "the outer leg, {barefoot}. Deep graphite studio, walls and matte floor in dark charcoal (#1C1C1C to #2A2A2A),\n"
        "soft overhead key light, subtle cool rim light separating the body from the background. Neutral standing\n"
        "pose, arms relaxed. No logos, no text, no props, no other people. Sharp focus, natural skin texture.")
SAME_PERSON = ("Use the attached image as the reference: the same athlete (same face, hair, build and outfit), the same "
               "studio and lighting, the same three views. Only the footwear changes as described.")
CAP = float(sys.argv[sys.argv.index("--cap") + 1]) if "--cap" in sys.argv else 2.00
OPTIONS = int(sys.argv[sys.argv.index("--options") + 1]) if "--options" in sys.argv else 3
PER_CALL_CEILING = 0.15   # never start a call unless this much headroom is left under the cap

def key():
    # The process environment first (set for this run only), then launchctl. Never printed or stored.
    k = os.environ.get("OPENROUTER_API_KEY", "").strip()
    if not k:
        k = subprocess.run(["launchctl", "getenv", "OPENROUTER_API_KEY"], capture_output=True, text=True).stdout.strip()
    if not k: sys.exit("OPENROUTER_API_KEY not available")
    return k

def generate(prompt, reference_png=None):
    content = [{"type": "text", "text": prompt}]
    if reference_png:
        mime = "image/jpeg" if reference_png[:3] == b"\xff\xd8\xff" else "image/png"
        content.append({"type": "image_url", "image_url": {"url": f"data:{mime};base64," + base64.b64encode(reference_png).decode()}})
    body = {"model": MODEL, "modalities": ["image", "text"], "usage": {"include": True},
            "image_config": {"aspect_ratio": "16:9"},
            "messages": [{"role": "user", "content": content}]}
    out = subprocess.run(["curl", "-sS", "https://openrouter.ai/api/v1/chat/completions",
                          "-H", "Authorization: Bearer " + key(), "-H", "Content-Type: application/json",
                          "--data-binary", "@-"], input=json.dumps(body), capture_output=True, text=True).stdout
    d = json.loads(out)
    if "error" in d: raise RuntimeError(d["error"].get("message", str(d["error"])))
    msg = d["choices"][0]["message"]
    imgs = msg.get("images") or []
    if not imgs: raise RuntimeError("no image returned: " + (msg.get("content") or "")[:200])
    url = imgs[0]["image_url"]["url"]
    data = base64.b64decode(url.split(",", 1)[1])
    # Name the file by what the API actually returned (it sends JPEG even when asked for nothing specific).
    cost = float((d.get("usage") or {}).get("cost") or 0)
    return data, cost, d.get("id")

def main():
    manifest_path = os.path.join(ROOT, "clips", "manifest.json")
    manifest = json.load(open(manifest_path)) if os.path.exists(manifest_path) else {"spend_usd": 0.0, "items": []}
    spent = 0.0
    for n in range(1, OPTIONS + 1):
        pair = {}
        for kind, foot in (("trainers", "plain black trainers"), ("barefoot", "barefoot")):
            if spent + PER_CALL_CEILING > CAP:
                print(f"stop: ${spent:.3f} spent, next call could cross the ${CAP:.2f} cap"); break
            prompt = HERO.replace("{barefoot}", foot)
            ref = pair.get("trainers")
            if ref: prompt = SAME_PERSON + "\n\n" + prompt
            data, cost, gen_id = generate(prompt, ref)
            spent += cost
            ext = "jpg" if data[:3] == b"\xff\xd8\xff" else "png"
            path = os.path.join(ROOT, "clips", "hero", f"option-{n}-{kind}.{ext}")
            open(path, "wb").write(data)
            pair[kind] = data
            manifest["items"].append({"file": os.path.relpath(path, ROOT), "kind": f"hero-{kind}", "option": n, "model": MODEL,
                                      "prompt": prompt, "reference": f"clips/hero/option-{n}-trainers.jpg" if ref else None, "format": "jpeg" if ext == "jpg" else "png",
                                      "date": datetime.date.today().isoformat(), "cost_usd": round(cost, 5), "generation_id": gen_id})
            print(f"option {n} {kind}: {len(data)//1024} KB, ${cost:.4f} (total ${spent:.4f})")
    manifest["spend_usd"] = round(manifest.get("spend_usd", 0) + spent, 5)
    json.dump(manifest, open(manifest_path, "w"), indent=2)
    print(f"spent this run ${spent:.4f}; total recorded ${manifest['spend_usd']:.4f}")

main()
