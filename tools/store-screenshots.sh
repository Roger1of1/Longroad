#!/usr/bin/env bash
# App Store screenshots in one command (docs/release/app-store-submission.md, section 4). Run it on the Mac once the
# illustrator's final art is in the app: store screenshots of placeholder art read as an unfinished app.
#
# Usage (repository root, on a Mac with Xcode 26 or later; xcodegen is installed with Homebrew when missing):
#   caffeinate -i tools/store-screenshots.sh                         # English (US), both display sizes
#   caffeinate -i tools/store-screenshots.sh --locales en-US,zh-Hans # also Simplified Chinese
#   tools/store-screenshots.sh --devices iPhone-17-Pro               # one display size
#   tools/store-screenshots.sh --push                                # then commit docs/store-screenshots/ and push this
#                                                                    # work branch (never main)
#
# What it does:
#   1. Uses one simulator per App Store display size, created on the first run on the newest iOS runtime and reused after:
#        iPhone-17-Pro-Max  "Longroad Store iPhone 17 Pro Max"  1320 x 2868  iPhone with Dynamic Island (large display), 6.9-inch
#        iPhone-17-Pro      "Longroad Store iPhone 17 Pro"      1206 x 2622  iPhone with Dynamic Island (medium display), 6.3-inch,
#                                                                            the one size App Store Connect requires
#      (Apple's "Screenshot specifications", checked on 31 October 2026: with the large set supplied, the 6.5-inch set is not
#      required, and smaller iPhones get scaled copies.)
#   2. Boots each with a clean status bar (9:41, full Wi-Fi and cellular bars, full battery), the light appearance and the
#      default text size.
#   3. Builds the Debug app and its UI tests once, then runs only StoreScreenshotTests on each simulator: the stops in
#      UITests/Support/StoreScreenshots.swift, as the public build, light, at the default text size, with synthetic data.
#   4. Exports the attachments and checks them with tools/store-screenshots.py: every stop the test listed is there, each is a
#      PNG of exactly the display size in 8-bit RGB without an alpha channel (an all-opaque alpha channel is removed), no two
#      are the same picture and none is blank. Any problem fails the run and leaves docs/ as it was.
#   5. Writes docs/store-screenshots/<locale>/<device>/NN-<stop>.png (the files to upload, in order), a contact sheet per
#      device (docs/store-screenshots/<locale>/contact-sheet-<device>.png) and docs/store-screenshots/last-run.txt.
# A run takes about 15-25 minutes. Logs and result bundles: /tmp/longroad-store-screenshots/ (build products in
# /tmp/longroad-store-screenshots-build/; LONGROAD_STORE_TMP=<dir> puts both elsewhere). The times inside the app (the
# weather, the focus session) follow this Mac's clock; the status bar always says 9:41.
# Variables are written ${VAR} and arrays are never expanded empty: macOS bash 3.2 (and `set -u` there) needs both.
set -euo pipefail

usage() {
  echo "Usage: tools/store-screenshots.sh [--locales en-US[,zh-Hans]] [--devices iPhone-17-Pro-Max[,iPhone-17-Pro]] [--push]"
}

# The test language (StoreScreenshots.Language) of an App Store locale.
test_language() {
  case "$1" in
    en-US) echo en ;;
    zh-Hans) echo zh-Hans ;;
    *) return 1 ;;
  esac
}

# The simulator type of a device folder.
device_type() {
  case "$1" in
    iPhone-17-Pro-Max) echo "iPhone 17 Pro Max" ;;
    iPhone-17-Pro) echo "iPhone 17 Pro" ;;
    *) return 1 ;;
  esac
}

# The exact screenshot size of a device folder in pixels (portrait), as App Store Connect accepts it.
device_size() {
  case "$1" in
    iPhone-17-Pro-Max) echo "1320 2868" ;;
    iPhone-17-Pro) echo "1206 2622" ;;
    *) return 1 ;;
  esac
}

LOCALES_CSV=en-US
DEVICES_CSV=iPhone-17-Pro-Max,iPhone-17-Pro
PUSH=0
while [ $# -gt 0 ]; do
  case "$1" in
    --locales|--devices)
      if [ $# -lt 2 ]; then echo "$1 needs a value" >&2; usage >&2; exit 2; fi
      if [ "$1" = --locales ]; then LOCALES_CSV=$2; else DEVICES_CSV=$2; fi
      shift 2 ;;
    --locales=*) LOCALES_CSV=${1#--locales=}; shift ;;
    --devices=*) DEVICES_CSV=${1#--devices=}; shift ;;
    --push) PUSH=1; shift ;;
    -h|--help) usage; exit 0 ;;
    *) echo "Unknown argument: $1" >&2; usage >&2; exit 2 ;;
  esac
done

if [ -z "${LOCALES_CSV}" ] || [ -z "${DEVICES_CSV}" ]; then
  usage >&2
  exit 2
fi
IFS=, read -r -a LOCALES <<<"${LOCALES_CSV}"
IFS=, read -r -a DEVICES <<<"${DEVICES_CSV}"
TEST_LANGUAGES=""
for locale in "${LOCALES[@]}"; do
  if ! language=$(test_language "${locale}"); then
    echo "Unknown locale '${locale}': use en-US and/or zh-Hans" >&2
    exit 2
  fi
  TEST_LANGUAGES="${TEST_LANGUAGES}${TEST_LANGUAGES:+,}${language}"
done
for device in "${DEVICES[@]}"; do
  if ! device_type "${device}" >/dev/null; then
    echo "Unknown device '${device}': use iPhone-17-Pro-Max and/or iPhone-17-Pro" >&2
    exit 2
  fi
done

if [ "$(uname -s)" != Darwin ]; then
  echo "Run this on a Mac (this is $(uname -s))." >&2
  exit 1
fi
cd "$(git rev-parse --show-toplevel)"
BRANCH=$(git symbolic-ref --quiet --short HEAD || true)
if [ "${PUSH}" = 1 ] && { [ -z "${BRANCH}" ] || [ "${BRANCH}" = main ]; }; then
  echo "--push commits to the checked-out work branch, never to main (this checkout is on '${BRANCH:-a detached HEAD}')." >&2
  exit 2
fi
HEAD_SHA=$(git rev-parse --short HEAD)
DIRTY=""
if [ -n "$(git status --porcelain)" ]; then DIRTY=" (with uncommitted changes)"; fi
XCODE_VERSION=$(xcodebuild -version 2>/dev/null | awk 'NR == 1' || true)
XCODE_MAJOR=$(sed -nE 's/^Xcode ([0-9]+).*/\1/p' <<<"${XCODE_VERSION}")
if [ -z "${XCODE_MAJOR}" ] || [ "${XCODE_MAJOR}" -lt 26 ]; then
  echo "Needs Xcode 26 or later (found '${XCODE_VERSION:-no Xcode}'); then: sudo xcode-select -s /Applications/Xcode.app" >&2
  exit 1
fi
for tool in python3 sips; do
  if ! command -v "${tool}" >/dev/null; then
    echo "Needs ${tool} (python3 comes with Xcode's command line tools: xcode-select --install)." >&2
    exit 1
  fi
done
command -v xcodegen >/dev/null || brew install xcodegen

echo "== App Store screenshots: ${LOCALES_CSV} on ${DEVICES_CSV} (${HEAD_SHA}, ${XCODE_VERSION})"
echo "   Take them with the illustrator's final art in the app; placeholder art reads as an unfinished app."
HOUR=$(date +%H)
CLOCK_NOTE=""
if [ "$((10#${HOUR}))" -lt 8 ] || [ "$((10#${HOUR}))" -ge 19 ]; then
  CLOCK_NOTE="taken at $(date +%H:%M): the times inside the app (the weather, the focus session) follow the Mac's clock, so a run between 08:00 and 19:00 shows daytime times"
  echo "   Note: ${CLOCK_NOTE}."
fi

WORK="${LONGROAD_STORE_TMP:-/tmp}/longroad-store-screenshots"
DERIVED="${LONGROAD_STORE_TMP:-/tmp}/longroad-store-screenshots-build"
STAGING="${WORK}/staging"
rm -rf "${WORK}"
mkdir -p "${WORK}" "${STAGING}"

# The simulators: the plan line is "use <udid> <runtime>" or "create <device type id> <runtime id> <runtime>", tab-separated.
xcrun simctl list -j >"${WORK}/simctl.json"
UDIDS=()
RUNTIME_NAME=""
for device in "${DEVICES[@]}"; do
  type_name=$(device_type "${device}")
  sim_name="Longroad Store ${type_name}"
  plan=$(python3 -I tools/store-screenshots.py simulator --name "${sim_name}" --device-type "${type_name}" <"${WORK}/simctl.json")
  IFS=$'\t' read -r action first second third <<<"${plan}"
  if [ "${action}" = use ]; then
    udid=${first}
    RUNTIME_NAME=${second}
  else
    echo "== creating the simulator '${sim_name}' (${third})"
    udid=$(xcrun simctl create "${sim_name}" "${first}" "${second}")
    RUNTIME_NAME=${third}
  fi
  UDIDS+=("${udid}")
  echo "   ${device}: '${sim_name}' ${udid}, ${RUNTIME_NAME}"
done

echo "== building the app and its UI tests once (log ${WORK}/build.log)"
tools/generate-project.sh
if ! xcodebuild build-for-testing -project Longroad.xcodeproj -scheme Longroad \
    -destination "platform=iOS Simulator,id=${UDIDS[0]}" -derivedDataPath "${DERIVED}" >"${WORK}/build.log" 2>&1; then
  (grep -E 'error:' "${WORK}/build.log" || true) | sort -u | awk 'NR <= 40' >&2
  echo "The build failed; the errors are above and the full log is ${WORK}/build.log. docs/ is unchanged." >&2
  exit 1
fi

FAILURES=""
fail() {
  FAILURES="${FAILURES}${FAILURES:+
}$*"
  echo "FAIL $*" >&2
}

index=0
for device in "${DEVICES[@]}"; do
  udid=${UDIDS[${index}]}
  index=$((index + 1))
  read -r width height <<<"$(device_size "${device}")"
  echo "== ${device} (${width} x ${height}): booting the simulator"
  xcrun simctl boot "${udid}" >/dev/null 2>&1 || true
  xcrun simctl bootstatus "${udid}" -b >/dev/null
  xcrun simctl ui "${udid}" appearance light
  if ! xcrun simctl ui "${udid}" content_size large >/dev/null 2>&1; then
    echo "   (this Xcode cannot set the simulator's text size; every launch sets the default size itself)"
  fi
  xcrun simctl status_bar "${udid}" override --time 9:41 --dataNetwork wifi --wifiMode active --wifiBars 3 \
    --cellularMode active --cellularBars 4 --batteryState discharging --batteryLevel 100
  bundle="${WORK}/${device}.xcresult"
  log="${WORK}/test-${device}.log"
  echo "== ${device}: taking the store set (log ${log})"
  set +e
  TEST_RUNNER_DV_STORE_SCREENSHOTS=1 TEST_RUNNER_DV_STORE_LANGUAGES="${TEST_LANGUAGES}" \
    xcodebuild test-without-building -project Longroad.xcodeproj -scheme Longroad \
    -destination "platform=iOS Simulator,id=${udid}" -derivedDataPath "${DERIVED}" \
    -only-testing:LongroadUITests/StoreScreenshotTests/testStoreSet -parallel-testing-enabled NO \
    -resultBundlePath "${bundle}" >"${log}" 2>&1
  status=$?
  set -e
  if [ "${status}" != 0 ]; then
    (grep -E 'error:|failed \(' "${log}" || true) | sort -u | awk 'NR <= 40' >&2
    fail "${device}: the store test failed (xcodebuild exit status ${status}; log ${log})"
  fi
  export_dir="${WORK}/attachments-${device}"
  mkdir -p "${export_dir}"
  if [ -d "${bundle}" ] && xcrun xcresulttool export attachments --path "${bundle}" --output-path "${export_dir}" \
      >"${WORK}/export-${device}.log" 2>&1; then
    if ! python3 -I tools/store-screenshots.py collect --export "${export_dir}" --device "${device}" --width "${width}" \
        --height "${height}" --locales "${LOCALES_CSV}" --out "${STAGING}"; then
      fail "${device}: the shots did not pass the checks (above)"
    fi
  else
    fail "${device}: no attachments could be exported from ${bundle} (log ${WORK}/export-${device}.log)"
  fi
  xcrun simctl shutdown "${udid}" >/dev/null 2>&1 || true
done

if [ -z "${FAILURES}" ]; then
  echo "== contact sheets"
  for locale in "${LOCALES[@]}"; do
    for device in "${DEVICES[@]}"; do
      thumbs="${WORK}/thumbnails/${locale}/${device}"
      mkdir -p "${thumbs}"
      for shot in "${STAGING}/${locale}/${device}"/*.png; do
        # sips scales well and fast; without it the full-size shot goes in and the helper scales it itself.
        sips -Z 640 "${shot}" --out "${thumbs}/" >/dev/null 2>&1 || cp "${shot}" "${thumbs}/"
      done
      if ! python3 -I tools/store-screenshots.py contact-sheet --out "${STAGING}/${locale}/contact-sheet-${device}.png" \
          "${thumbs}"/*.png; then
        fail "${locale}/${device}: no contact sheet (above)"
      fi
    done
  done
fi

if [ -n "${FAILURES}" ]; then
  echo >&2
  echo "== The store set FAILED; docs/store-screenshots/ is unchanged:" >&2
  echo "${FAILURES}" >&2
  echo "Shots that passed: ${STAGING}; logs and result bundles: ${WORK}" >&2
  exit 1
fi

for locale in "${LOCALES[@]}"; do
  mkdir -p "docs/store-screenshots/${locale}"
  for device in "${DEVICES[@]}"; do
    rm -rf "docs/store-screenshots/${locale}/${device}"
    cp -R "${STAGING}/${locale}/${device}" "docs/store-screenshots/${locale}/${device}"
    cp "${STAGING}/${locale}/contact-sheet-${device}.png" "docs/store-screenshots/${locale}/"
  done
done
STOPS=""
for shot in "${STAGING}/${LOCALES[0]}/${DEVICES[0]}"/*.png; do
  stop=$(basename "${shot}" .png)
  STOPS="${STOPS}${STOPS:+, }${stop}"
done
{
  echo "Longroad App Store screenshots, written by tools/store-screenshots.sh"
  echo "Commit: ${HEAD_SHA} on ${BRANCH:-a detached HEAD}${DIRTY}"
  echo "Taken: $(date '+%Y-%m-%d %H:%M %Z') on macOS $(sw_vers -productVersion), ${XCODE_VERSION}, ${RUNTIME_NAME}"
  echo "Locales: ${LOCALES_CSV}"
  for device in "${DEVICES[@]}"; do
    read -r width height <<<"$(device_size "${device}")"
    echo "Device: ${device} ('Longroad Store $(device_type "${device}")'), ${width} x ${height} pixels"
  done
  echo "Stops: ${STOPS}"
  echo "Public build, light appearance, default text size, synthetic data; status bar 9:41 with full Wi-Fi, cellular and battery."
  if [ -n "${CLOCK_NOTE}" ]; then echo "Note: ${CLOCK_NOTE}."; fi
} >docs/store-screenshots/last-run.txt

echo
echo "== Done. Review the contact sheets, then upload each folder's files in order:"
for locale in "${LOCALES[@]}"; do
  for device in "${DEVICES[@]}"; do
    count=$(find "docs/store-screenshots/${locale}/${device}" -name '*.png' | wc -l | tr -d ' ')
    echo "   docs/store-screenshots/${locale}/${device}/ (${count} shots; docs/store-screenshots/${locale}/contact-sheet-${device}.png)"
  done
done
echo "   iPhone-17-Pro-Max goes to the large Dynamic Island display (6.9-inch), iPhone-17-Pro to the medium one (6.3-inch)."
if [ -n "${CLOCK_NOTE}" ]; then echo "   Note: ${CLOCK_NOTE}."; fi

if [ "${PUSH}" = 1 ]; then
  git add -A docs/store-screenshots
  if git diff --cached --quiet -- docs/store-screenshots; then
    echo "== nothing new to commit in docs/store-screenshots/"
  else
    git commit -q -m "docs(release): App Store screenshots (${LOCALES_CSV}; ${DEVICES_CSV}) at ${HEAD_SHA}" -- docs/store-screenshots
    echo "== pushing ${BRANCH}"
    git push origin "${BRANCH}"
  fi
fi
