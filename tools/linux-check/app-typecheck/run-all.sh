#!/bin/bash
# Full-app stub type-check, all steps. Usage: run-all.sh   (settings in env.sh: WT, OUT, SWIFTC)
# Exit status 0 only when every step is clean. Logs in $OUT/logs/.
set -uo pipefail
HERE=$(cd "$(dirname "$0")" && pwd)
source "$HERE/env.sh"
rm -rf "$OUT/mods" "$OUT/gen"
status=0
bash "$HERE/build-real.sh" "$WT" || exit 2          # pure packages, API only
bash "$HERE/build-sys.sh" || exit 2                 # system stubs + Storage / WhoopClient / HealthKitSource / Ingestion, API only
bash "$HERE/build-upper.sh" || status=1             # AppCore + AppPresentation, full bodies
bash "$HERE/build-ui.sh" || status=1                # UI stubs, SceneRendering (API), WidgetCore (full)
bash "$HERE/typecheck.sh" all both || status=1      # App+Shared, Widget+Shared; Debug, Release, Internal and Beta
bash "$HERE/typecheck.sh" uitests                   # UITests + AccessibilityID.swift
# Known Linux-only gaps: swift-corelibs-foundation has no NSPredicate(format:) and NSNumber is not CVarArg there.
if grep -E '^/.*error:' "$OUT/logs/LongroadUITests-debug.log" | grep -vE "renamed to 'init\(block:\)'|'NSNumber' does not conform to expected type 'CVarArg'" | grep -q .; then
    status=1
fi
bash "$HERE/silcheck.sh" all both || status=1       # same configurations + AppPresentation / WidgetCore / AppCore through SIL diagnostics
echo "run-all status=$status"
exit $status
