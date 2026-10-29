#!/usr/bin/env bash
# Builds the app (Debug) and opens it in the iOS Simulator with sample data, so the picture can be seen without clicking
# through Xcode. The DEBUG launch arguments are the UI tests' (`UITests/Support/LaunchScenario.swift`): a scenario fills the
# store with sample readouts and opens Home.
#
# Usage (repository root, on a Mac with Xcode 26 and xcodegen):
#   tools/run-simulator.sh                      # Home with calibrated sample data, light
#   tools/run-simulator.sh homeSteepRain dark   # a steep, rainy day in the dark appearance
# Scenarios: homeCalibrated, homeSteepRain, homeFirstRun, homeAppleWatchOnly, homeBodyAgeCalibrating, unlockedWithHistory,
# fresh (onboarding). The simulator is "iPhone 17 Pro" unless SIM_NAME says otherwise (else the first available iPhone).
set -euo pipefail
cd "$(dirname "$0")/.."

SCENARIO=${1:-homeCalibrated}
APPEARANCE=${2:-}
SIM_NAME=${SIM_NAME:-"iPhone 17 Pro"}
DERIVED=/tmp/longroad-simulator-build

# The list is read once and matched from a variable: under pipefail, `xcrun … | grep -q` (or `| head -1`) can fail on the writer's
# SIGPIPE and read as "not found", or stop the script under `set -e`.
SIMULATORS=$(xcrun simctl list devices available)
if ! grep -qF "${SIM_NAME} (" <<<"${SIMULATORS}"; then
  SIM_NAME=$(sed -nE 's/^ +(iPhone[^(]*[^ (]) +\(.*/\1/p' <<<"${SIMULATORS}" | awk 'NR == 1')
fi
UDID=$(grep -F "${SIM_NAME} (" <<<"${SIMULATORS}" | awk 'NR == 1' | sed -E 's/.*\(([0-9A-F-]{36})\).*/\1/')
echo "== ${SIM_NAME} (${UDID}), scenario ${SCENARIO}${APPEARANCE:+, ${APPEARANCE}}"

tools/generate-project.sh
echo "== building (log /tmp/longroad-simulator-build.log)"
if ! xcodebuild build -project Longroad.xcodeproj -scheme Longroad -configuration Debug \
    -destination "platform=iOS Simulator,id=${UDID}" -derivedDataPath "${DERIVED}" >/tmp/longroad-simulator-build.log 2>&1; then
  grep -E 'error:' /tmp/longroad-simulator-build.log | sort -u | head -40
  echo "Build failed; the errors are above and the full log is /tmp/longroad-simulator-build.log." >&2
  exit 1
fi

APP="${DERIVED}/Build/Products/Debug-iphonesimulator/Longroad.app"
xcrun simctl boot "${UDID}" 2>/dev/null || true
open -a Simulator
xcrun simctl bootstatus "${UDID}" -b >/dev/null
xcrun simctl install "${UDID}" "${APP}"
xcrun simctl terminate "${UDID}" com.longroad.app 2>/dev/null || true
ARGS=(-DVUITest "${SCENARIO}")
if [ -n "${APPEARANCE}" ]; then ARGS+=(-DVColorScheme "${APPEARANCE}"); fi
xcrun simctl launch "${UDID}" com.longroad.app "${ARGS[@]}"
echo "== running in the Simulator"
