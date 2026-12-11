#!/usr/bin/env bash
# Screenshots of every demo-mode state on a small and a large iPhone simulator, plus the non-workout
# screens at the largest Dynamic Type size. Output: screenshots/<device>/<state>.png (gitignored).
# Used by the design pass (design-review, ui-verify).
#
#   scripts/screenshots.sh                  # build, then shoot everything
#   SKIP_BUILD=1 scripts/screenshots.sh     # reuse build/sim
#   ONLY=workout-fault scripts/screenshots.sh
set -euo pipefail
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
BUNDLE=com.maroofsyyed.dominion
APP="$ROOT/build/sim/Build/Products/Debug-iphonesimulator/Dominion.app"
OUT="$ROOT/screenshots"
SMALL="${SMALL:-iPhone 13 mini}"
LARGE="${LARGE:-iPhone 16 Pro Max}"

if [[ -z "${SKIP_BUILD:-}" ]]; then
  mkdir -p "$ROOT/build"
  XCODEGEN="$(command -v xcodegen || echo "$HOME/.local/xcodegen/bin/xcodegen")"
  (cd "$ROOT/App" && "$XCODEGEN" generate --quiet)
  xcodebuild -project "$ROOT/App/Dominion.xcodeproj" -scheme Dominion \
    -destination 'generic/platform=iOS Simulator' -derivedDataPath "$ROOT/build/sim" build \
    > "$ROOT/build/sim.log" 2>&1 || { grep -E "error:" "$ROOT/build/sim.log" | head; exit 1; }
fi

# name | seconds to wait | launch arguments
W="-demoSkipOnboarding YES -demoHistory 14"
STATES=(
  "onboarding|3|-demoResetOnboarding YES"
  "list-first-run|3|-demoSkipOnboarding YES -demoHistory 0"
  "list-history|3|$W"
  "progress|4|$W -demoWorkout squat -demoStage history"
  "progress-plank|4|$W -demoWorkout plank -demoStage history"
  "progress-empty|4|-demoSkipOnboarding YES -demoHistory 0 -demoStage history"
  "workout-setup|5|$W -demoWorkout squat -demoStage setup"
  "workout-live|7|$W -demoWorkout squat -demoScript clean -demoStage live"
  "workout-fault|8.6|$W -demoWorkout squat -demoScript faults -demoStage live"
  "workout-lost|12|$W -demoWorkout squat -demoScript lost -demoStage live"
  "workout-hold|10|$W -demoWorkout plank -demoScript hold -demoStage live"
  "workout-pushup-fault|8.6|$W -demoWorkout push-up -demoScript faults -demoStage live"
  "review|14|$W -demoWorkout squat -demoScript faults -demoStage review"
  "rest|14|$W -demoWorkout squat -demoScript clean -demoStage rest"
)
# Non-workout screens, shot again at the largest accessibility text size.
LARGE_TYPE=(onboarding list-first-run list-history progress progress-empty)

device_id() {
  xcrun simctl list devices available -j | /usr/bin/python3 -c '
import json, sys
name = sys.argv[1]
for runtime, devs in json.load(sys.stdin)["devices"].items():
    for d in devs:
        if d["name"] == name: print(d["udid"]); sys.exit()
' "$1"
}

ensure_device() {
  local name="$1" id
  id="$(device_id "$name")"
  if [[ -z "$id" ]]; then
    local type runtime
    type="$(xcrun simctl list devicetypes -j | /usr/bin/python3 -c '
import json, sys
for t in json.load(sys.stdin)["devicetypes"]:
    if t["name"] == sys.argv[1]: print(t["identifier"]); break' "$name")"
    runtime="$(xcrun simctl list runtimes -j | /usr/bin/python3 -c '
import json, sys
rs = [r for r in json.load(sys.stdin)["runtimes"] if r["platform"] == "iOS" and r["isAvailable"]]
print(rs[-1]["identifier"] if rs else "")')"
    [[ -n "$type" && -n "$runtime" ]] || { echo "No simulator type '$name' or no iOS runtime" >&2; return 1; }
    id="$(xcrun simctl create "$name" "$type" "$runtime")"
  fi
  echo "$id"
}

shoot() {
  local dev="$1" folder="$2" entry="$3"
  local name="${entry%%|*}" rest="${entry#*|}"
  local wait="${rest%%|*}" args="${rest#*|}"
  [[ -n "${ONLY:-}" && "$name" != "$ONLY" ]] && return 0
  xcrun simctl terminate "$dev" "$BUNDLE" >/dev/null 2>&1 || true
  # shellcheck disable=SC2086
  xcrun simctl launch "$dev" "$BUNDLE" $args >/dev/null
  sleep "$wait"
  xcrun simctl io "$dev" screenshot "$folder/$name.png" >/dev/null 2>&1
  echo "  $folder/$name.png"
}

for DEVICE in "$SMALL" "$LARGE"; do
  ID="$(ensure_device "$DEVICE")"
  xcrun simctl boot "$ID" 2>/dev/null || true
  xcrun simctl bootstatus "$ID" -b >/dev/null
  xcrun simctl install "$ID" "$APP"
  xcrun simctl status_bar "$ID" override --time 9:41 --batteryState charged --batteryLevel 100 2>/dev/null || true
  FOLDER="$OUT/$(echo "$DEVICE" | tr ' ' '-')"
  mkdir -p "$FOLDER"
  echo "$DEVICE"
  xcrun simctl ui "$ID" content_size large
  for entry in "${STATES[@]}"; do shoot "$ID" "$FOLDER" "$entry"; done
  xcrun simctl ui "$ID" content_size accessibility-extra-extra-extra-large
  for entry in "${STATES[@]}"; do
    name="${entry%%|*}"
    [[ " ${LARGE_TYPE[*]} " == *" $name "* ]] || continue
    rest="${entry#*|}"
    shoot "$ID" "$FOLDER" "$name-ax5|$rest"
  done
  xcrun simctl ui "$ID" content_size large
  xcrun simctl terminate "$ID" "$BUNDLE" >/dev/null 2>&1 || true
done
