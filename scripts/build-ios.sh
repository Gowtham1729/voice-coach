#!/bin/zsh
# Build the iPhone app for the simulator, unsigned. CI runs this too.
set -euo pipefail
cd "${0:A:h}/.."
if [[ -z "${DEVELOPER_DIR:-}" && -d /Applications/Xcode.app ]]; then
  export DEVELOPER_DIR=/Applications/Xcode.app/Contents/Developer
fi
xcodebuild -project ios/Ichido.xcodeproj -scheme Ichido -configuration Debug \
  -destination 'generic/platform=iOS Simulator' \
  -derivedDataPath .build/ios CODE_SIGNING_ALLOWED=NO -quiet build
echo "Built .build/ios/Build/Products/Debug-iphonesimulator/Ichido.app"
