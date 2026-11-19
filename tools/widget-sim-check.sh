#!/usr/bin/env bash
# The simulator check of the drawn-figure widgets (the night of 18 November 2026; Roger, after TestFlight 1953.2: the drawn
# prototype widget did not move on his phone). Unattended, on the Mac:
#   1. generate the project and pick (or create) a simulator of its own, "Longroad Widget Check" (an iPhone 17 Pro, or the first
#      iPhone, on the newest iOS runtime), erased so its Home Screen is the default one, booted, its status bar pinned (9:41,
#      full battery) so the clock does not count as motion;
#   2. build the Internal configuration (the only one, with Beta, that has the motion test and the drawn prototype) and run one
#      UI test on it, `LongroadUITests/WidgetSimCheckTests` (the `Longroad Widget Check` scheme: Internal, with a test action):
#      it drives SpringBoard to put "Longroad — motion test (MVP)" and "Longroad — drawn figure (prototype)", both small, on the
#      Home Screen, logging every step with a screenshot, and reports where each widget landed;
#   3. take 48 screenshots of the Home Screen about 0.25 s apart, 12 s (`xcrun simctl io <device> screenshot --type=bmp`; since
#      19 November 2026 long enough for a whole 10 s sequence), and count, for each widget's rectangle, how many different
#      pictures it showed (tools/widget-sim-check/analyze.py: a moving loop shows many, a still one) and how often the figure
#      changed what it does (its ink's width or height stepping beyond the walk's own swing: walking to standing, arms up; two
#      or more is CHANGES ACTION), and every region of the screen that changed, found without the UI test's rectangles;
#   4. save everything in the run's folder: the screenshots (PNG), a contact sheet per widget and per changed region, the UI
#      test's step screenshots and log, xcodebuild's log, report.txt and report.json.
# Each step is logged and the simulator's screen kept after it; a step that fails stops the run with what it saw.
#
# Usage: tools/widget-sim-check.sh [--no-erase] [--skip-test] [--shots N] [--interval S]
#   --no-erase   keep the simulator's Home Screen as it is (by default it is erased first)
#   --skip-test  do not build or run the UI test: only film the Home Screen as it is now (widgets already placed, e.g. by
#                hand); without rectangles, analyze.py reports the regions that change
#   --shots N    the number of screenshots (default 48)
#   --interval S the seconds between screenshots (default 0.25; 0.1 before 19 November 2026)
# Environment: WIDGET_SIM_OUT (the run's folder; default ~/longroad-close-out-logs/widget-sim-<date>-<time>-<commit>),
# LONGROAD_DERIVED_DATA (as tools/mac-close-out.sh: default ~/Library/Developer/Xcode/DerivedData-LongroadCloseOut),
# WIDGET_SIM_DEVICE (the simulator's name; default "Longroad Widget Check").
# Exit status: 0 when the widgets were filmed and counted (the verdict is in the last lines, whatever it is); 1 when a step
# failed; 2 on a usage error. Requires macOS, Xcode 26 and xcodegen. Written for the bash 3.2 that macOS ships.
set -euo pipefail

cd "$(dirname "$0")/.."

ERASE=1
RUN_TEST=1
SHOTS=48
INTERVAL=0.25
USAGE="usage: tools/widget-sim-check.sh [--no-erase] [--skip-test] [--shots N] [--interval S]"
while [ $# -gt 0 ]; do
  case "$1" in
    --no-erase) ERASE=0 ;;
    --skip-test) RUN_TEST=0 ;;
    --shots | --interval)
      [ $# -ge 2 ] || { echo "${USAGE}" >&2; exit 2; }
      if [ "$1" = --shots ]; then SHOTS=$2; else INTERVAL=$2; fi
      shift
      ;;
    *)
      echo "${USAGE}" >&2
      exit 2
      ;;
  esac
  shift
done
case "${SHOTS}" in
  '' | *[!0-9]*) echo "widget-sim-check: --shots takes a whole number" >&2; exit 2 ;;
esac
case "${INTERVAL}" in
  '' | *[!0-9.]* | *.*.* | .) echo "widget-sim-check: --interval takes seconds, like 0.25" >&2; exit 2 ;;
esac

COMMIT=$(git rev-parse --short HEAD 2>/dev/null || echo unknown)
OUT=${WIDGET_SIM_OUT:-${HOME}/longroad-close-out-logs/widget-sim-$(date +%Y%m%d-%H%M%S)-${COMMIT}}
DERIVED=${LONGROAD_DERIVED_DATA:-${HOME}/Library/Developer/Xcode/DerivedData-LongroadCloseOut}
DEVICE_NAME=${WIDGET_SIM_DEVICE:-Longroad Widget Check}
mkdir -p "${OUT}/screens" "${OUT}/shots"
LOG="${OUT}/run.log"
: >"${LOG}"
UDID=""
SCREEN_NUMBER=0

say() {
  echo "widget-sim-check: $*" | tee -a "${LOG}"
}

# The simulator's screen after a step, as screens/<nn>-<name>.png (nothing before the simulator is booted).
keep_screen() {
  [ -n "${UDID}" ] || return 0
  SCREEN_NUMBER=$((SCREEN_NUMBER + 1))
  local file
  file="${OUT}/screens/$(printf '%02d' "${SCREEN_NUMBER}")-$1.png"
  if xcrun simctl io "${UDID}" screenshot --type=png "${file}" >/dev/null 2>&1; then
    say "  screen kept: ${file#"${OUT}"/}"
  fi
}

die() {
  echo "widget-sim-check: FAILED: $*" | tee -a "${LOG}" >&2
  keep_screen failed
  echo "widget-sim-check: the run's folder: ${OUT}" >&2
  exit 1
}

step() {
  say "== $*"
}

[ "$(uname -s)" = Darwin ] || die "this check runs on a Mac (xcrun simctl, xcodebuild)"
command -v xcrun >/dev/null 2>&1 || die "no xcrun: install Xcode"
command -v python3 >/dev/null 2>&1 || die "no python3 (Xcode's command line tools have one)"
say "commit ${COMMIT}, folder ${OUT}"

# ---- 1. The simulator -----------------------------------------------------------------------------------------------------
step "1. the simulator \"${DEVICE_NAME}\""
# The device: an existing one of that name, else a new one of the iPhone 17 Pro type (or the first iPhone type) on the newest
# iOS runtime. Prints "<udid> <state>", or "create <device type> <runtime>" when it must be made.
pick_device() {
  xcrun simctl list -j devices devicetypes runtimes | python3 -I -c '
import json, sys
name = sys.argv[1]
data = json.load(sys.stdin)
for runtime, devices in data["devices"].items():
    for device in devices:
        if device.get("name") == name and device.get("isAvailable", True):
            print(device["udid"], device.get("state", "Shutdown"))
            sys.exit(0)
runtimes = [r for r in data["runtimes"] if r.get("isAvailable") and r.get("platform", r.get("name", "")).startswith("iOS")]
if not runtimes:
    sys.exit("no available iOS simulator runtime")
runtime = sorted(runtimes, key=lambda r: [int(p) for p in r["version"].split(".")])[-1]
types = [t for t in data["devicetypes"] if t.get("productFamily") == "iPhone" or t["name"].startswith("iPhone")]
wanted = [t for t in types if t["name"] == "iPhone 17 Pro"] or types
if not wanted:
    sys.exit("no iPhone simulator type")
print("create", wanted[0]["identifier"], runtime["identifier"])
' "${DEVICE_NAME}"
}
picked=$(pick_device) || die "could not read the simulators (xcrun simctl list): ${picked:-no output}"
case "${picked}" in
  create\ *)
    read -r _ device_type runtime <<<"${picked}"
    say "creating \"${DEVICE_NAME}\" (${device_type}, ${runtime})"
    UDID=$(xcrun simctl create "${DEVICE_NAME}" "${device_type}" "${runtime}") || die "xcrun simctl create failed"
    ;;
  *)
    UDID=${picked%% *}
    ;;
esac
say "device ${UDID}"
if [ "${ERASE}" = 1 ]; then
  xcrun simctl shutdown "${UDID}" >/dev/null 2>&1 || true
  xcrun simctl erase "${UDID}" || die "xcrun simctl erase ${UDID} failed"
  say "erased (the default Home Screen)"
fi
xcrun simctl boot "${UDID}" >/dev/null 2>&1 || true
xcrun simctl bootstatus "${UDID}" -b >>"${LOG}" 2>&1 || die "the simulator did not boot"
# SpringBoard in English: an erased simulator takes the Mac's language (on Roger's Mac, Chinese: "编辑", "完成"), and the UI
# test looks for SpringBoard's English labels. Set the device's language and reboot it once when it is not English yet.
if [ "$(xcrun simctl spawn "${UDID}" defaults read -g AppleLanguages 2>/dev/null | tr -d ' \n()"' | cut -d, -f1)" != "en" ]; then
  xcrun simctl spawn "${UDID}" defaults write -g AppleLanguages -array en
  xcrun simctl spawn "${UDID}" defaults write -g AppleLocale -string en_US
  xcrun simctl shutdown "${UDID}" >/dev/null 2>&1 || true
  xcrun simctl boot "${UDID}" >/dev/null 2>&1 || true
  xcrun simctl bootstatus "${UDID}" -b >>"${LOG}" 2>&1 || die "the simulator did not boot again in English"
  say "set the simulator's language to English (SpringBoard's labels)"
fi
open -a Simulator --args -CurrentDeviceUDID "${UDID}" >/dev/null 2>&1 || true
xcrun simctl status_bar "${UDID}" override --time "9:41" --batteryState charged --batteryLevel 100 \
  --cellularBars 4 --wifiBars 3 >/dev/null 2>&1 || say "  (the status bar could not be pinned: its clock may count as a change)"
sleep 5
keep_screen booted

# ---- 2. Build the Internal configuration and place the widgets ------------------------------------------------------------
RECTS=""
SCREEN_WIDTH_PT=""
if [ "${RUN_TEST}" = 1 ]; then
  step "2. generate the project, build Internal for the simulator, run WidgetSimCheckTests (about 10 minutes)"
  tools/generate-project.sh >>"${LOG}" 2>&1 || die "tools/generate-project.sh failed (see ${LOG})"
  RESULT="${OUT}/widget-sim.xcresult"
  rm -rf "${RESULT}"
  status=0
  TEST_RUNNER_LONGROAD_WIDGET_SIM_CHECK=1 xcodebuild test -project Longroad.xcodeproj -scheme "Longroad Widget Check" \
    -destination "platform=iOS Simulator,id=${UDID}" -derivedDataPath "${DERIVED}" \
    -only-testing:LongroadUITests/WidgetSimCheckTests/testPlaceTheDrawnFigureWidgets -resultBundlePath "${RESULT}" \
    >"${OUT}/xcodebuild.log" 2>&1 || status=$?
  grep -F '[widget-sim]' "${OUT}/xcodebuild.log" | sed 's/^.*\[widget-sim\]/[widget-sim]/' | awk '!seen[$0]++' \
    >"${OUT}/ui-test-steps.log" || true
  if [ -d "${RESULT}" ]; then
    mkdir -p "${OUT}/ui-test"
    xcrun xcresulttool export attachments --path "${RESULT}" --output-path "${OUT}/ui-test" >/dev/null 2>&1 || true
    python3 -I tools/name-screenshots.py "${OUT}/ui-test" >/dev/null 2>&1 || true
    if [ ! -s "${OUT}/ui-test-steps.log" ]; then
      # The log did not echo the test's stdout: the test's own transcript (attachment widget_sim_log).
      find "${OUT}/ui-test" -maxdepth 1 -type f -name 'widget_sim_log*' ! -name '*.png' -exec cat {} + \
        >"${OUT}/ui-test-steps.log" 2>/dev/null || true
    fi
  fi
  sed 's/^/  /' "${OUT}/ui-test-steps.log" | tee -a "${LOG}"
  keep_screen after-ui-test
  if grep -q -E 'Test (Case|case).*skipped|Skipped' "${OUT}/xcodebuild.log" && ! grep -q 'RECT ' "${OUT}/ui-test-steps.log"; then
    die "the UI test was skipped: TEST_RUNNER_LONGROAD_WIDGET_SIM_CHECK did not reach it (see ${OUT}/xcodebuild.log)"
  fi
  if [ "${status}" != 0 ]; then
    failed=$(grep -E 'FAILED |error:' "${OUT}/ui-test-steps.log" "${OUT}/xcodebuild.log" 2>/dev/null | head -5 || true)
    die "the build or the UI test failed (xcodebuild exit ${status}). First lines: ${failed:-none; see ${OUT}/xcodebuild.log}. Step screenshots: ${OUT}/ui-test"
  fi
  SCREEN_WIDTH_PT=$(awk '$2 == "SCREEN" { print $3; exit }' "${OUT}/ui-test-steps.log")
  RECTS=$(awk '$2 == "RECT" && $4 != "unknown" { print $3, $4, $5, $6, $7 }' "${OUT}/ui-test-steps.log")
  if [ -z "${RECTS}" ]; then
    say "  the UI test placed the widgets but found neither one's rectangle: the regions that change are reported instead"
  fi
else
  step "2. skipped (--skip-test): the Home Screen as it is"
fi

# ---- 3. Film the Home Screen ----------------------------------------------------------------------------------------------
step "3. ${SHOTS} screenshots about ${INTERVAL} s apart"
sleep 3
keep_screen before-filming
started=$(python3 -I -c 'import time; print(time.time())')
i=0
while [ "${i}" -lt "${SHOTS}" ]; do
  xcrun simctl io "${UDID}" screenshot --type=bmp "${OUT}/shots/shot-$(printf '%03d' "${i}").bmp" >/dev/null 2>&1 &
  sleep "${INTERVAL}"
  i=$((i + 1))
done
wait
finished=$(python3 -I -c 'import time; print(time.time())')
taken=$(find "${OUT}/shots" -name 'shot-*.bmp' | wc -l | tr -d ' ')
say "  ${taken} screenshot(s) in $(python3 -I -c "print(round(${finished} - ${started}, 2))") s"
[ "${taken}" -ge 2 ] || die "xcrun simctl io screenshot --type=bmp wrote ${taken} screenshot(s)"

# ---- 4. Count the pictures ------------------------------------------------------------------------------------------------
step "4. how many different pictures each widget showed"
if [ -z "${SCREEN_WIDTH_PT}" ]; then
  # Without the UI test's SCREEN line: the device type's width in points, from one screenshot's pixels and the scale 3 of every
  # iPhone the check picks (iPhone 17 Pro: 1206 px, 402 pt).
  width_px=$(python3 -I -c 'import struct, sys; print(abs(struct.unpack_from("<i", open(sys.argv[1], "rb").read(26), 18)[0]))' \
    "${OUT}/shots/shot-000.bmp")
  SCREEN_WIDTH_PT=$((width_px / 3))
fi
set --
while read -r tag x y w h; do
  [ -n "${tag:-}" ] || continue
  set -- "$@" --rect "${tag}" "${x}" "${y}" "${w}" "${h}"
done <<<"${RECTS}"
python3 -I tools/widget-sim-check/analyze.py "${OUT}/shots" --screen-width-pt "${SCREEN_WIDTH_PT}" ${1+"$@"} \
  --interval "${INTERVAL}" --out "${OUT}" \
  | tee -a "${LOG}" || die "tools/widget-sim-check/analyze.py could not read the screenshots"

# The screenshots as PNG (sips ships with macOS), the BMPs removed.
if command -v sips >/dev/null 2>&1; then
  for bmp in "${OUT}"/shots/shot-*.bmp; do
    sips -s format png "${bmp}" --out "${bmp%.bmp}.png" >/dev/null 2>&1 && rm -f "${bmp}"
  done
fi

say "== done: ${OUT}/report.txt, the contact sheets ${OUT}/sheet-*.png, the screenshots ${OUT}/shots/, the UI test's steps ${OUT}/ui-test/"
motion=$(grep -E '^widget motion-test' "${OUT}/report.txt" || echo "widget motion-test: not found by the UI test (see the regions)")
prototype=$(grep -E '^widget prototype' "${OUT}/report.txt" || echo "widget prototype: not found by the UI test (see the regions)")
say "VERDICT ${motion}"
say "VERDICT ${prototype}"
exit 0
