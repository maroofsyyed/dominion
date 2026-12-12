#!/usr/bin/env bash
# Fails if a Release build of Dominion contains any demo-mode code (DemoMode, DemoPoseSource,
# DemoMotion, DemoHistory, Synthetic, DemoBackdrop). Demo mode is debug-only by construction
# (#if DEBUG); this proves it on the real binary. Used by CI and by ui-verify.
#
#   scripts/check-release-clean.sh               # builds Release for generic iOS, unsigned
#   scripts/check-release-clean.sh path/to/App.app   # checks an existing build
set -euo pipefail
ROOT="$(cd "$(dirname "$0")/.." && pwd)"

APP="${1:-}"
if [[ -z "$APP" ]]; then
  BUILD="$ROOT/build/release-check"
  mkdir -p "$ROOT/build"
  XCODEGEN="$(command -v xcodegen || echo "$HOME/.local/xcodegen/bin/xcodegen")"
  (cd "$ROOT/App" && "$XCODEGEN" generate --quiet)
  xcodebuild -project "$ROOT/App/Dominion.xcodeproj" -scheme Dominion -configuration Release \
    -destination 'generic/platform=iOS' -derivedDataPath "$BUILD" CODE_SIGNING_ALLOWED=NO build \
    > "$BUILD.log" 2>&1 || { tail -30 "$BUILD.log"; exit 1; }
  APP="$BUILD/Build/Products/Release-iphoneos/Dominion.app"
fi

# Every Mach-O in the bundle: the executable, a debug dylib if any, embedded frameworks.
# Every demo type and every launch argument (demoWorkout, demoStage, demoScript, demoHistory, demoReset…, demoSkip…).
PATTERN='Demo(Mode|PoseSource|Motion|History|Backdrop|Script)|9Synthetic|demo(Workout|Stage|Script|History|Target|Ghost|TrainedToday|RepSeconds|ResetOnboarding|SkipOnboarding)'
HITS=""
CHECKED=0
while IFS= read -r -d '' f; do
  file -b "$f" | grep -q "Mach-O" || continue
  CHECKED=$((CHECKED + 1))
  FOUND="$( { nm -a "$f" 2>/dev/null; strings -a "$f"; } | grep -E "$PATTERN" | sort -u | head -5 || true)"
  [[ -n "$FOUND" ]] && HITS+="${f#"$APP"/}:"$'\n'"$FOUND"$'\n'
done < <(find "$APP" -type f -print0)
[[ $CHECKED -gt 0 ]] || { echo "No binaries found in $APP" >&2; exit 1; }
if [[ -n "$HITS" ]]; then
  echo "Build contains demo code:" >&2
  echo "$HITS" >&2
  exit 1
fi
echo "Clean: no demo-mode symbols or strings in $CHECKED binaries of $(basename "$APP")."
