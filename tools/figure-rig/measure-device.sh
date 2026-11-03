#!/usr/bin/env bash
# Measures the app screen's figure on an iPhone connected to this Mac: builds an optimized (Profile) build, installs it, and
# records Instruments traces with xctrace while the app shows Home, then prints a summary (tools/figure-rig/measure_summary.py).
#
#   tools/figure-rig/measure-device.sh [--phase NAME] [--seconds N] [--configuration Internal|Release|DebugOptimized]
#                                      [--args "LAUNCH ARGUMENTS"] [--keep-running] [--device ID] [--team TEAMID]
#                                      [--skip-build] [--out DIR] [--publish] [--note TEXT]
#
#   --phase NAME        what the phone shows while recording, a label for the summary (default home). The checklist's
#                       phases: home (Home as it opens), focus (a focus session running: the figure walks), scrolled (Home
#                       scrolled down to its Notes: the figure paused), lowpower (home with Low Power Mode on).
#   --seconds N         length of each recording (default 60).
#   --configuration C   Internal (default: Roger's own variant, Release settings plus WHOOP, no purchase), Release (the App
#                       Store build; both are what the schemes' Profile action builds), or DebugOptimized: Debug with Swift
#                       optimization on for every target, packages included, for the DEBUG launch arguments (-DVUITest,
#                       -DVFigureClip, the GPU lane's -DVFigureRenderer metal). Never plain Debug: it runs the figure 7-8 times
#                       slower.
#   --args "..."        launch arguments for the app at each launch, split on spaces (DebugOptimized only: Release builds
#                       read none), e.g. "-DVUITest homeCalibrated" for Home with sample data, the figure walking.
#   --keep-running      record the app as it runs (a focus session, Home scrolled), attached by name, instead of relaunching
#                       it on Home before each recording.
#   --device ID         the iPhone's UDID or name (default: the first connected iPhone devicectl lists).
#   --team TEAMID       the signing team (default: $DEVELOPMENT_TEAM, else the team of the first "Apple Development"
#                       certificate in the keychain).
#   --skip-build        install and record the app this configuration built last time.
#   --out DIR           where the traces and summary.md go (default ~/Longroad-measurements/<date>-<phase>).
#   --publish           commit summary.md to docs/measurements/ on the current branch (never main) and push it.
#   --note TEXT         a line for the summary (the phone's state, what was on screen).
#
# What it records, each for --seconds, on the app's process (relaunched before each recording unless --keep-running):
#   1. Animation Hitches with the os_signpost instrument: hitch time, and the figure's signposts (subsystem com.longroad.app,
#      category figure, Sources/SceneRendering/FigureSignposts.swift: pose, draw, hand-over, held, paused, rate; the Metal
#      path's pose and encode).
#   2. Time Profiler with os_signpost: the main thread's time, and the share in the figure's code.
#   3. Power Profiler, when this Xcode has it (Xcode 26 and later): CPU, GPU and display power.
# The summary gives frame intervals, the hitch time ratio, the cost per frame and the share of time paused (held or out of
# sight). The checklist that says which phases to run and what passes is in tools/figure-rig/README.md, "Measuring on a phone".
#
# Needs: Xcode with its command-line tools, xcodegen (brew install xcodegen), an iPhone paired with this Mac with Developer
# Mode on, unlocked, its screen on, and Longroad in the foreground on the phase's screen. It replaces the Longroad installed on
# the phone with this build (the data stays; reinstall from TestFlight afterwards if that is what was there). The traces stay on
# this Mac: they hold the app's symbols and timings, no health data; delete them when done.
set -euo pipefail

ROOT=$(cd "$(dirname "$0")/../.." && pwd)
PHASE=home
SECONDS_EACH=60
CONFIG=Internal
DEVICE=""
TEAM="${DEVELOPMENT_TEAM:-}"
SKIP_BUILD=0
OUT=""
PUBLISH=0
NOTE=""
LAUNCH_ARGS=""
KEEP_RUNNING=0
BUNDLE_ID=com.longroad.app

usage() { sed -n '2,42p' "$0" | sed 's/^# \{0,1\}//'; }

while [[ $# -gt 0 ]]; do
    case "$1" in
        --phase) PHASE=$2; shift 2 ;;
        --seconds) SECONDS_EACH=$2; shift 2 ;;
        --configuration) CONFIG=$2; shift 2 ;;
        --device) DEVICE=$2; shift 2 ;;
        --team) TEAM=$2; shift 2 ;;
        --skip-build) SKIP_BUILD=1; shift ;;
        --out) OUT=$2; shift 2 ;;
        --publish) PUBLISH=1; shift ;;
        --note) NOTE=$2; shift 2 ;;
        --args) LAUNCH_ARGS=$2; shift 2 ;;
        --keep-running) KEEP_RUNNING=1; shift ;;
        -h|--help) usage; exit 0 ;;
        *) echo "measure-device: unknown option $1" >&2; usage >&2; exit 2 ;;
    esac
done
# The scheme, the Xcode configuration, and the build settings that make it optimized.
BUILD_SETTINGS=()
case "$CONFIG" in
    Internal) SCHEME="Longroad Internal"; XCODE_CONFIG=Internal ;;
    Release) SCHEME="Longroad"; XCODE_CONFIG=Release ;;
    DebugOptimized) SCHEME="Longroad"; XCODE_CONFIG=Debug; BUILD_SETTINGS=(SWIFT_OPTIMIZATION_LEVEL=-O SWIFT_COMPILATION_MODE=wholemodule) ;;
    *) echo "measure-device: --configuration is Internal, Release or DebugOptimized (optimized builds); Debug is 7-8 times slower" >&2; exit 2 ;;
esac
if [[ -n "$LAUNCH_ARGS" && "$CONFIG" != DebugOptimized ]]; then
    echo "measure-device: --args needs --configuration DebugOptimized (Release builds read no launch arguments)" >&2
    exit 2
fi
read -r -a APP_ARGS <<< "$LAUNCH_ARGS"
[[ "$SECONDS_EACH" =~ ^[0-9]+$ && "$SECONDS_EACH" -ge 10 ]] || { echo "measure-device: --seconds is a whole number, at least 10" >&2; exit 2; }
[[ "$PHASE" =~ ^[a-z0-9-]+$ ]] || { echo "measure-device: --phase is lower-case letters, digits and dashes" >&2; exit 2; }
command -v xcrun >/dev/null || { echo "measure-device: needs Xcode's command-line tools (xcrun)" >&2; exit 1; }

STAMP=$(date +%Y-%m-%d-%H%M)
OUT=${OUT:-$HOME/Longroad-measurements/$STAMP-$PHASE}
mkdir -p "$OUT"
BUILD_DIR=${LONGROAD_MEASURE_BUILD:-$HOME/Longroad-measurements/build-$CONFIG}
cd "$ROOT"

# ---- the iPhone -------------------------------------------------------------------------------------------------------
LIST_JSON=$(mktemp "${TMPDIR:-/tmp}/lr-devices.XXXXXX")
trap 'rm -f "$LIST_JSON"' EXIT
if ! xcrun devicectl list devices --json-output "$LIST_JSON" >/dev/null 2>&1; then
    echo "measure-device: xcrun devicectl list devices failed (is the phone paired and Xcode up to date?)" >&2
    exit 1
fi
read -r UDID DEVICE_NAME MODEL OS_VERSION < <(/usr/bin/python3 -I - "$LIST_JSON" "$DEVICE" <<'PY'
import json, sys
devices = json.load(open(sys.argv[1])).get("result", {}).get("devices", [])
wanted = sys.argv[2]
def fields(d):
    hw, dp = d.get("hardwareProperties", {}), d.get("deviceProperties", {})
    return [hw.get("udid", ""), dp.get("name", "iPhone"), hw.get("marketingName", hw.get("productType", "?")), dp.get("osVersionNumber", "?")]
phones = [d for d in devices if d.get("hardwareProperties", {}).get("deviceType") == "iPhone"]
if wanted:
    phones = [d for d in phones if wanted in (d.get("identifier"), d.get("hardwareProperties", {}).get("udid"), d.get("deviceProperties", {}).get("name"))]
state = lambda d: d.get("connectionProperties", {}).get("tunnelState", "")
ranked = [d for d in phones if state(d) == "connected"] + [d for d in phones if state(d) not in ("connected", "unavailable")]
print(" ".join(x.replace(" ", "_") for x in fields(ranked[0])) if ranked else "")
PY
)
if [[ -z "${UDID:-}" ]]; then
    echo "measure-device: no connected iPhone${DEVICE:+ named $DEVICE} (connect it by cable, unlock it, trust this Mac)" >&2
    exit 1
fi
echo "iPhone: ${DEVICE_NAME//_/ } (${MODEL//_/ }, iOS $OS_VERSION), $UDID"

# ---- build and install ------------------------------------------------------------------------------------------------
APP="$BUILD_DIR/Build/Products/$XCODE_CONFIG-iphoneos/Longroad.app"
if [[ $SKIP_BUILD = 0 ]]; then
    if [[ -z "$TEAM" ]]; then
        # The team of the first Apple Development certificate (its subject's OU).
        TEAM=$(security find-certificate -c "Apple Development" -p 2>/dev/null | openssl x509 -noout -subject 2>/dev/null \
            | sed -n 's/.*OU *= *\([A-Z0-9]\{10\}\).*/\1/p' | head -1 || true)
    fi
    [[ -n "$TEAM" ]] || { echo "measure-device: no signing team: pass --team or set DEVELOPMENT_TEAM (Xcode > Settings > Accounts)" >&2; exit 1; }
    command -v xcodegen >/dev/null || brew install xcodegen
    DEVELOPMENT_TEAM=$TEAM tools/generate-project.sh
    echo "Building $SCHEME ($CONFIG) for the phone; log: $OUT/build.log"
    if ! xcodebuild build -project Longroad.xcodeproj -scheme "$SCHEME" -configuration "$XCODE_CONFIG" -destination "id=$UDID" \
        -derivedDataPath "$BUILD_DIR" -allowProvisioningUpdates DEVELOPMENT_TEAM="$TEAM" ${BUILD_SETTINGS[@]+"${BUILD_SETTINGS[@]}"} \
        > "$OUT/build.log" 2>&1; then
        grep -E "error:" "$OUT/build.log" | sort -u | head -20
        echo "measure-device: the build failed (log: $OUT/build.log)" >&2
        exit 1
    fi
fi
[[ -d "$APP" ]] || { echo "measure-device: no $APP (build first, without --skip-build)" >&2; exit 1; }
echo "Installing $APP"
xcrun devicectl device install app --device "$UDID" "$APP" > "$OUT/install.log" 2>&1 \
    || { tail -5 "$OUT/install.log"; echo "measure-device: install failed (is the phone unlocked?)" >&2; exit 1; }

COMMIT=$(git rev-parse --short HEAD)
BRANCH=$(git rev-parse --abbrev-ref HEAD)
/usr/bin/python3 -I -c 'import json, sys
keys = ["phase", "date", "commit", "branch", "device", "model", "os", "configuration", "seconds", "note"]
json.dump(dict(zip(keys, sys.argv[2:])), open(sys.argv[1], "w"), indent=1)' \
    "$OUT/meta.json" "$PHASE" "$STAMP" "$COMMIT" "$BRANCH" "${DEVICE_NAME//_/ }" "${MODEL//_/ }" "iOS $OS_VERSION" \
    "$CONFIG ($SCHEME scheme)${LAUNCH_ARGS:+, launched with $LAUNCH_ARGS}" "$SECONDS_EACH s each" "$NOTE"

# ---- record -----------------------------------------------------------------------------------------------------------
TEMPLATES=$(xcrun xctrace list templates 2>/dev/null || true)
has_template() { awk -v want="$1" '{ gsub(/^[ \t]+|[ \t]+$/, "") } $0 == want { found = 1 } END { exit !found }' <<< "$TEMPLATES"; }

launch() {
    # Relaunches the app (fresh, on Home) and prints its process id. The app's own arguments follow `--`, so devicectl does not
    # read `-DV…` as its options.
    local json; json=$(mktemp "${TMPDIR:-/tmp}/lr-launch.XXXXXX")
    local passed=()
    if [[ -n "$LAUNCH_ARGS" ]]; then passed=(-- "${APP_ARGS[@]}"); fi
    xcrun devicectl device process launch --device "$UDID" --terminate-existing --json-output "$json" "$BUNDLE_ID" \
        ${passed[@]+"${passed[@]}"} > /dev/null 2>&1 || true
    /usr/bin/python3 -I -c 'import json,sys; print(json.load(open(sys.argv[1])).get("result",{}).get("process",{}).get("processIdentifier",""))' "$json" 2>/dev/null || true
    rm -f "$json"
}

record() {
    local name=$1 template=$2; shift 2
    if ! has_template "$template"; then
        echo "  $template: not in this Xcode (xctrace list templates); skipped"
        return 0
    fi
    local target
    if [[ $KEEP_RUNNING = 1 ]]; then
        # The app as Roger left it (a session running, Home scrolled): attached by its process name.
        target=Longroad
    else
        target=$(launch)
        if [[ -z "$target" ]]; then
            echo "  $template: could not launch $BUNDLE_ID on the phone; skipped" >&2
            return 0
        fi
        # Give the app a few seconds to settle on Home before recording.
        sleep 5
    fi
    echo "  $template, ${SECONDS_EACH} s (process $target) -> $name.trace"
    if ! xcrun xctrace record --template "$template" "$@" --device "$UDID" --time-limit "${SECONDS_EACH}s" \
        --output "$OUT/$name.trace" --attach "$target" > "$OUT/$name.log" 2>&1; then
        tail -3 "$OUT/$name.log"
        echo "  $template: xctrace record failed (log: $OUT/$name.log)" >&2
    fi
}

echo "Recording phase '$PHASE' into $OUT (keep the phone unlocked, on the phase's screen)"
record hitches "Animation Hitches" --instrument os_signpost
record time-profile "Time Profiler" --instrument os_signpost
record power "Power Profiler"

/usr/bin/python3 -I tools/figure-rig/measure_summary.py "$OUT"

if [[ $PUBLISH = 1 ]]; then
    [[ "$BRANCH" != main ]] || { echo "measure-device: --publish refuses main; check out the work branch" >&2; exit 1; }
    DEST="docs/measurements/figure-$STAMP-$PHASE.md"
    mkdir -p docs/measurements
    cp "$OUT/summary.md" "$DEST"
    git add "$DEST"
    git commit -q -m "docs(measurements): the figure on a phone, phase $PHASE ($STAMP, ${MODEL//_/ })" -- "$DEST"
    git push -q origin "HEAD:$BRANCH" || { git pull -q --rebase origin "$BRANCH" && git push -q origin "HEAD:$BRANCH"; }
    echo "Published $DEST on $BRANCH"
fi
echo "Traces and summary: $OUT"
