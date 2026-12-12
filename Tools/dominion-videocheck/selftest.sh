#!/bin/bash
# Self-test of the QA gate on a synthetic clip (no AI video, no spend).
set -u
cd "$(dirname "$0")"
ROOT=../..
OUT=$(mktemp -d)
GHOST=$ROOT/Packages/FormEngine/Sources/FormEngine/Resources/Ghost/squat.json
BIN=.build/release/dominion-videocheck
swift build -c release >/dev/null 2>&1 || { echo "build failed"; exit 1; }
swift Scripts/make-synthetic-clip.swift "$GHOST" "$OUT/synthetic-squat.mov" || exit 1
fails=0
expect() { # expected-exit description args...
  local want=$1 what=$2; shift 2
  "$BIN" "$@" --report "$OUT/REPORT.md" > "$OUT/last.txt" 2>&1; local got=$?
  if [ "$got" = "$want" ]; then echo "ok   $what"; else echo "FAIL $what (exit $got, wanted $want)"; cat "$OUT/last.txt"; fails=$((fails+1)); fi
}
expect 1 "a drawn figure is not a person: Vision finds no body, the gate rejects it" "$OUT/synthetic-squat.mov" --exercise squat --expect correct
expect 0 "a clean squat trace on a 720x1280 4.3 s clip passes" "$OUT/synthetic-squat.mov" --exercise squat --expect correct --trace-in "$GHOST"
expect 1 "the same clean trace can't pass as a forward-lean mistake" "$OUT/synthetic-squat.mov" --exercise squat --expect fault:forward-lean --trace-in "$GHOST"
[ -f "$OUT/synthetic-squat.sheet.png" ] && echo "ok   contact sheet written" || { echo "FAIL no contact sheet"; fails=$((fails+1)); }
[ -f "$OUT/synthetic-squat.trace.json" ] && echo "ok   trace written next to the clip" || { echo "FAIL no trace"; fails=$((fails+1)); }
echo "--- report"; cat "$OUT/REPORT.md"
echo "artifacts: $OUT"
exit $fails
