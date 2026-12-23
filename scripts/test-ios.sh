#!/bin/zsh
# Build the iPhone app and run every test in a temporary iPhone simulator. CI runs this too.
set -euo pipefail
cd "${0:A:h}/.."
if [[ -z "${DEVELOPER_DIR:-}" && -d /Applications/Xcode.app ]]; then
  export DEVELOPER_DIR=/Applications/Xcode.app/Contents/Developer
fi
# A simulator of its own, so an installed Ichido and its library are left alone.
SIMULATOR=$(xcrun simctl create "Ichido tests" "iPhone 17")
trap 'xcrun simctl delete "$SIMULATOR"' EXIT
xcodebuild -project ios/Ichido.xcodeproj -scheme Ichido -destination "id=$SIMULATOR" \
  -derivedDataPath .build/ios -parallel-testing-enabled NO CODE_SIGNING_ALLOWED=NO -quiet test
