#!/usr/bin/env python3
"""Downloads openly licensed reference photos (start and end positions) for every exercise.

Used only as *pose references* for generating keyframe stills of our own athlete
(docs/VIDEO_PRODUCTION.md, Route K). Never shipped in the app, never shown to users.

Sources, in order:
  1. free-exercise-db (github.com/yuhonas/free-exercise-db), Unlicense = public domain.
  2. Wikimedia Commons, accepting only Public domain, CC0 and CC BY (any version). Rejected:
     CC BY-SA (share-alike), NC (non-commercial), ND (no derivatives), and anything unclear.

Writes clips/reference/photos/<exercise>/{start,end}.jpg (or candidates/ for Commons) and appends every
file's source URL, author and licence to clips/reference/photos/SOURCES.md.

    python3 scripts/fetch_reference_photos.py            # all exercises
    python3 scripts/fetch_reference_photos.py tree cobra # just these

Commons gives candidates, not a final pick: open them and keep the one whose camera angle matches the
spec's cameraView (side or front) as start.jpg / end.jpg. Holds need only start.jpg.
"""
import json
import time, os, re, sys, urllib.parse, urllib.request

ROOT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..")
OUT = os.path.join(ROOT, "clips", "reference", "photos")
UA = "dominion-form-reference/1.0 (offline pose references)"

FEDB = "https://raw.githubusercontent.com/yuhonas/free-exercise-db/main/exercises/"
FEDB_MAP = {  # our spec id -> free-exercise-db folder
    "squat": "Bodyweight_Squat", "squat-front": "Bodyweight_Squat", "push-up": "Pushups",
    "plank": "Plank", "glute-bridge": "Butt_Lift_Bridge", "dip": "Dips_-_Triceps_Version",
    "inverted-row": "Inverted_Row", "side-plank": "Side_Bridge", "pull-up": "Pullups",
    "lunge": "Bodyweight_Walking_Lunge", "good-morning": "Good_Morning",
}
COMMONS_QUERIES = {  # our spec id -> Commons search terms (photos of the pose)
    "mountain": "Tadasana mountain pose yoga", "tree": "Vrikshasana tree pose yoga",
    "warrior-2": "Virabhadrasana II warrior yoga", "warrior-1": "Virabhadrasana I warrior yoga",
    "triangle": "Trikonasana triangle pose yoga", "downward-dog": "Adho Mukha Svanasana downward dog",
    "cobra": "Bhujangasana cobra pose yoga", "chair": "Utkatasana chair pose yoga",
    "boat": "Navasana boat pose yoga", "bridge-pose": "Setu Bandhasana bridge pose yoga",
    "forward-fold": "Uttanasana standing forward bend yoga", "high-lunge": "high lunge crescent yoga",
    "goddess": "goddess pose Utkata Konasana yoga", "knee-push-up": "knee push-up exercise",
    "pike-push-up": "pike push-up exercise", "hollow-hold": "hollow body hold exercise",
    "wall-sit": "wall sit exercise",
}
ALLOWED = re.compile(r"^(public domain|pd|cc0|cc[- ]?by( \d(\.\d)?)?)$", re.I)


THROTTLE = 0.0   # seconds between requests (--throttle N), to stay under Wikimedia's rate limit


def get(url):
    if THROTTLE:
        time.sleep(THROTTLE)
    req = urllib.request.Request(url, headers={"User-Agent": UA})
    with urllib.request.urlopen(req, timeout=60) as r:
        return r.read()


def log_source(exercise, file, url, author, licence):
    path = os.path.join(OUT, "SOURCES.md")
    new = not os.path.exists(path)
    with open(path, "a") as f:
        if new:
            f.write("# Reference photo sources\n\nPose references only; never shipped or shown.\n\n"
                    "| Exercise | File | Source | Author | Licence |\n|---|---|---|---|---|\n")
        f.write(f"| {exercise} | {file} | {url} | {author} | {licence} |\n")


def fetch_fedb(ex):
    folder = FEDB_MAP[ex]
    d = os.path.join(OUT, ex)
    os.makedirs(d, exist_ok=True)
    for i, name in ((0, "start"), (1, "end")):
        url = f"{FEDB}{folder}/{i}.jpg"
        open(os.path.join(d, f"{name}.jpg"), "wb").write(get(url))
        log_source(ex, f"{ex}/{name}.jpg", url, "free-exercise-db contributors", "Unlicense (public domain)")
    print(f"{ex}: free-exercise-db start + end")


def fetch_commons(ex, limit=6):
    q = urllib.parse.urlencode({
        "action": "query", "format": "json", "generator": "search", "gsrnamespace": 6,
        "gsrsearch": COMMONS_QUERIES[ex] + " filetype:bitmap", "gsrlimit": 25,
        "prop": "imageinfo", "iiprop": "url|extmetadata|size", "iiurlwidth": 1024})
    data = json.loads(get("https://commons.wikimedia.org/w/api.php?" + q))
    d = os.path.join(OUT, ex, "candidates")
    os.makedirs(d, exist_ok=True)
    kept = 0
    for page in sorted(data.get("query", {}).get("pages", {}).values(), key=lambda p: p.get("index", 0)):
        info = page["imageinfo"][0]
        meta = info.get("extmetadata", {})
        lic = meta.get("LicenseShortName", {}).get("value", "").strip()
        if not ALLOWED.match(lic) or info.get("height", 0) < 500:
            continue
        author = re.sub("<[^>]+>", "", meta.get("Artist", {}).get("value", "unknown")).strip()[:80]
        name = f"candidate-{kept + 1}.jpg"
        open(os.path.join(d, name), "wb").write(get(info["thumburl"]))
        log_source(ex, f"{ex}/candidates/{name}", info["descriptionurl"], author, lic)
        kept += 1
        if kept >= limit:
            break
    print(f"{ex}: {kept} Commons candidates ({'none allowed, use the drawn skeleton only' if kept == 0 else 'pick by camera angle'})")


def main(selected):
    for ex in selected or list(FEDB_MAP) + list(COMMONS_QUERIES):
        try:
            fetch_fedb(ex) if ex in FEDB_MAP else fetch_commons(ex)
        except Exception as e:  # keep going; a missing photo only means the skeleton reference stands alone
            print(f"{ex}: failed ({e})")


if __name__ == "__main__":
    args = sys.argv[1:]
    if "--throttle" in args:
        i = args.index("--throttle")
        THROTTLE = float(args[i + 1])
        del args[i:i + 2]
    main(args)
