#!/bin/zsh
# Check the guards in device-ui.sh with fake Xcode tools and a fake queue. Touches no device.
set -euo pipefail
ROOT="${0:A:h}/.."
WORK="$(mktemp -d)"
trap 'rm -rf "$WORK"' EXIT
mkdir -p "$WORK/bin" "$WORK/repo/scripts" "$WORK/repo/.build/device-ui/phone/Build/Products"
cp "$ROOT/scripts/device-ui.sh" "$WORK/repo/scripts/"
touch "$WORK/repo/.build/device-ui/phone/Build/Products/a.xctestrun"

print abc123 > "$WORK/repo/.build/device-ui/phone/revision"

cat > "$WORK/bin/xcrun" <<'FAKE'
#!/bin/zsh
case "$*" in
  *"simctl list"*) print "no simulators" ;;
  *lockState*) print "passcodeRequired: ${LOCKED:-false}" ;;
  *"info apps"*) print "Ichido com.gowtham1729.ichido" ;;
  *displays*) print "Main display backlight state: backlight is ${LIGHT:-off}" ;;
  *processes*)
    [[ -z "${NO_PROCESSES:-}" ]] || exit 1
    print "9   /private/Personal.app/Personal"
    [[ -z "${PID-42}" ]] || print "${PID-42}   /private/x/Ichido.app/Ichido   " ;;
  *xcresulttool*) print -r -- "$RESULT" ;;
esac
FAKE
cat > "$WORK/bin/xcodebuild" <<'FAKE'
#!/bin/zsh
print started >> "$STARTED"
[[ -z "${NO_AUTH:-}" ]] || { print "Failed to initialize: failed to initialize for UI testing"; exit 65; }
print "EVIDENCE launch\nprivate line\nTest Case test1OpensSamplePractices passed"
exit "${XCODE_EXIT:-0}"
FAKE
cat > "$WORK/bin/queue" <<'FAKE'
#!/bin/zsh
[[ "$*" == "check GOW-1 iphone" ]] || exit 1
(( ${QUEUE_EXIT:-0} == 0 )) || exit $QUEUE_EXIT
print "GO #7 GOW-1 iphone abcdef1234\n${QUEUE_LINE-human use change ${NOW:-3}}"
FAKE
chmod +x "$WORK"/bin/*

export PATH="$WORK/bin:$PATH" DEVICE_QUEUE="$WORK/bin/queue" STARTED="$WORK/started"
result() {
  print -r -- '{"testNodes":[{"nodeType":"Test Plan","children":['"$1"']}]}'
}
passed='{"nodeType":"Test Case","nodeIdentifier":"AskAITests/test1OpensSamplePractices()","result":"Passed"}'
export RESULT="$(result "$passed")"
TEST1=(test1OpensSamplePractices)
HELD=(--ticket GOW-1 --rev abcdef1 --change 3)
GOOD=($TEST1 $HELD --replace-pid 42)
failures=0

# expect <started: 0 or 1> <text> <name> [VAR=value ...] -- <run arguments>
expect() {
  local started="$1" text="$2" name="$3" out ran=0
  shift 3
  local settings=()
  while [[ "$1" != -- ]]; do settings+=("$1"); shift; done
  shift
  rm -f "$STARTED"
  out="$(env $settings "$WORK/repo/scripts/device-ui.sh" run phone "$@" 2>&1)" || true
  [[ ! -e "$STARTED" ]] || ran=1
  if [[ "$ran" == "$started" && "$out" == *"$text"* && "$out" != *private* && "$out" != *Personal* ]]; then
    print "ok    $name"
  else
    print "FAIL  $name (started $ran)\n$out"
    failures=$((failures + 1))
  fi
}

expect 1 "Runner abc123, Ichido abcdef1" "result names both revisions" -- $GOOD
expect 1 PASSED "confirmed session runs" -- $GOOD
expect 1 PASSED "closed Ichido needs no PID" PID= -- $TEST1 $HELD
expect 0 "running as PID 42" "running Ichido without confirmation" -- $TEST1 $HELD
expect 0 "running as PID 43" "a different process than confirmed" PID=43 -- $GOOD
expect 0 "already closed" "the confirmed process ended" PID= -- $GOOD
expect 0 "Couldn't read" "unreadable process list" NO_PROCESSES=1 -- $GOOD
expect 0 "Add --rev" "no revision" -- $TEST1 --ticket GOW-1 --change 3 --replace-pid 42
expect 0 "Add --ticket" "no ticket" -- $TEST1 --rev abcdef1 --change 3 --replace-pid 42
expect 0 "at 1234567" "another revision" -- $TEST1 --ticket GOW-1 --rev 1234567 --change 3 --replace-pid 42
expect 0 "asked for the iPhone back" "handback requested" QUEUE_EXIT=5 -- $GOOD
for code in 1 2 3 4 6 99; do
  expect 0 "exit $code" "queue exit $code" QUEUE_EXIT=$code -- $GOOD
done
expect 0 "is 4, not 3" "a person used the iPhone since check" NOW=4 -- $GOOD
expect 0 "is 3, not given" "no change number" -- $TEST1 --ticket GOW-1 --rev abcdef1 --replace-pid 42
expect 0 "doesn't have" "queue answer without a number" QUEUE_LINE= -- $GOOD
expect 0 "doesn't have" "number with extra text" "QUEUE_LINE=human use change 3x" -- $GOOD
expect 0 "is locked" "locked iPhone" LOCKED=true -- $GOOD
expect 0 "screen is on" "screen on" LIGHT=on -- $GOOD
expect 1 PASSED "screen on, attended" LIGHT=on -- $GOOD --attended
expect 0 "Each run is one attempt" "unknown test" -- test3Send $HELD --replace-pid 42
expect 0 "Each run is one attempt" "no test" -- $HELD --replace-pid 42
expect 1 "TEST FAILED" "log says passed, bundle says failed" "RESULT=$(result "${passed/Passed/Failed}")" -- $GOOD
expect 1 "TEST FAILED" "bundle has no test" "RESULT=$(result "")" -- $GOOD
expect 1 "TEST FAILED" "bundle has a second test" "RESULT=$(result "$passed,$passed")" -- $GOOD
expect 1 "SETUP BLOCKED iOS didn" "automation not allowed" NO_AUTH=1 -- $GOOD
expect 1 "TEST FAILED" "xcodebuild failed" XCODE_EXIT=65 -- $GOOD

(( failures == 0 )) || { print "$failures failed"; exit 1; }
print "All guards hold"
