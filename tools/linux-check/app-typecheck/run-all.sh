#!/bin/bash
# Full-app stub type-check, all steps. Usage: run-all.sh   (settings in env.sh: WT, OUT, SWIFTC)
# Exit status 0 only when every step is clean. Logs in $OUT/logs/.
set -uo pipefail
HERE=$(cd "$(dirname "$0")" && pwd)
source "$HERE/env.sh"
# The logs too: the final step reads every log in $OUT/logs/, and a log no step writes any more must not count.
rm -rf "$OUT/mods" "$OUT/gen" "$OUT/logs"
status=0
python3 -I "$HERE/stub-guard.py" || status=1         # no stub declares an API the iOS SDK lacks (sdk-absent.txt)
bash "$HERE/build-real.sh" "$WT" || exit 2          # pure packages, API only
bash "$HERE/build-sys.sh" || exit 2                 # system stubs + Storage / WhoopClient / HealthKitSource / Ingestion, API only
bash "$HERE/build-upper.sh" || status=1             # AppCore + AppPresentation, full bodies
bash "$HERE/build-ui.sh" || status=1                # UI stubs, SceneRendering (API), WidgetCore (full)
bash "$HERE/build-tests.sh" || status=1             # the Mac-only test targets and package bodies, full bodies
bash "$HERE/typecheck.sh" all both || status=1      # App+Shared, Widget+Shared; Debug, Release, Internal and Beta
bash "$HERE/typecheck.sh" uitests                   # UITests + AccessibilityID.swift
# Known Linux-only gaps: swift-corelibs-foundation has no NSPredicate(format:) and NSNumber is not CVarArg there, and
# swift-corelibs-xctest has no XCTestCase.executionTimeAllowance (the screenshot tour sets it for Xcode Cloud).
# (Captured first: under pipefail, `… | grep -q .` can fail on the upstream grep's SIGPIPE and read as clean.)
UITEST_LOG="$OUT/logs/LongroadUITests-debug.log"
if [ ! -f "$UITEST_LOG" ]; then
    status=1
else
    unexpected=$(grep -E '^(/|<unknown>).*(error|warning):' "$UITEST_LOG" \
        | grep -vE "renamed to 'init\(block:\)'|'NSNumber' does not conform to expected type 'CVarArg'|cannot find 'executionTimeAllowance' in scope" || true)
    if [ -n "$unexpected" ]; then
        status=1
    fi
fi
bash "$HERE/silcheck.sh" all both || status=1       # same configurations + AppPresentation / WidgetCore / AppCore through SIL diagnostics
bash "$HERE/needles.sh" || status=1                 # the release harness's needles, searched in each configuration's object code
# Slow type-checks (12 November 2026): every expression or function body over the limits in env.sh's $TIMING, from all the logs
# (each step above already failed on its warnings; this lists them in one place, with repository paths).
python3 -I "$HERE/../typecheck-time.py" report --root "$WT" --label app-typecheck "$OUT"/logs/*.log || status=1
echo "run-all status=$status"
exit $status
