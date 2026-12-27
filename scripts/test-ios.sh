#!/bin/zsh
# Build the iPhone app and run every test in a temporary iPhone simulator.
set -euo pipefail
cd "${0:A:h}/.."
if [[ -z "${DEVELOPER_DIR:-}" && -d /Applications/Xcode.app ]]; then
  export DEVELOPER_DIR=/Applications/Xcode.app/Contents/Developer
fi

stamp() { print -r -- "$(date -u +%Y-%m-%dT%H:%M:%SZ) $*"; }

# Only clean up a simulator successfully created by this run.
stamp "Creating temporary iPhone 17 simulator"
SIMULATOR=$(xcrun simctl create "Ichido tests" "iPhone 17")
[[ "$SIMULATOR" =~ '^[0-9A-Fa-f]{8}(-[0-9A-Fa-f]{4}){3}-[0-9A-Fa-f]{12}$' ]] || {
  print -u2 'Unexpected simulator identifier'
  exit 1
}
heartbeat_pid=""
cleanup() {
  if [[ -n "$heartbeat_pid" ]]; then
    kill "$heartbeat_pid" 2>/dev/null || true
    wait "$heartbeat_pid" 2>/dev/null || true
  fi
  stamp "Deleting simulator $SIMULATOR"
  xcrun simctl delete "$SIMULATOR" || print -u2 "Could not delete $SIMULATOR"
}
trap cleanup EXIT
trap 'exit 130' INT
trap 'exit 143' TERM

settings=()
if [[ "${GITHUB_ACTIONS:-}" == true ]]; then
  # Optimize acoustic analysis while keeping the Debug scheme and @testable imports.
  settings+=(SWIFT_OPTIMIZATION_LEVEL=-O ENABLE_TESTABILITY=YES)
  # zselect waits in-process so killing the progress reporter leaves no sleep child.
  unsetopt BG_NICE
  zmodload zsh/zselect
  (
    while true; do
      zselect -t 3000 || true
      stamp "xcodebuild still running"
    done
  ) &
  heartbeat_pid=$!
fi

stamp "Starting xcodebuild test on $SIMULATOR ${settings[*]}"
xcodebuild -project ios/Ichido.xcodeproj -scheme Ichido -destination "id=$SIMULATOR" \
  -derivedDataPath .build/ios -parallel-testing-enabled NO CODE_SIGNING_ALLOWED=NO \
  "${settings[@]}" -quiet test
stamp "iPhone tests passed"
