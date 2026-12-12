#!/usr/bin/env python3
"""Prints the joint and angle targets for every exercise, straight from the spec JSON, as Markdown.

The same numbers drive the video prompts (docs/VIDEO_PROMPTS.md "Joint and angle targets"), the synthetic
pose videos for motion transfer, and the QA gate, so they can never disagree. Re-run after any spec change:

    python3 scripts/pose_targets.py > /tmp/targets.md   # then paste into VIDEO_PROMPTS.md
"""
import json, glob, sys, os
ROOT = os.path.join(os.path.dirname(__file__), "..")
# Hand-set demo targets where the product wants a specific look beyond "past the threshold".
DEMO_AIM = {"squat": 75, "squat-front": -0.1}  # hip crease just below the top of the knee
_J={'hip':'hip','knee':'knee','ankle':'ankle','shoulder':'shoulder','elbow':'elbow','wrist':'wrist','nose':'head','ear':'ear','neck':'neck'}
def mdesc(name,m):
    p=m['points']; k=m['type']
    if k=='angle': return f"{p[1]} angle ({p[0]}–{p[1]}–{p[2]})"
    if k=='inclination': return f"{p[0]}→{p[1]} line from {m.get('reference','vertical')}"
    if k=='lineDeviation': return f"{p[1]} offset from the {p[0]}–{p[2]} line"
    if k=='widthRatio': return f"{'/'.join(p)} width ratio"
    if k=='verticalOffset': return f"{p[0]} height relative to {p[1]}"
    if k=='tilt': return f"{p[0]} left–right tilt"
    return name
def fmt(v,k): return f"{v:g}°" if k in('angle','inclination','tilt') else f"{v:g}"
out=[]
for f in sorted(glob.glob(os.path.join(ROOT,'Packages/FormEngine/Sources/FormEngine/Resources/Exercises/*.json'))):
    s=json.load(open(f)); M=s['metrics']; lines=[]
    if s.get('reps'):
        r=s['reps']; m=M[r['metric']]; k=m['type']; d=mdesc(r['metric'],m)
        down = r['peak']<r['start']
        aim = DEMO_AIM.get(s['id'], r['peak']-12 if down else r['peak']+12)
        lines.append(f"start position: {d} {'≥' if down else '≤'} {fmt(r['start'],k)}")
        lines.append(f"peak of the rep: {d} {'≤' if down else '≥'} {fmt(r['peak'],k)} (the demo aims for about {fmt(aim,k)}, clearly past the line)")
        for c in r.get('gate') or []:
            mm=M[c['metric']]; lines.append(f"throughout: {mdesc(c['metric'],mm)}"+(f" ≥ {fmt(c['min'],mm['type'])}" if c.get('min') is not None else '')+(f" ≤ {fmt(c['max'],mm['type'])}" if c.get('max') is not None else ''))
    if s.get('hold'):
        for c in s['hold']['conditions']:
            mm=M[c['metric']]; lines.append(f"hold: {mdesc(c['metric'],mm)}"+(f" ≥ {fmt(c['min'],mm['type'])}" if c.get('min') is not None else '')+(f" ≤ {fmt(c['max'],mm['type'])}" if c.get('max') is not None else ''))
    for x in s['faults']:
        mm=M[x['metric']]; k=mm['type']
        lim = f"> {fmt(x['above'],k)}" if x.get('above') is not None else f"< {fmt(x['below'],k)}"
        lines.append(f"fault `{x['id']}` if {mdesc(x['metric'],mm)} {lim} (correct clip keeps a clear margin; mistake clip goes past it)")
    out.append((s['id'],s['name'],s['cameraView'],lines))
for i,n,c,l in out:
    print(f"### {i}: {n} ({c})"); [print("- "+x) for x in l]; print()
