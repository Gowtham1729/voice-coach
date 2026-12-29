#!/bin/zsh
# Try the installed Ichido on a connected iPhone, in Sample practices only. Never sends anything.
# How to run it, and what a person has to do: docs/ios/device-ui.md
#
#   scripts/device-ui.sh build <UDID>           build and sign the test runner
#   scripts/device-ui.sh check <UDID> --ticket <ticket> --rev <commit>    read-only preflight
#   scripts/device-ui.sh run <UDID> <test> --ticket <ticket> --rev <commit> --change <number>
#                            [--own-sample | --replace-pid <PID>] [--attended]
#
# Tests: test1OpensSamplePractices, test2AskAICancelsTwice. Each run is one attempt.
# --change is the number `check` printed. It changes when a person takes the iPhone, and then
# everything `check` showed is out of date. A simulator needs none of these options.
# On an iPhone, --rev is the installed commit and must match your place in the device queue.
# --own-sample says the open Ichido is idle and yours: Sample practices as your last passing run left
# it, with nothing being recorded, saved or picked. The script checks what it can: the same process,
# commit, terminal and change number as that run. A lit screen is then fine and nobody has to be asked.
# Any other running Ichido needs its user's yes, given as --replace-pid <PID>. --attended says that
# person also agreed while the screen is on. Neither is a default.
# It never installs, replaces or removes Ichido. A simulator UDID works too.
set -euo pipefail
SCRIPT="${0:A}"
cd "${SCRIPT:h}/.."
export DEVELOPER_DIR="${DEVELOPER_DIR:-/Applications/Xcode.app/Contents/Developer}"

usage() { sed -n '2,19s/^# \{0,1\}//p' "$SCRIPT" >&2; exit 64; }
# Exit 2: no test ran, so this says nothing about Ichido. Exit 1: the test ran and failed.
fail() { print -u2 -r -- "SETUP BLOCKED $*"; exit 2; }

(( $# >= 2 )) || usage
ACTION="$1" TARGET="$2"
shift 2
BUNDLE_ID=com.gowtham1729.ichido
ATTENDED=0 OWN_SAMPLE=0 TEST="" REV="" REPLACE_PID="" TICKET="" CHANGE=""
while (( $# )); do
  case "$1" in
    test1OpensSamplePractices | test2AskAICancelsTwice) TEST="$1" ;;
    --attended) ATTENDED=1 ;;
    --own-sample) OWN_SAMPLE=1 ;;
    --rev) REV="${2:?}"; shift ;;
    --ticket) TICKET="${2:?}"; shift ;;
    --change) CHANGE="${2:?}"; shift ;;
    --replace-pid) REPLACE_PID="${2:?}"; shift ;;
    *) usage ;;
  esac
  shift
done
(( ! OWN_SAMPLE )) || [[ -z "$REPLACE_PID" ]] || usage

if [[ "$(xcrun simctl list devices)" == *"($TARGET)"* ]]; then
  KIND=simulator SIGNING=(CODE_SIGNING_ALLOWED=NO)
else
  # No -allowProvisioningUpdates: use the profile already on this Mac, never change the account.
  KIND=phone SIGNING=()
fi
OUT=".build/device-ui/$KIND"

check() {
  [[ "$KIND" == phone ]] || return 0
  local info
  info="$(xcrun devicectl device info lockState --device "$TARGET" 2>&1)" ||
    fail "The iPhone isn't connected"
  [[ "$info" == *"passcodeRequired: false"* ]] || fail "The iPhone is locked. Ask its owner to unlock it"
  info="$(xcrun devicectl device info apps --device "$TARGET" --bundle-id "$BUNDLE_ID" 2>&1)"
  [[ "$info" == *"$BUNDLE_ID"* ]] || fail "Ichido isn't installed"
  info="$(xcrun devicectl device info displays --device "$TARGET" 2>&1)"
  SCREEN_ON=1
  [[ "$info" != *"Main display backlight state: backlight is off"* ]] || SCREEN_ON=0
  ICHIDO_PID="$(ichido_pid)"
  if [[ -n "$ICHIDO_PID" ]]; then print "Ichido is running, PID $ICHIDO_PID"; else print "Ichido is not running"; fi
  if (( SCREEN_ON )); then print "The screen is on"; else print "The screen is off"; fi
}

# Only Ichido's own process. The full list would name personal apps.
ichido_pid() {
  local list
  list="$(xcrun devicectl device info processes --device "$TARGET" 2>/dev/null)" ||
    fail "Couldn't read what is running on the iPhone"
  print -r -- "$list" | awk '/\/Ichido\.app\/Ichido *$/ { print $1 }'
}

# This terminal must hold the iPhone for the commit its owner confirmed, and nobody may have asked
# for it back. Prints the grant, the full commit and the human use change number.
queue_grant() {
  [[ -n "$TICKET" ]] || fail "Add --ticket"
  [[ "$REV" =~ '^[0-9a-f]{7,40}$' ]] || fail "Add --rev with the commit on the iPhone"
  local queue="${DEVICE_QUEUE:-scripts/device-queue}" answer exit_code=0
  [[ -x "$queue" ]] || fail "No device queue. Set DEVICE_QUEUE to its path"
  answer="$("$queue" check "$TICKET" iphone 2>/dev/null)" || exit_code=$?
  case "$exit_code" in
    0) ;;
    5) fail "A person asked for the iPhone back. Start nothing, then release it" ;;
    *) fail "The queue didn't confirm the iPhone for $TICKET, exit $exit_code" ;;
  esac
  [[ "$answer" =~ "^GO #([0-9]+) $TICKET iphone (${REV}[0-9a-f]*)"$'\n'"human use change ([0-9]+)$" ]] ||
    fail "The queue doesn't have the iPhone for $TICKET at $REV"
  print -r -- "$match"
}

# Names the copy a passing run leaves open: Sample practices on Recording 2 details, nothing recording
# or open. Only this iPhone, grant, terminal, commit, change number and process match it again.
session() {
  local phone
  phone="$(print -r -- "$TARGET" | shasum -a 256)"
  print -r -- "${phone%% *} $GRANT ${HC_TERMINAL_ID:?} $1"
}

# `run` starts Ichido again, which ends the copy that is open.
check_replacement() {
  if (( OWN_SAMPLE )); then
    [[ -n "${HC_TERMINAL_ID:-}" ]] || fail "--own-sample needs a Herdr terminal"
    [[ -n "$ICHIDO_PID" && "$(cat "$OUT/session" 2>/dev/null)" == "$(session "$ICHIDO_PID")" ]] ||
      fail "This isn't the Sample practices copy your last passing run left open. Ask whoever used it"
    return
  fi
  if [[ "$ICHIDO_PID" != "$REPLACE_PID" ]]; then
    [[ -n "$ICHIDO_PID" ]] || fail "Ichido $REPLACE_PID has already closed. Check the iPhone again"
    fail "Ichido is running as PID $ICHIDO_PID and isn't known to be yours. Ask whoever used it"
  fi
  (( ! SCREEN_ON || ATTENDED )) ||
    fail "The screen is on, so someone may be using the iPhone. Ask, then add --attended"
}

# Stops if this terminal lost the iPhone, or a person took it since `check`.
check_grant() {
  GRANT="$(queue_grant)"
  local now="${GRANT##* }"
  [[ "$now" == "$CHANGE" ]] ||
    fail "Human use change is $now, not ${CHANGE:-given}. Run check again and confirm the sample state"
}

# The result bundle is the proof, not the log: exactly this test, once, passed.
passed_once() {
  xcrun xcresulttool get test-results tests --path "$1" --compact 2>/dev/null | python3 -I -c '
import json, sys

def cases(node):
    if node.get("nodeType") == "Test Case":
        yield node["nodeIdentifier"], node["result"]
    for child in node.get("children", []):
        yield from cases(child)

found = [case for node in json.load(sys.stdin)["testNodes"] for case in cases(node)]
print("RESULT", found)
sys.exit(found != [(f"AskAITests/{sys.argv[1]}()", "Passed")])
' "$TEST"
}

case "$ACTION" in
  build)
    xcodebuild -quiet -project ios/DeviceUI/IchidoDeviceUI.xcodeproj -scheme IchidoDeviceUI \
      -destination "id=$TARGET" -derivedDataPath "$OUT" $SIGNING build-for-testing
    # What `run` reports as tested. The label ends in -dirty for changes that aren't committed.
    git describe --always --abbrev=40 --dirty --exclude '*' > "$OUT/revision"
    print "Built $OUT from $(<"$OUT/revision")"
    ;;
  check)
    [[ "$KIND" == simulator ]] && exit 0
    GRANT="$(queue_grant)"
    check
    print "Human use change ${GRANT##* }"
    ;;
  run)
    [[ -n "$TEST" ]] || usage
    RUNS=("$OUT"/Build/Products/*.xctestrun(N))
    (( $#RUNS == 1 )) || fail "Build the runner first"
    if [[ "$KIND" == phone ]]; then
      check_grant
      check
      check_replacement
      # The same grant right before the iPhone is used, not just the same change number.
      [[ "$(queue_grant)" == "$GRANT" ]] || fail "The queue changed during the checks. Start over with check"
      rm -f "$OUT/session"
    fi
    # The full log and result bundle can name things on the phone, so they never leave this folder.
    SCRATCH="$(mktemp -d)"
    trap 'rm -rf "$SCRATCH"' EXIT
    STATUS=0
    xcodebuild test-without-building -xctestrun "$RUNS[1]" -destination "id=$TARGET" \
      -destination-timeout 30 -collect-test-diagnostics never \
      -resultBundlePath "$SCRATCH/run.xcresult" -only-testing:"IchidoDeviceUI/AskAITests/$TEST" \
      > "$SCRATCH/log" 2>&1 || STATUS=$?
    print "$(date -u +%Y-%m-%dT%H:%M:%SZ) $TEST on $KIND"
    print "Runner ${$(<"$OUT/revision"):-unknown}${REV:+, Ichido $REV}"
    grep -oE '^EVIDENCE .*|BLOCKED [^"]*' "$SCRATCH/log" | uniq || true
    if grep -q 'failed to initialize for UI testing' "$SCRATCH/log"; then
      fail "iOS didn't allow UI automation. Someone has to enter the passcode on the iPhone"
    fi
    if (( STATUS != 0 )) || ! passed_once "$SCRATCH/run.xcresult"; then
      print "TEST FAILED, xcodebuild exit $STATUS"
      exit 1
    fi
    if [[ "$KIND" == phone && -n "${HC_TERMINAL_ID:-}" ]]; then
      session "$(ichido_pid)" > "$OUT/session"
    fi
    print "PASSED"
    ;;
  *) usage ;;
esac
