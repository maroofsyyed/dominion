#!/usr/bin/env bash
# One step from a fresh checkout to Dominion running on a plugged-in iPhone.
#
#   scripts/run-on-device.sh            # build, install and launch on the first connected iPhone
#   DEVELOPMENT_TEAM=ABCDE12345 scripts/run-on-device.sh
#
# The signing team is read from $DEVELOPMENT_TEAM, then App/.team (gitignored), then the first
# Apple Development certificate in your keychain, then the team Xcode lists for your Apple ID. Once it works, the team is saved to App/.team.
set -euo pipefail

ROOT="$(cd "$(dirname "$0")/.." && pwd)"
APP_DIR="$ROOT/App"
BUILD_DIR="$ROOT/build/device"
BUNDLE_ID="com.maroofsyyed.dominion"

step() { printf '\n\033[1;32m==>\033[0m %s\n' "$1"; }
fail() { printf '\n\033[1;31mError:\033[0m %s\n' "$1" >&2; exit 1; }

# 1. XcodeGen
XCODEGEN="$(command -v xcodegen || true)"
[[ -z "$XCODEGEN" && -x "$HOME/.local/xcodegen/bin/xcodegen" ]] && XCODEGEN="$HOME/.local/xcodegen/bin/xcodegen"
[[ -n "$XCODEGEN" ]] || fail "XcodeGen not found. Install it (brew install xcodegen) or unzip it into ~/.local/xcodegen."

# 2. Signing team
TEAM="${DEVELOPMENT_TEAM:-}"
[[ -z "$TEAM" && -f "$APP_DIR/.team" ]] && TEAM="$(tr -d '[:space:]' < "$APP_DIR/.team")"
if [[ -z "$TEAM" ]]; then
  # The OU of an Apple Development certificate is the team ID.
  CERT="$(security find-certificate -a -c "Apple Development" -p 2>/dev/null | awk '/BEGIN/{c=""} {c=c $0 "\n"} /END/{print c; exit}')"
  [[ -n "$CERT" ]] && TEAM="$(printf '%s' "$CERT" | openssl x509 -noout -subject 2>/dev/null | sed -nE 's/.*OU ?= ?([A-Z0-9]{10}).*/\1/p')"
fi
if [[ -z "$TEAM" ]]; then
  # Right after adding an Apple ID there is no certificate yet, but Xcode already lists the team.
  TEAM="$(defaults export com.apple.dt.Xcode - 2>/dev/null | /usr/bin/python3 -c '
import plistlib, sys
def walk(o):
    if isinstance(o, dict):
        t = o.get("teamID")
        if isinstance(t, str) and len(t) == 10: yield t
        for v in o.values(): yield from walk(v)
    elif isinstance(o, list):
        for v in o: yield from walk(v)
try: print(next(walk(plistlib.loads(sys.stdin.buffer.read()))))
except Exception: pass
' || true)"
fi
[[ -n "$TEAM" ]] || fail "No signing team. In Xcode open Settings > Accounts, add your Apple ID, then run this again
       (or pass DEVELOPMENT_TEAM=<your 10-character team ID>)."

# 3. Device
step "Looking for a connected iPhone"
DEVICES_JSON="$(mktemp)"
xcrun devicectl list devices --json-output "$DEVICES_JSON" >/dev/null 2>&1 || true
DEVICE_ID="$(/usr/bin/python3 - "$DEVICES_JSON" <<'PY'
import json, sys
try:
    devices = json.load(open(sys.argv[1]))["result"]["devices"]
except Exception:
    sys.exit(0)
for d in devices:
    hw = d.get("hardwareProperties", {})
    if hw.get("platform") == "iOS" and d.get("connectionProperties", {}).get("pairingState") == "paired":
        print(hw.get("udid") or d.get("identifier")); break
PY
)"
rm -f "$DEVICES_JSON"
[[ -n "$DEVICE_ID" ]] || fail "No paired iPhone found. Plug it in, unlock it, tap Trust, and turn on
       Settings > Privacy & Security > Developer Mode (the phone restarts once)."
echo "iPhone: $DEVICE_ID   team: $TEAM"

# 4. Build
step "Generating the Xcode project"
(cd "$APP_DIR" && "$XCODEGEN" generate --quiet)

mkdir -p "$ROOT/build"
step "Building (Release, signed for your team)"
xcodebuild -project "$APP_DIR/Dominion.xcodeproj" -scheme Dominion -configuration Release \
  -destination "id=$DEVICE_ID" -derivedDataPath "$BUILD_DIR" \
  -allowProvisioningUpdates DEVELOPMENT_TEAM="$TEAM" CODE_SIGN_STYLE=Automatic \
  build 2>&1 | tee "$BUILD_DIR.log" | grep -E "error:|warning: .*Dominion/|BUILD (SUCCEEDED|FAILED)" || true
grep -q "BUILD SUCCEEDED" "$BUILD_DIR.log" || fail "Build failed. Full log: $BUILD_DIR.log"
echo "$TEAM" > "$APP_DIR/.team"

APP_PATH="$BUILD_DIR/Build/Products/Release-iphoneos/Dominion.app"

# 5. Install and launch
step "Installing"
xcrun devicectl device install app --device "$DEVICE_ID" "$APP_PATH"

step "Launching"
if ! xcrun devicectl device process launch --device "$DEVICE_ID" "$BUNDLE_ID"; then
  echo
  echo "Installed, but iOS blocked the launch. On a free Apple ID, open Settings > General >"
  echo "VPN & Device Management on the iPhone, trust your developer certificate, then tap the Dominion icon."
fi
step "Done. Dominion is on your iPhone."
