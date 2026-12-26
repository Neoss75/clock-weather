#!/bin/bash
# Runs the Debug build in an iPhone simulator and takes one screenshot per page.
set -uo pipefail
APP=build/dd/Build/Products/Debug-iphonesimulator/Clock.app
ID=com.neoss75.clock
mkdir -p shots
# macOS has no "timeout": a stuck simulator must not hang the job
t() { local s="$1"; shift; perl -e 'alarm shift; exec @ARGV' "$s" "$@"; }
DEV=""
for RUNTIME in $(xcrun simctl list runtimes | grep -E '^iOS 2[6-9]' | sort -rV | awk '{print $NF}'); do
  for TYPE in $(xcrun simctl list devicetypes | grep -E 'iPhone 1[6-9] Pro Max' | sort -rV | grep -oE 'com\.apple\.CoreSimulator\.SimDeviceType\.[A-Za-z0-9-]+'); do
    if DEV=$(xcrun simctl create clock "$TYPE" "$RUNTIME" 2>/dev/null); then break 2; fi
    DEV=""
  done
done
[ -n "$DEV" ] || { echo "::error::no iPhone simulator can be made here"; exit 1; }
xcrun simctl boot "$DEV"
t 420 xcrun simctl bootstatus "$DEV" -b | tail -n 2
t 120 xcrun simctl install "$DEV" "$APP" || exit 1
# A new simulator can hang for minutes before it starts any app. Wait for one of Apple's own, so that a slow
# simulator is not taken for a fault of ours.
warm=no
for i in 1 2 3 4 5 6 7 8 9 10; do
  if t 60 xcrun simctl launch "$DEV" com.apple.Preferences; then warm=yes; break; fi
  echo "the simulator is not ready yet ($i)"; sleep 3
done
[ $warm = yes ] || { echo "::error::the simulator starts no app at all, not even Settings"; exit 1; }
bad=0
shot() {
  local name="$1"; shift
  # a simulator that has just started can be too slow for the first launch: try 3 times
  local ok=1 i
  for i in 1 2 3; do
    t 60 xcrun simctl launch --terminate-running-process "$DEV" $ID "$@" -AppleLanguages "(ru)" -AppleLocale ru_RU && { ok=0; break; }
    echo "$name: launch $i was too slow or failed"
  done
  [ $ok = 0 ] || { echo "::error::$name: the app does not start"; bad=1; }
  sleep 6
  # not "| grep -q": it closes the pipe early, and with pipefail a running app then counts as closed
  local running; running=$(xcrun simctl spawn "$DEV" launchctl list)
  [[ "$running" == *"$ID"* ]] || { echo "::error::$name: the app has closed"; bad=1; }
  t 60 xcrun simctl io "$DEV" screenshot "shots/$name.png" || bad=1
}
for p in 0 1 2 3 4 5 6 7 8 9 10 11 12 13 14 15 16 17 18 19 20 21 22; do shot "gallery-$p" -gallery -page "$p"; done
shot home
shot week -demo
exit $bad
