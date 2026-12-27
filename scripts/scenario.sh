#!/bin/zsh
# Build the dev app, put it on a simulator or a plugged-in iPhone, and open one test scenario.
#
#   scripts/scenario.sh <simulator or iPhone UDID> [empty-library|sample-practices|my-recordings]
#
# my-recordings copies up to 12 practices from the Mac app's library (read only) into
# ~/Ichido-scenario-data, outside git, and from there into the app. It only ever writes to
# Documents/IchidoScenarioData inside the app.
set -euo pipefail

TARGET="${1:?usage: scripts/scenario.sh <simulator or iPhone UDID> [scenario]}"
SCENARIO="${2:-sample-practices}"
BUNDLE_ID="com.gowtham1729.ichido"
OUT="$HOME/Ichido-scenario-data"
ROOT="${0:A:h}/.."
export DEVELOPER_DIR="${DEVELOPER_DIR:-/Applications/Xcode.app/Contents/Developer}"

# Not a pipe into grep: with pipefail, grep leaving early would count as "not a simulator".
if [[ "$(xcrun simctl list devices)" == *"($TARGET)"* ]]; then
  SIMULATOR=1
  SIGNING=(CODE_SIGNING_ALLOWED=NO)
  SDK=iphonesimulator
else
  SIMULATOR=0
  SIGNING=(-allowProvisioningUpdates)
  SDK=iphoneos
fi

# Release, like Run in Xcode: audio analysis is very slow in Debug.
xcodebuild -quiet -project "$ROOT/ios/Ichido.xcodeproj" -scheme Ichido -configuration Release \
  -destination "id=$TARGET" -derivedDataPath "$ROOT/.build/scenario" $SIGNING build
APP="$ROOT/.build/scenario/Build/Products/Release-$SDK/Ichido.app"

if (( SIMULATOR )); then
  xcrun simctl bootstatus "$TARGET" -b >/dev/null
  xcrun simctl install "$TARGET" "$APP"
else
  xcrun devicectl device install app --device "$TARGET" "$APP" >/dev/null
fi

if [[ "$SCENARIO" == my-recordings ]]; then
  rm -rf "$OUT"
  python3 - "$HOME/Library/Application Support/VoiceCoach" "$OUT" <<'PY'
import json, shutil, sys
from pathlib import Path

source, out = Path(sys.argv[1]), Path(sys.argv[2])
index = json.loads((source / "session-library.json").read_text())

def files(practice):
    reference = (practice.get("mimicReference") or {}).get("take")
    for take in practice.get("takes", []) + ([reference] if reference else []):
        yield take["audioFileName"]
        yield f"take-{take['id']}.analysis.json"

def complete(practice):
    folder = source / "Sessions" / practice["id"]
    names = list(files(practice))
    return bool(names) and all((folder / name).is_file() for name in names)

def other_language(practice):
    return not (practice.get("transcriptionLocaleIdentifier") or "en").startswith("en")

# Other languages first, then the practices with the most takes.
ranked = sorted(
    filter(complete, index["sessions"]),
    key=lambda p: (other_language(p), len(p.get("takes", []))), reverse=True)[:12]
for practice in ranked:
    for name in files(practice):
        target = out / "Sessions" / practice["id"] / name
        target.parent.mkdir(parents=True, exist_ok=True)
        shutil.copy2(source / "Sessions" / practice["id"] / name, target)
(out / "session-library.json").write_text(
    json.dumps({"schemaVersion": index["schemaVersion"], "sessions": ranked}))
print(f"Copied {len(ranked)} practices from the Mac library")
PY
  if (( SIMULATOR )); then
    DATA="$(xcrun simctl get_app_container "$TARGET" "$BUNDLE_ID" data)/Documents/IchidoScenarioData"
    rm -rf "$DATA"
    mkdir -p "${DATA:h}"
    cp -R "$OUT" "$DATA"
  else
    # Never add --remove-existing-content: it erases the app's whole data container on an
    # iPhone, including the real library.
    xcrun devicectl device copy to --device "$TARGET" --domain-type appDataContainer \
      --domain-identifier "$BUNDLE_ID" --source "$OUT" \
      --destination Documents/IchidoScenarioData >/dev/null
  fi
fi

if (( SIMULATOR )); then
  xcrun simctl launch --terminate-running-process "$TARGET" "$BUNDLE_ID" -ichido-scenario "$SCENARIO"
else
  xcrun devicectl device process launch --terminate-existing --device "$TARGET" "$BUNDLE_ID" \
    -ichido-scenario "$SCENARIO"
fi
