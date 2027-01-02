#!/usr/bin/env bash
# The simulator check of the drawn widget (the night of 18 November 2026; Roger, after TestFlight 1953.2: it did not move on his
# phone). Unattended, on the Mac:
#   1. generate the project and pick (or create) a simulator of its own, "Longroad Widget Check" (an iPhone 17 Pro, or the first
#      iPhone, on the newest iOS runtime), erased so its Home Screen is the default one, booted, its status bar pinned (9:41,
#      full battery) so the clock does not count as motion;
#   2. build the Internal configuration (the only one that has both the drawn widget and its touch test: Beta has the drawn widget
#      alone, `LONGROAD_MOTION_TEST` in project.yml) and run one
#      UI test on it, `LongroadUITests/WidgetSimCheckTests` (the `Longroad Widget Check` scheme: Internal, with a test action):
#      it drives SpringBoard to put "Longroad — touch test (MVP)" (the drawn widget over a made-up morning, in which he walks) and
#      the drawn widget itself, both small, on the Home Screen, logging every step with a screenshot, and reports where each
#      landed. The drawn widget is "Hillside Walker" in the gallery; this check's tag for it, its file names and its report say
#      `prototype`, as the widget's kind does. A simulator has had no night, so he waits for his first day there, out walking (since
#      29 December 2026; until then he sat). At its end the app asks for the next timelines: the first one of a widget is a short
#      one, and what is filmed and weighed from here on is a whole day's (2 January 2027);
#   3. take 48 screenshots of the Home Screen one after another, at most one every 1.3 s (tools/widget-sim-check/film.py:
#      `xcrun simctl io <device> screenshot --type=bmp`, each stopped after 20 s, the clock read before and after each in
#      shots/times.json; about 62 s, a whole minute of his life, which repeats), and count, for each widget's rectangle, how many
#      different pictures it showed (tools/widget-sim-check/analyze.py: a moving one shows many, a still one), how often the figure
#      changed what it does (its ink's width or height stepping beyond the walk's own swing: walking to standing, arms up; two
#      or more is CHANGES ACTION) and the blank screenshots (no figure, or far less ink than usual: a dropped frame), and every
#      region of the screen that changed, found without the UI test's rectangles;
#   4. save everything in the run's folder: the screenshots (PNG), a contact sheet per widget and per changed region, the UI
#      test's step screenshots and log, xcodebuild's log, report.txt and report.json;
#   4b. (26 November 2026; Roger, TestFlight 2153.2: right after adding it, the drawn widget showed black, then a box, and only
#      seconds later the picture) the first seconds after each Add Widget: the UI test films ten seconds from its tap, a
#      screenshot at most every 0.25 s (attachments `widget_sim_first_<tag>_<nn>_<ms>ms`), and tools/widget-sim-check/
#      first_frames.py says what the widget showed in each (nothing yet, a picture without its figure, a grey box, the
#      picture), when its picture settled, and whether it stayed (first-frames.txt and .json, first-<tag>.png); the widget's own
#      log of the run (`log show`, subsystem com.longroad.app.widget: when each request came and how long it took) goes into
#      widget-log.txt;
#   5. (23 November 2026; Roger, TestFlight 2062.2: the widget black after a few days) the widget extension's memory, read on the
#      Mac host (tools/widget-sim-check/memory.py: `vmmap --summary` of the simulator's LongroadWidget process, its footprint and
#      its peak since launch): sampled after the widgets are placed, before and after filming, and after each of
#      WIDGET_SIM_MEMORY_ROUNDS renders the script forces (the simulator's appearance turned dark, then light: every widget drawn
#      again); the peak, the steady footprint and the growth across the renders go into report.txt and memory.json, and a peak
#      above the budget (58 MB on the simulator since its first reading of 24 November 2026, memory.py;
#      WIDGET_SIM_MEMORY_BUDGET_MB) fails the check;
#   6. (26 December 2026, D-UI-31) the touch, after the memory's judged readings: a second UI test, `testTouchHim`, touches him in
#      the touch test, touches him again, and touches beside him: he answers, he answers the second one, the app opens. Its steps
#      go into touches.log, its pictures into touches/ (the pencil strokes over his head are in the first after a touch), and the
#      widget's log says which of the two controls on him took each. What two taps at once came to, and one more memory reading
#      after them all, are said and not judged;
#   7. (2 January 2027, D-UI-35) the film, by movies of the screen (tools/widget-sim-check/record.py: `simctl io recordVideo`): a minute of the Home
#      Screen as it is; the touches, and the second answer to its end; and what a day seldom has, which a third UI test, `testFilmTheScenes`, has the
#      widget show on demand: one leaves and another comes, each for each on the small widget and the heaviest pair on a medium one; the largest font;
#      the road with nobody on it; letters of a clear colour. tools/widget-sim-check/read-recording.swift, compiled here, reads the movies with the
#      Mac's own AVFoundation, and tools/widget-sim-check/recording.py holds them to the widgets' log and the film's table: does anybody stand still out
#      walking, does the ground go back under them, does one see an entry change, is there ever an empty road or a third person, is there a digit. Its
#      sheets show every change of the person (recording-changes.png, recording-medium.png) and the moments round an entry's change
#      (recording-entries.png). The movies cost some nine minutes of the check; --skip-movies leaves them out;
# Each step is logged and the simulator's screen kept after it; a step that fails stops the run with what it saw. The long
# commands are stopped after a time limit, and on every exit the status bar's override is cleared and the screenshots are made
# PNG (as BMP they take about 600 MB) (review B-25, 20 November 2026).
#
# The verdict (review B-24, 20 November 2026; until then the script exited 0 whatever it found): the check passes when both
# widgets were found and both MOVE, at every hour of the day and the night, neither shows a blank screenshot (B-9), the extension's memory
# peak is within its budget (23 November 2026; not measured, when no process was found, is said and does not fail), and each
# filmed widget's first seconds settle on a picture with no grey box, no sky without its figure once the gallery has gone, and
# never go back (26 November 2026; not filmed, by a UI test of before that day, is said and does not fail), and the three touches
# did what they should (not tried, with --skip-test, is said and does not fail), and the movies show neither of the two faults of the film that
# cannot be mistaken: digits, and somebody who stands still out walking for three seconds (`HOLD` in recording.py; every other fault is said,
# "FILM NOT OK (said, holds nothing yet)", until real movies have set its limits; a movie that could not be made or read is said and does not
# fail). (Both, since 29 December 2026: for three days the drawn
# widget itself only had to be there, because he sat and waited in it, and it did not move on Roger's phone either.) It is the last line
# the check itself says; the report's two lines (the next paragraph) follow it on the terminal.
#
# The outcome goes to the work branch by itself (19 December 2026): on every way out, a stop before anything is started
# included, tools/mac-report.sh pushes one empty commit that holds the verdict's lines, or the step that failed. Until then the
# check pushed nothing, and its verdicts of 17 and 18 December 2026 (both passed) were unknown to the cloud session until Roger
# pasted them a day later. The report never changes the check's exit status; LONGROAD_NO_REPORT=1 turns it off.
#
# Usage: tools/widget-sim-check.sh [--no-erase] [--skip-test] [--skip-movies] [--shots N] [--interval S] [--report-only] [--keep-bmp]
#   --no-erase    keep the simulator's Home Screen as it is (by default it is erased first)
#   --skip-test   do not build or run the UI test: only film the Home Screen as it is now (widgets already placed, e.g. by
#                 hand); without rectangles, analyze.py reports the regions that change, and the verdict fails (no widget
#                 judged): use it with --report-only
#   --skip-movies no movies of the screen, and no third UI test
#   --shots N     the number of screenshots (default 48)
#   --interval S  the least seconds from one screenshot's start to the next (default 1.3; a screenshot itself takes about 0.3)
#   --report-only exit 0 whatever the verdict (a step that fails still exits 1)
#   --keep-bmp    keep the screenshots as BMP too (to run analyze.py on them again by hand), and every movie with what was read of it (without it
#                 a check that passed keeps the minute's movie alone, and all three where the film is NOT OK)
# Environment: WIDGET_SIM_OUT (the run's folder; default "/Volumes/Longroad Build/close-out-logs/widget-sim-<date>-<time>-<commit>"
#   when that volume can be had, else ~/longroad-close-out-logs/...),
# WIDGET_SIM_MINUTE (how long the first movie is, in seconds; default 62),
# LONGROAD_DERIVED_DATA (as tools/mac-close-out.sh: default "/Volumes/Longroad Build/DerivedData-LongroadCloseOut" when that
#   volume can be had, else ~/Library/Developer/Xcode/DerivedData-LongroadCloseOut), WIDGET_SIM_MIN_FREE_MB (the room needed on
#   the Mac's own disk, default 4096; tools/mac-disk-room.sh), LONGROAD_BUILD_LOCK (the lock that keeps one Longroad build at a
#   time on this Mac; tools/mac-build-lock.sh, taken before anything is started), LONGROAD_BUILD_VOLUME (the T7's build cache
#   volume, default "/Volumes/Longroad Build": after the lock, tools/mac-build-volume.sh mounts its image and repairs a dead
#   mount, 28 November 2026; when it cannot be had, the check stops if WIDGET_SIM_OUT or LONGROAD_DERIVED_DATA points into it),
# WIDGET_SIM_DEVICE (the simulator's name; default "Longroad Widget Check"), WIDGET_SIM_TEST_TIMEOUT (seconds for the build
# and the UI test; default 3600), WIDGET_SIM_SHOT_TIMEOUT (seconds for one screenshot; default 20), WIDGET_SIM_MEMORY_ROUNDS
# (renders forced for the memory reading; default 4, 0 for none), WIDGET_SIM_MEMORY_BUDGET_MB (default 58). The script is tested on
# Linux with stand-ins for the Mac's tools (tools/widget-sim-check/tests/test_script.py).
# Exit status: 0 when the check passed (with --report-only: when the widgets were filmed and counted, whatever the verdict); 3
# when the widgets were filmed and counted and the check failed; 1 when a step failed; 2 on a usage error. Requires macOS,
# Xcode 26 and xcodegen. Written for the bash 3.2 that macOS ships.
set -euo pipefail

cd "$(dirname "$0")/.."

# What tools/mac-report.sh is told on the way out (the header above), from the script's first line on: the verdict's line, or
# the step that failed, or that an argument was refused.
REPORT_WHAT=""
# shellcheck disable=SC2317 # run by the EXIT traps
report_outcome() {
  local what=${REPORT_WHAT}
  [ -f tools/mac-report.sh ] || return 0
  [ "$(uname -s)" = Darwin ] || return 0
  if [ -z "${what}" ]; then
    case "$1" in
      0) what="ended without a verdict line" ;;
      2) what="stopped at its start: an argument or a variable was refused (the line is on the terminal)" ;;
      129) what="stopped: the terminal was closed" ;;
      130) what="stopped with ^C" ;;
      143) what="terminated" ;;
      *) what="a step failed before the verdict" ;;
    esac
  fi
  bash tools/mac-report.sh widget-sim-check "$1" "${what}" "${OUT:-}" || true
}
# Until the run's folder exists and `cleanup` takes over.
trap 'status=$?; trap - EXIT; report_outcome "${status}"; exit "${status}"' EXIT

ERASE=1
RUN_TEST=1
MOVIES=1
SHOTS=48
INTERVAL=1.3
REPORT_ONLY=0
KEEP_BMP=0
# The drawn widgets the UI test places, by the tags it reports their rectangles under (UITests/WidgetSimCheckTests.swift's
# `widgets`; tools/widget-sim-check/tests/test_names.py keeps the two lists, and the gallery names, in step).
WIDGETS="touch-test prototype"
USAGE="usage: tools/widget-sim-check.sh [--no-erase] [--skip-test] [--skip-movies] [--shots N] [--interval S] [--report-only] [--keep-bmp]"
while [ $# -gt 0 ]; do
  case "$1" in
    --no-erase) ERASE=0 ;;
    --skip-test) RUN_TEST=0 ;;
    --skip-movies) MOVIES=0 ;;
    --report-only) REPORT_ONLY=1 ;;
    --keep-bmp) KEEP_BMP=1 ;;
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

DEVICE_NAME=${WIDGET_SIM_DEVICE:-Longroad Widget Check}
TEST_TIMEOUT=${WIDGET_SIM_TEST_TIMEOUT:-3600}
SHOT_TIMEOUT=${WIDGET_SIM_SHOT_TIMEOUT:-20}
case "${TEST_TIMEOUT}:${SHOT_TIMEOUT}" in
  :* | *: | *[!0-9:]*) echo "widget-sim-check: WIDGET_SIM_TEST_TIMEOUT and WIDGET_SIM_SHOT_TIMEOUT take whole seconds" >&2; exit 2 ;;
esac
MEMORY_ROUNDS=${WIDGET_SIM_MEMORY_ROUNDS:-4}
case "${MEMORY_ROUNDS}" in
  '' | *[!0-9]*) echo "widget-sim-check: WIDGET_SIM_MEMORY_ROUNDS takes a whole number" >&2; exit 2 ;;
esac
if [ "$(uname -s)" != Darwin ]; then
  echo "widget-sim-check: FAILED: this check runs on a Mac (xcrun simctl, xcodebuild)" >&2
  exit 1
fi

# The Mac fully awake until the check ends (tools/mac-stay-awake.sh, 30 November 2026): a check run in a dark wake would time
# its frames on a Mac that keeps falling asleep. Its line is not kept: the run's folder is made later.
bash tools/mac-stay-awake.sh widget-sim-check "$$" >/dev/null 2>&1 || true

COMMIT=$(git rev-parse --short HEAD 2>/dev/null || echo unknown)
# Where the widget's log of this run starts (step 4b reads it from the simulator, which keeps the Mac's clock).
RUN_STARTED=$(date '+%Y-%m-%d %H:%M:%S')
# One Longroad build at a time on this Mac (tools/mac-build-lock.sh, 27 November 2026): a round or an archive building with the
# same cache, or another check driving the same simulator, would collide with this one. Taken first, before the build volume
# is touched or the run's folder made (it may be on that volume); its line goes into the run's log below.
if ! LOCK_LINE=$(bash tools/mac-build-lock.sh widget-sim-check "$$" 2>&1); then
  echo "${LOCK_LINE}" >&2
  echo "widget-sim-check: FAILED: another Longroad build is running on this Mac; nothing was started" >&2
  REPORT_WHAT="FAILED: another Longroad build is running on this Mac; nothing was started"
  exit 1
fi
# Roger's T7 build-cache volume (tools/mac-build-volume.sh, 28 November 2026): mounted when the T7 is connected, a dead mount
# repaired (the T7 dropped off and came back), as tools/mac-close-out.sh does. When it cannot be had, the check uses the home
# folder, unless WIDGET_SIM_OUT or LONGROAD_DERIVED_DATA points into the volume: then it stops here.
BUILD_VOLUME=${LONGROAD_BUILD_VOLUME:-"/Volumes/Longroad Build"}
VOLUME_READY=0
if VOLUME_LINE=$(bash tools/mac-build-volume.sh widget-sim-check 2>&1); then
  VOLUME_READY=1
else
  NEEDS_VOLUME=""
  for wanted in "WIDGET_SIM_OUT=${WIDGET_SIM_OUT:-}" "LONGROAD_DERIVED_DATA=${LONGROAD_DERIVED_DATA:-}"; do
    case "${wanted#*=}" in
      "${BUILD_VOLUME}" | "${BUILD_VOLUME}"/*) NEEDS_VOLUME="${NEEDS_VOLUME} ${wanted%%=*}" ;;
    esac
  done
  if [ -n "${NEEDS_VOLUME}" ]; then
    echo "${VOLUME_LINE}" >&2
    echo "widget-sim-check: FAILED: pointing into ${BUILD_VOLUME}, which cannot be used now:${NEEDS_VOLUME}; nothing was started" >&2
    REPORT_WHAT="FAILED: the T7's build volume cannot be used now, and a variable points into it:${NEEDS_VOLUME}; nothing was started"
    exit 1
  fi
fi
# The run folder: on that volume (as tools/mac-close-out.sh does; 20 November 2026: 48 full-size screenshots in the default
# folder took the Mac to 299 MB free), else in the home folder. WIDGET_SIM_OUT wins.
# The build cache: on the volume too, as tools/mac-close-out.sh does (25 November 2026); LONGROAD_DERIVED_DATA wins.
if [ "${VOLUME_READY}" = 1 ]; then
  OUT_ROOT="${BUILD_VOLUME}/close-out-logs"
  DEFAULT_DERIVED="${BUILD_VOLUME}/DerivedData-LongroadCloseOut"
else
  OUT_ROOT="${HOME}/longroad-close-out-logs"
  DEFAULT_DERIVED="${HOME}/Library/Developer/Xcode/DerivedData-LongroadCloseOut"
fi
OUT=${WIDGET_SIM_OUT:-${OUT_ROOT}/widget-sim-$(date +%Y%m%d-%H%M%S)-${COMMIT}}
DERIVED=${LONGROAD_DERIVED_DATA:-${DEFAULT_DERIVED}}
mkdir -p "${OUT}/screens" "${OUT}/shots"
LOG="${OUT}/run.log"
: >"${LOG}"
UDID=""
SCREEN_NUMBER=0

say() {
  echo "widget-sim-check: $*" | tee -a "${LOG}"
}

# Runs "$@" and stops it, with everything it started, after $1 seconds (macOS has no timeout(1)): exit status 124 then, 130
# on ^C. Review B-25: one screenshot that hung kept the run waiting for ever.
with_timeout() {
  python3 -I -c '
import os, signal, subprocess, sys
seconds, command = float(sys.argv[1]), sys.argv[2:]
child = subprocess.Popen(command, start_new_session=True)
try:
    sys.exit(child.wait(timeout=seconds))
except subprocess.TimeoutExpired:
    shown = " ".join(command)[:160]
    print("widget-sim-check: stopped after %g s: %s" % (seconds, shown), file=sys.stderr)
    status = 124
except KeyboardInterrupt:
    status = 130
for sig in (signal.SIGTERM, signal.SIGKILL):
    try:
        os.killpg(child.pid, sig)
        child.wait(timeout=10)
        break
    except subprocess.TimeoutExpired:
        continue
    except ProcessLookupError:
        break
sys.exit(status)
' "$@"
}

# The simulator's screen after a step, as screens/<nn>-<name>.png (nothing before the simulator is booted).
keep_screen() {
  [ -n "${UDID}" ] || return 0
  SCREEN_NUMBER=$((SCREEN_NUMBER + 1))
  local file
  file="${OUT}/screens/$(printf '%02d' "${SCREEN_NUMBER}")-$1.png"
  if with_timeout 30 xcrun simctl io "${UDID}" screenshot --type=png "${file}" >/dev/null 2>&1; then
    say "  screen kept: ${file#"${OUT}"/}"
  fi
}

# On every exit, a failed step's included (review B-25): the status bar's override cleared, and the screenshots made PNG (sips
# ships with macOS) and their BMPs (about 13 MB each) removed unless --keep-bmp.
# shellcheck disable=SC2317 # run by the EXIT trap
cleanup() {
  local status=$? bmp
  trap - EXIT
  record_stop
  if [ -n "${UDID}" ]; then
    with_timeout 60 xcrun simctl status_bar "${UDID}" clear >/dev/null 2>&1 || true
  fi
  for bmp in "${OUT}"/shots/shot-*.bmp; do
    [ -f "${bmp}" ] || continue
    if [ ! -f "${bmp%.bmp}.png" ] && command -v sips >/dev/null 2>&1; then
      with_timeout 60 sips -s format png "${bmp}" --out "${bmp%.bmp}.png" >/dev/null 2>&1 || true
    fi
    [ "${KEEP_BMP}" = 1 ] || rm -f "${bmp}"
  done
  report_outcome "${status}"
  exit "${status}"
}
trap cleanup EXIT
trap 'exit 129' HUP
trap 'exit 130' INT
trap 'exit 143' TERM

die() {
  REPORT_WHAT=$(printf 'FAILED: %s' "$*" | cut -c1-400)
  echo "widget-sim-check: FAILED: $*" | tee -a "${LOG}" >&2
  keep_screen failed
  echo "widget-sim-check: the run's folder: ${OUT}" >&2
  exit 1
}

step() {
  say "== $*"
}

# Records the simulator's screen into recording-$1.mov, for $2 seconds or until `record_stop` (tools/widget-sim-check/record.py), and comes back when it
# records. A movie that cannot be made is said, and the check goes on without it.
RECORDER=""
record_start() {
  local said="${OUT}/recording-$1.txt" waited=0
  [ "${MOVIES}" = 1 ] || return 0
  : >"${said}"
  python3 -I tools/widget-sim-check/record.py "${UDID}" "${OUT}/recording-$1.mov" --seconds "${2:-1800}" >"${said}" 2>&1 &
  RECORDER=$!
  while [ "${waited}" -lt 40 ] && [ ! -s "${said}" ]; do
    sleep 0.5
    waited=$((waited + 1))
  done
}

# Ends the movie, unless it has ended by itself ($1: wait for that), and waits until it is written.
record_stop() {
  local recorder=${RECORDER}
  [ -n "${recorder}" ] || return 0
  RECORDER=""
  [ -n "${1:-}" ] || kill -TERM "${recorder}" 2>/dev/null || true
  wait "${recorder}" || say "  (no movie: see ${OUT}/recording-*.txt)"
}

# One reading of the widget extension's memory (tools/widget-sim-check/memory.py) into memory-samples.jsonl, labelled $1; a
# reading that fails is said and the run goes on.
memory_sample() {
  [ -n "${UDID}" ] || return 0
  with_timeout 120 python3 -I tools/widget-sim-check/memory.py sample "${UDID}" "${OUT}/memory-samples.jsonl" "$1" 2>&1 \
    | sed 's/^/  /' | tee -a "${LOG}" || say "  (memory sample $1 failed)"
}

command -v xcrun >/dev/null 2>&1 || die "no xcrun: install Xcode"
command -v python3 >/dev/null 2>&1 || die "no python3 (Xcode's command line tools have one)"
say "commit ${COMMIT}, folder ${OUT}"
# The build lock and the build volume, taken and checked above.
say "${LOCK_LINE}"
say "${VOLUME_LINE}"
[ "${VOLUME_READY}" = 1 ] || say "  (so the run's folder and the build cache default to the home folder, on the Mac's own disk)"
# Room on the Mac's own disk for the simulator, the app and the widget (tools/mac-disk-room.sh, 25 November 2026).
if room=$(bash tools/mac-disk-room.sh widget-sim-check "${WIDGET_SIM_MIN_FREE_MB:-4096}" 2>&1); then
  say "${room}"
else
  say "${room}"
  die "too little room on the Mac's own disk; nothing was started"
fi

# ---- 1. The simulator -----------------------------------------------------------------------------------------------------
step "1. the simulator \"${DEVICE_NAME}\""
# The device: an existing one of that name, else a new one of the iPhone 17 Pro type (or the first iPhone type) on the newest
# iOS runtime. Prints "<udid> <state>", or "create <device type> <runtime>" when it must be made.
pick_device() {
  with_timeout 120 xcrun simctl list -j devices devicetypes runtimes | python3 -I -c '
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
    UDID=$(with_timeout 300 xcrun simctl create "${DEVICE_NAME}" "${device_type}" "${runtime}") || die "xcrun simctl create failed"
    ;;
  *)
    UDID=${picked%% *}
    ;;
esac
say "device ${UDID}"
if [ "${ERASE}" = 1 ]; then
  with_timeout 300 xcrun simctl shutdown "${UDID}" >/dev/null 2>&1 || true
  with_timeout 300 xcrun simctl erase "${UDID}" || die "xcrun simctl erase ${UDID} failed"
  say "erased (the default Home Screen)"
fi
with_timeout 300 xcrun simctl boot "${UDID}" >/dev/null 2>&1 || true
with_timeout 600 xcrun simctl bootstatus "${UDID}" -b >>"${LOG}" 2>&1 || die "the simulator did not boot (within 10 minutes)"
# SpringBoard in English: an erased simulator takes the Mac's language (on Roger's Mac, Chinese: "编辑", "完成"), and the UI
# test looks for SpringBoard's English labels. Set the device's language and reboot it once when it is not English yet.
if [ "$(with_timeout 60 xcrun simctl spawn "${UDID}" defaults read -g AppleLanguages 2>/dev/null | tr -d ' \n()"' | cut -d, -f1)" != "en" ]; then
  with_timeout 60 xcrun simctl spawn "${UDID}" defaults write -g AppleLanguages -array en || die "could not set the simulator's language"
  with_timeout 60 xcrun simctl spawn "${UDID}" defaults write -g AppleLocale -string en_US || die "could not set the simulator's locale"
  with_timeout 300 xcrun simctl shutdown "${UDID}" >/dev/null 2>&1 || true
  with_timeout 300 xcrun simctl boot "${UDID}" >/dev/null 2>&1 || true
  with_timeout 600 xcrun simctl bootstatus "${UDID}" -b >>"${LOG}" 2>&1 || die "the simulator did not boot again in English"
  say "set the simulator's language to English (SpringBoard's labels)"
fi
with_timeout 60 open -a Simulator --args -CurrentDeviceUDID "${UDID}" >/dev/null 2>&1 || true
with_timeout 60 xcrun simctl status_bar "${UDID}" override --time "9:41" --batteryState charged --batteryLevel 100 \
  --cellularBars 4 --wifiBars 3 >/dev/null 2>&1 || say "  (the status bar could not be pinned: its clock may count as a change)"
sleep 5
keep_screen booted

# Runs WidgetSimCheckTests' test $1 on the Internal build. In the run's folder: xcodebuild's log $2, the test's own steps $3 (its
# [widget-sim] lines), the result bundle $4 and the test's attachments in $5. Returns xcodebuild's status, 124 when it was stopped.
run_ui_test() {
  local log="${OUT}/$2" steps="${OUT}/$3" result="${OUT}/$4" folder="${OUT}/$5" ran=0
  rm -rf "${result}"
  with_timeout "${TEST_TIMEOUT}" env TEST_RUNNER_LONGROAD_WIDGET_SIM_CHECK=1 xcodebuild test -project Longroad.xcodeproj -scheme "Longroad Widget Check" \
    -destination "platform=iOS Simulator,id=${UDID}" -derivedDataPath "${DERIVED}" \
    -only-testing:"LongroadUITests/WidgetSimCheckTests/$1" -resultBundlePath "${result}" \
    >"${log}" 2>&1 || ran=$?
  grep -F '[widget-sim]' "${log}" | sed 's/^.*\[widget-sim\]/[widget-sim]/' | awk '!seen[$0]++' >"${steps}" || true
  if [ -d "${result}" ]; then
    mkdir -p "${folder}"
    with_timeout 600 xcrun xcresulttool export attachments --path "${result}" --output-path "${folder}" >/dev/null 2>&1 || true
    python3 -I tools/name-screenshots.py "${folder}" >/dev/null 2>&1 || true
    if [ ! -s "${steps}" ]; then
      # The log did not echo the test's stdout: the test's own transcript (attachment widget_sim_log).
      find "${folder}" -maxdepth 1 -type f -name 'widget_sim_log*' ! -name '*.png' -exec cat {} + >"${steps}" 2>/dev/null || true
    fi
  fi
  sed 's/^/  /' "${steps}" | tee -a "${LOG}"
  return "${ran}"
}

# ---- 2. Build the Internal configuration and place the widgets ------------------------------------------------------------
RECTS=""
SCREEN_WIDTH_PT=""
if [ "${RUN_TEST}" = 1 ]; then
  step "2. generate the project, build Internal for the simulator, run WidgetSimCheckTests (about 10 minutes)"
  with_timeout 900 tools/generate-project.sh >>"${LOG}" 2>&1 || die "tools/generate-project.sh failed (see ${LOG})"
  status=0
  run_ui_test testPlaceTheDrawnFigureWidgets xcodebuild.log ui-test-steps.log widget-sim.xcresult ui-test || status=$?
  keep_screen after-ui-test
  if grep -q -E 'Test (Case|case).*skipped|Skipped' "${OUT}/xcodebuild.log" && ! grep -q 'RECT ' "${OUT}/ui-test-steps.log"; then
    die "the UI test was skipped: TEST_RUNNER_LONGROAD_WIDGET_SIM_CHECK did not reach it (see ${OUT}/xcodebuild.log)"
  fi
  if [ "${status}" = 124 ]; then
    die "the build and the UI test took more than ${TEST_TIMEOUT} s and were stopped (WIDGET_SIM_TEST_TIMEOUT; see ${OUT}/xcodebuild.log)"
  fi
  if [ "${status}" != 0 ]; then
    failed=$(grep -E 'FAILED |error:' "${OUT}/ui-test-steps.log" "${OUT}/xcodebuild.log" 2>/dev/null | head -5 || true)
    die "the build or the UI test failed (xcodebuild exit ${status}). First lines: ${failed:-none; see ${OUT}/xcodebuild.log}. Step screenshots: ${OUT}/ui-test"
  fi
  SCREEN_WIDTH_PT=$(awk '$2 == "SCREEN" { print $3; exit }' "${OUT}/ui-test-steps.log")
  # A screen of another scale than his pictures' (review B-26: Widget/DrawnFigure/drawn-film.json, 3x) shows them resampled,
  # which no phone they are baked for does: refused.
  SCREEN_SCALE=$(awk '$2 == "SCREEN" { print $5; exit }' "${OUT}/ui-test-steps.log")
  BAKED_SCALE=$(python3 -I -c 'import json, sys; print(json.load(open(sys.argv[1]))["scale"])' \
    Widget/DrawnFigure/drawn-film.json) || die "could not read his pictures' scale from Widget/DrawnFigure/drawn-film.json"
  if [ -n "${SCREEN_SCALE}" ] && ! python3 -I -c 'import sys; sys.exit(abs(float(sys.argv[1]) - float(sys.argv[2])) > 0.02)' \
    "${SCREEN_SCALE}" "${BAKED_SCALE}"; then
    die "the simulator's screen is ${SCREEN_SCALE}x; his pictures are baked for ${BAKED_SCALE}x (drawn-film.json): use a ${BAKED_SCALE}x iPhone (WIDGET_SIM_DEVICE)"
  fi
  RECTS=$(awk '$2 == "RECT" && $4 != "unknown" { print $3, $4, $5, $6, $7 }' "${OUT}/ui-test-steps.log")
  if [ -z "${RECTS}" ]; then
    say "  the UI test placed the widgets but found neither one's rectangle: the regions that change are reported instead"
  fi
else
  step "2. skipped (--skip-test): the Home Screen as it is"
fi
memory_sample placed

# ---- 3. Film the Home Screen ----------------------------------------------------------------------------------------------
step "3. ${SHOTS} screenshots one after another, at most one every ${INTERVAL} s"
sleep 3
keep_screen before-filming
# One after another, the clock read round each (shots/times.json), each stopped after SHOT_TIMEOUT s (review B-25: launched in
# the background, their order and spacing were unknown, and one that hung kept the run waiting for ever).
memory_sample before-filming
python3 -I tools/widget-sim-check/film.py "${UDID}" "${OUT}/shots" --shots "${SHOTS}" --interval "${INTERVAL}" \
  --timeout "${SHOT_TIMEOUT}" 2>&1 | sed 's/^/  /' | tee -a "${LOG}" \
  || die "fewer than two screenshots (xcrun simctl io screenshot --type=bmp; see ${OUT}/shots/times.json)"
memory_sample after-filming

# ---- 3a. A minute as a movie ----------------------------------------------------------------------------------------------
if [ "${MOVIES}" = 1 ]; then
  step "3a. a minute of the Home Screen as a movie"
  record_start minute "${WIDGET_SIM_MINUTE:-62}"
  record_stop wait
fi

# ---- 3b. Renders forced for the memory reading ----------------------------------------------------------------------------
if [ "${MEMORY_ROUNDS}" -gt 0 ]; then
  step "3b. ${MEMORY_ROUNDS} renders forced (the appearance dark, then light), the widget extension's memory after each"
  round=0
  while [ "${round}" -lt "${MEMORY_ROUNDS}" ]; do
    round=$((round + 1))
    if [ $((round % 2)) = 1 ]; then appearance=dark; else appearance=light; fi
    with_timeout 60 xcrun simctl ui "${UDID}" appearance "${appearance}" >/dev/null 2>&1 \
      || say "  (the appearance could not be set to ${appearance})"
    sleep 2
    memory_sample "render-${round}-${appearance}"
    sleep 4
    memory_sample "render-${round}-${appearance}-later"
  done
  with_timeout 60 xcrun simctl ui "${UDID}" appearance light >/dev/null 2>&1 || true
fi

# Where the memory is (memory.py `regions`), after the last judged reading: `heap` stops the process for a moment.
if [ -n "${UDID}" ]; then
  with_timeout 240 python3 -I tools/widget-sim-check/memory.py regions "${UDID}" "${OUT}/memory-regions.txt" 2>&1 \
    | sed 's/^/  where the memory is: memory-regions.txt, /' | tee -a "${LOG}" || say "  (where the memory is could not be read)"
  with_timeout 120 python3 -I tools/widget-sim-check/memory.py archives "${UDID}" "${OUT}/timeline-archives.txt" 2>&1 \
    | sed 's/^/  the timelines the system keeps drawn: timeline-archives.txt, /' | tee -a "${LOG}" || say "  (the kept timelines could not be read)"
fi

# ---- 3c. The touch --------------------------------------------------------------------------------------------------------
# Whatever comes of it, the film is judged first: a touch that fails is a line of the report and fails the check at the end.
TOUCHES=3
touch_line="TOUCHES NOT TRIED (--skip-test)"
touch_memory=""
touch_status=0
if [ "${RUN_TEST}" = 1 ]; then
  step "3c. the touch test: he answers a touch, and the next one, and a touch beside him opens the app"
  if [ "${MOVIES}" = 1 ]; then
    # For how long the second answer is left alone (the film's table says), so that the movie has it to its end and the day that follows.
    TEST_RUNNER_LONGROAD_WIDGET_QUIET=$(python3 -I tools/widget-sim-check/recording.py quiet Widget/DrawnFigure/drawn-film.json 2>>"${LOG}" || true)
    export TEST_RUNNER_LONGROAD_WIDGET_QUIET
  fi
  record_start touches
  run_ui_test testTouchHim xcodebuild-touches.log touches.log widget-touches.xcresult touches || touch_status=$?
  record_stop
  keep_screen after-touches
  touch_memory=$(with_timeout 120 python3 -I tools/widget-sim-check/memory.py sample "${UDID}" "${OUT}/memory-touches.jsonl" \
    after-the-touches 2>&1 || true)
  say "  ${touch_memory:=memory after-the-touches: not read}"
  held=$(grep -c -E 'TOUCHED [a-z-]+ ok' "${OUT}/touches.log" || true)
  if [ "${touch_status}" = 0 ] && [ "${held}" = "${TOUCHES}" ]; then
    touch_line="TOUCHES OK: $(grep -o -E 'he answers after [0-9]+ ms' "${OUT}/touches.log" | paste -s -d ',' - | sed 's/,/, /g')"
  else
    touch_failed=$(grep -E 'TOUCHED .* FAILED|FAILED ' "${OUT}/touches.log" | sed 's/^\[widget-sim\] //' | cut -c1-160 | head -3 | paste -s -d ';' - || true)
    touch_line="TOUCHES NOT OK: ${held} of ${TOUCHES} held (xcodebuild exit ${touch_status}): ${touch_failed:-see xcodebuild-touches.log}"
    touch_status=1
  fi
  # For information: what two taps at once came to.
  twice=$(sed -n 's/^\[widget-sim\] TWICE //p' "${OUT}/touches.log" | tail -1 || true)
  [ -z "${twice}" ] || touch_line="${touch_line}; two taps at once: ${twice}"
fi

# ---- 3d. What a day seldom has --------------------------------------------------------------------------------------------
if [ "${RUN_TEST}" = 1 ] && [ "${MOVIES}" = 1 ]; then
  step "3d. on demand: one leaves and another comes, the largest font, the road alone, clear letters"
  TEST_RUNNER_LONGROAD_WIDGET_SCENES=$(python3 -I tools/widget-sim-check/recording.py scenes Widget/DrawnFigure/drawn-film.json Widget/DrawnFigure \
    2>>"${LOG}" || true)
  if [ -n "${TEST_RUNNER_LONGROAD_WIDGET_SCENES}" ]; then
    export TEST_RUNNER_LONGROAD_WIDGET_SCENES
    say "  ${TEST_RUNNER_LONGROAD_WIDGET_SCENES}"
    record_start scenes
    run_ui_test testFilmTheScenes xcodebuild-scenes.log scenes.log widget-scenes.xcresult scenes \
      || say "  (the third UI test did not get through: see xcodebuild-scenes.log; what it filmed is judged)"
    record_stop
    keep_screen after-the-scenes
  else
    say "  (what to show could not be worked out from the film's table: see ${LOG})"
  fi
fi

# ---- 4. Count the pictures ------------------------------------------------------------------------------------------------
step "4. how many different pictures each widget showed, its changes of action, its blank screenshots"
if [ -z "${SCREEN_WIDTH_PT}" ]; then
  # Without the UI test's SCREEN line: the device type's width in points, from one screenshot's pixels and the scale 3 of every
  # iPhone the check picks (iPhone 17 Pro: 1206 px, 402 pt).
  first_shot=$(find "${OUT}/shots" -name 'shot-*.bmp' | sort | head -1)
  width_px=$(python3 -I -c 'import struct, sys; print(abs(struct.unpack_from("<i", open(sys.argv[1], "rb").read(26), 18)[0]))' \
    "${first_shot}")
  SCREEN_WIDTH_PT=$((width_px / 3))
fi
set --
while read -r tag x y w h; do
  [ -n "${tag:-}" ] || continue
  set -- "$@" --rect "${tag}" "${x}" "${y}" "${w}" "${h}"
done <<<"${RECTS}"
for tag in ${WIDGETS}; do set -- "$@" --expect "${tag}"; done
set +e
python3 -I tools/widget-sim-check/analyze.py "${OUT}/shots" --screen-width-pt "${SCREEN_WIDTH_PT}" "$@" \
  --interval "${INTERVAL}" --out "${OUT}" | tee -a "${LOG}"
analyzed=${PIPESTATUS[0]}
set -e
case "${analyzed}" in
  0 | 3) ;;
  *) die "tools/widget-sim-check/analyze.py could not read the screenshots (exit ${analyzed})" ;;
esac

# ---- 4b. The first seconds after Add Widget -------------------------------------------------------------------------------
# (26 November 2026; Roger, TestFlight 2153.2: right after adding it, the drawn widget showed black, then a box, and only seconds
# later the picture.) The UI test filmed ten seconds from each tap on Add Widget (its `widget_sim_first_*` attachments, exported
# into ui-test/); first_frames.py says what each widget showed in each screenshot and when its picture settled. The widget's own
# log of the run (its requests and their times, `DrawnFigureRequestLog`) is kept beside it, to read when the first request came.
step "4b. what each widget showed in its first seconds after Add Widget, and the widget's log"
first_status=0
python3 -I tools/widget-sim-check/first_frames.py --run "${OUT}" >"${OUT}/first-frames.txt" 2>&1 || first_status=$?
sed 's/^/  /' "${OUT}/first-frames.txt" | tee -a "${LOG}"
first_line=$(grep -E '^FIRST FRAMES ' "${OUT}/first-frames.txt" | tail -1 || true)
[ -n "${first_line}" ] || first_line="FIRST FRAMES NOT JUDGED: first_frames.py gave no verdict (exit ${first_status})"
echo "${first_line}" >>"${OUT}/report.txt"
if [ "${first_status}" = 3 ]; then
  analyzed=3
  echo "CHECK FAILED: a widget's first seconds were not a settled picture (${OUT}/first-frames.json, first-<tag>.png)" \
    >>"${OUT}/report.txt"
fi
if [ -n "${UDID}" ]; then
  with_timeout 120 xcrun simctl spawn "${UDID}" log show --style compact --start "${RUN_STARTED}" \
    --predicate 'subsystem == "com.longroad.app.widget"' >"${OUT}/widget-log.txt" 2>&1 \
    || say "  (the widget's log could not be read)"
  requests=$(grep -c 'drawn-figure-requests' "${OUT}/widget-log.txt" 2>/dev/null || true)
  say "  the widget's log: widget-log.txt (${requests:-0} request line(s))"
  # Which of the two controls on him took each touch (`TouchHimIntent`): the toggle, which shows the strokes at once, or the button.
  through=$(sed -n 's/^.*\] touch [^ ]* through the \([a-z]*\).*$/\1/p' "${OUT}/widget-log.txt" 2>/dev/null | paste -s -d ',' - | sed 's/,/, /g' || true)
  [ -z "${through}" ] || touch_line="${touch_line} (through the ${through})"
  # What WidgetKit itself said in the widget's process: what it drew ahead, how large, and what it refused.
  with_timeout 120 xcrun simctl spawn "${UDID}" log show --info --debug --style compact --start "${RUN_STARTED}" \
    --predicate 'process == "LongroadWidget" AND (subsystem CONTAINS[c] "widget" OR subsystem CONTAINS[c] "chrono") AND subsystem != "com.longroad.app.widget"' \
    2>/dev/null | grep -i -E 'archiv|render|image|memory|size|fail|error' | cut -c1-260 | awk 'NR <= 250' >"${OUT}/widget-system-log.txt" || true
fi

# ---- 4c. The movies -------------------------------------------------------------------------------------------------------
# Each widget's different pictures out of every movie, one pixel a point (read-recording.swift), then held to the widgets' log and the film's table.
film_line="FILM NOT JUDGED (--skip-movies)"
if [ "${MOVIES}" = 1 ]; then
  step "4c. the movies: does anybody stand still out walking, does the ground go with them, does one see an entry change"
  film_status=0
  if with_timeout 300 xcrun --sdk macosx swiftc -O tools/widget-sim-check/read-recording.swift -o "${OUT}/read-recording" >>"${LOG}" 2>&1; then
    for read in minute touches scenes-small scenes-medium; do
      set --
      while IFS= read -r word; do
        [ -z "${word}" ] || set -- "$@" "${word}"
      done <<<"$(python3 -I tools/widget-sim-check/recording.py arguments "${OUT}" Widget/DrawnFigure/drawn-film.json "${read}" 2>>"${LOG}" || true)"
      if [ $# = 0 ]; then
        say "  (${read}: nothing to read)"
        continue
      fi
      with_timeout 900 "${OUT}/read-recording" "$@" 2>&1 | sed "s/^/  ${read}: /" | tee -a "${LOG}" || say "  (${read}: the movie could not be read)"
    done
    python3 -I tools/widget-sim-check/recording.py judge "${OUT}" Widget/DrawnFigure/drawn-film.json >"${OUT}/recording.txt" 2>>"${LOG}" \
      || film_status=$?
  else
    say "  (read-recording.swift did not compile: see ${LOG})"
  fi
  film_line=$(grep -m 1 -E '^FILM (OK|NOT OK|NOT JUDGED)' "${OUT}/recording.txt" 2>/dev/null || true)
  [ -n "${film_line}" ] || film_line="FILM NOT JUDGED: the movies could not be read (see ${LOG})"
  [ ! -s "${OUT}/recording.txt" ] || sed 's/^/  /' "${OUT}/recording.txt" | tee -a "${LOG}"
  if [ "${film_status}" = 3 ]; then
    analyzed=3
    echo "CHECK FAILED: the movies show a fault of the film (${OUT}/recording.json, recording-*.png)" >>"${OUT}/report.txt"
  fi
fi
if [ -s "${OUT}/recording.txt" ]; then cat "${OUT}/recording.txt" >>"${OUT}/report.txt"; else echo "${film_line}" >>"${OUT}/report.txt"; fi
# A film that is NOT OK is there to be looked at, whether that fails the check or not.
film_to_look_at=0
case "${film_line}" in "FILM NOT OK"*) film_to_look_at=1 ;; esac
if [ "${KEEP_BMP}" = 0 ]; then
  rm -f "${OUT}"/film-*.rgb "${OUT}/read-recording"
  [ "${analyzed}" = 3 ] || [ "${film_to_look_at}" = 1 ] || rm -f "${OUT}/recording-touches.mov" "${OUT}/recording-scenes.mov"
fi

# ---- 5. The widget extension's memory -------------------------------------------------------------------------------------
step "5. the widget extension's memory (peak, steady, growth across the renders) against its budget"
memory_status=0
memory_line=$(python3 -I tools/widget-sim-check/memory.py report "${OUT}/memory-samples.jsonl" --json "${OUT}/memory.json") \
  || memory_status=$?
[ -n "${memory_line}" ] || memory_line="MEMORY NOT MEASURED: memory.py gave no summary (exit ${memory_status})"
say "  ${memory_line}"
echo "${memory_line}" >>"${OUT}/report.txt"
# How much each timeline was, whether the system drew it to its end (the widget says so in its log), and how large it is kept: said, not
# judged. A widget whose timeline is not drawn to its end stands still on a phone (29 December 2026), and gives less the next time.
given_line=$(python3 -I tools/widget-sim-check/memory.py given "${OUT}/widget-log.txt" "${OUT}/timeline-archives.txt" 2>&1 | tail -1 || true)
[ -n "${given_line}" ] || given_line="TIMELINES NOT READ: memory.py gave no line"
say "  ${given_line}"
echo "${given_line}" >>"${OUT}/report.txt"
if [ "${memory_status}" = 3 ]; then
  analyzed=3
  echo "CHECK FAILED: the widget extension's memory is over its budget (${OUT}/memory.json)" >>"${OUT}/report.txt"
fi

say "  ${touch_line}"
echo "${touch_line}" >>"${OUT}/report.txt"
[ -z "${touch_memory}" ] || echo "${touch_memory} (after the touches: not judged)" >>"${OUT}/report.txt"
if [ "${touch_status}" != 0 ]; then
  analyzed=3
  echo "CHECK FAILED: a touch on the touch test did not do what it should (${OUT}/touches.log, ${OUT}/touches/)" >>"${OUT}/report.txt"
fi

# The screenshots as PNG, the BMPs removed: `cleanup`, on the way out.
say "== done: ${OUT}/report.txt, the contact sheets ${OUT}/sheet-*.png, the screenshots ${OUT}/shots/, the UI test's steps ${OUT}/ui-test/"
touch_test=$(grep -E '^widget touch-test' "${OUT}/report.txt" || echo "widget touch-test: not found by the UI test (see the regions)")
prototype=$(grep -E '^widget prototype' "${OUT}/report.txt" || echo "widget prototype: not found by the UI test (see the regions)")
if grep -q -E '^CHECK FAILED' "${OUT}/report.txt"; then
  verdict=$(grep -E '^CHECK FAILED' "${OUT}/report.txt" | tail -1)
else
  verdict=$(grep -E '^CHECK (PASSED|FAILED)' "${OUT}/report.txt" || echo "CHECK FAILED: report.txt has no verdict")
fi
# What the check leaves to be looked at from the cloud (28 December 2026; tools/mac-report.sh puts `evidence/` into the report's
# commit). One that failed: the numbers, the contact sheets, and the pictures round each touch, as small JPEGs. One that passed: its report,
# what the timelines weigh and what he did in the film (since 29 December 2026: a report that said "changed once or twice" of the drawn
# widget had stayed on the Mac).
leave_the_evidence() {
  local evidence="${OUT}/evidence" file tag picture count=0
  mkdir -p "${evidence}"
  for file in "$@"; do
    [ ! -s "${OUT}/${file}" ] || head -c 120000 "${OUT}/${file}" >"${evidence}/${file/.log/.txt}"
  done
  for tag in ${WIDGETS}; do
    for picture in "${OUT}/first-${tag}.png" "${OUT}/sheet-${tag}.png"; do
      [ -f "${picture}" ] || continue
      [ "${analyzed}" = 3 ] || [ "${picture}" = "${OUT}/sheet-prototype.png" ] || continue
      sips -s format jpeg -s formatOptions 80 "${picture}" --out "${evidence}/$(basename "${picture}" .png).jpg" >/dev/null 2>&1 || true
    done
  done
  for picture in "${OUT}"/touches/widget_sim_touch_*.png; do
    [ -f "${picture}" ] && [ "${count}" -lt 6 ] || continue
    count=$((count + 1))
    sips -s format jpeg -s formatOptions 70 -Z 1400 "${picture}" --out "${evidence}/$(basename "${picture}" .png).jpg" >/dev/null 2>&1 || true
  done
  for picture in "${OUT}"/recording-*.png; do
    [ -f "${picture}" ] || continue
    sips -s format jpeg -s formatOptions 70 "${picture}" --out "${evidence}/$(basename "${picture}" .png).jpg" >/dev/null 2>&1 || true
  done
}
if [ "${analyzed}" = 3 ]; then
  leave_the_evidence report.txt first-frames.json memory.json memory-regions.txt timeline-archives.txt ui-test-steps.log touches.log \
    scenes.log recording.json widget-log.txt || true
elif [ "${film_to_look_at}" = 1 ]; then
  leave_the_evidence report.txt timeline-archives.txt recording.json scenes.log widget-log.txt || true
else
  leave_the_evidence report.txt timeline-archives.txt recording.json || true
fi

say "VERDICT ${touch_test}"
say "VERDICT ${prototype}"
say "VERDICT ${first_line}"
say "VERDICT ${memory_line}"
say "VERDICT ${given_line}"
say "VERDICT ${touch_line}"
say "VERDICT ${film_line}"
say "${verdict}"
REPORT_WHAT=$(printf '%s' "${verdict}" | cut -c1-400)
if [ "${analyzed}" = 3 ]; then
  if [ "${REPORT_ONLY}" = 1 ]; then
    say "(--report-only: exit 0 whatever the verdict)"
    exit 0
  fi
  exit 3
fi
exit 0
