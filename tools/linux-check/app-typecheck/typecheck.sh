#!/bin/bash
# Step 5: type-check the App target (App/ + Shared/, module Longroad, LONGROAD_APP) and the widget target (Widget/ + Shared/,
# module LongroadWidget) in the four configurations of project.yml: debug (DEBUG LONGROAD_WHOOP), release (none), internal
# (LONGROAD_WHOOP LONGROAD_FREE LONGROAD_MOTION_TEST) and beta (LONGROAD_FREE); BuildVariantGuardTests compares the flags here
# and in silcheck.sh with project.yml's. `#Preview` blocks become plain functions.
# Usage: typecheck.sh [app|widget|all] [debug|release|both]   (release = the three release-type configurations)
set -uo pipefail
HERE=$(cd "$(dirname "$0")" && pwd)
source "$HERE/env.sh"
M=$OUT/mods
LOG=$OUT/logs
mkdir -p "$LOG"
which=${1:-all}
configs=${2:-both}
prep() {  # prep <outdir> <dirs...>
    local out=$1; shift
    rm -rf "$out"; mkdir -p "$out"
    local d f base
    for d in "$@"; do
        while IFS= read -r f; do
            base=$(echo "${f#"$WT"/}" | sed 's#/#__#g')
            python3 "$HERE/preview.py" "$f" "$out/$base"
        done < <(find "$WT/$d" -name '*.swift' | sort)
    done
}
check() {  # check <module> <srcdir> <label> <flags...>
    local module=$1 dir=$2 label=$3; shift 3
    echo "== $module $label"
    # shellcheck disable=SC2086 # $TIMING is two flag pairs (env.sh)
    "$SW" -typecheck -continue-building-after-errors -j 3 -swift-version 6 -module-name "$module" -I "$M" $TIMING -Xfrontend -import-module -Xfrontend AppleFoundation -Xfrontend -import-module -Xfrontend CoreGraphics "$@" "$dir"/*.swift > "$LOG/$module-$label.log" 2>&1
    local rc=$?
    grep -E '^/.*(error|warning):' "$LOG/$module-$label.log" | sort -u
    local errors warnings
    errors=$(grep -cE '^(/|<unknown>).*error:' "$LOG/$module-$label.log")
    warnings=$(grep -cE '^(/|<unknown>).*warning:' "$LOG/$module-$label.log")
    echo "   rc=$rc errors=$errors warnings=$warnings"
    # A warning fails the step too: the bar is zero warnings, and swiftc exits 0 with warnings.
    [ "$rc" = 0 ] && [ "$errors" = 0 ] && [ "$warnings" = 0 ]
}
status=0
if [ "$which" = all ] || [ "$which" = app ]; then
    prep "$OUT/src-app" App Shared
    if [ "$configs" != release ]; then check Longroad "$OUT/src-app" debug -D DEBUG -D LONGROAD_APP -D LONGROAD_WHOOP || status=1; fi
    if [ "$configs" != debug ]; then check Longroad "$OUT/src-app" release -D LONGROAD_APP || status=1; fi
    if [ "$configs" != debug ]; then check Longroad "$OUT/src-app" internal -D LONGROAD_APP -D LONGROAD_WHOOP -D LONGROAD_FREE -D LONGROAD_MOTION_TEST || status=1; fi
    if [ "$configs" != debug ]; then check Longroad "$OUT/src-app" beta -D LONGROAD_APP -D LONGROAD_FREE || status=1; fi
fi
if [ "$which" = all ] || [ "$which" = widget ]; then
    prep "$OUT/src-widget" Widget Shared
    if [ "$configs" != release ]; then check LongroadWidget "$OUT/src-widget" debug -D DEBUG -D LONGROAD_WHOOP || status=1; fi
    if [ "$configs" != debug ]; then check LongroadWidget "$OUT/src-widget" release || status=1; fi
    if [ "$configs" != debug ]; then check LongroadWidget "$OUT/src-widget" internal -D LONGROAD_WHOOP -D LONGROAD_FREE -D LONGROAD_MOTION_TEST || status=1; fi
    if [ "$configs" != debug ]; then check LongroadWidget "$OUT/src-widget" beta -D LONGROAD_FREE || status=1; fi
fi
if [ "$which" = uitests ]; then
    # The UI test bundle compiles UITests/ plus App/Chrome/AccessibilityID.swift (project.yml); no DEBUG difference.
    rm -rf "$OUT/src-uitests"; mkdir -p "$OUT/src-uitests"
    find "$WT/UITests" -name '*.swift' -exec cp {} "$OUT/src-uitests/" \;
    cp "$WT/App/Chrome/AccessibilityID.swift" "$OUT/src-uitests/"
    check LongroadUITests "$OUT/src-uitests" debug -D DEBUG || status=1
fi
exit $status
