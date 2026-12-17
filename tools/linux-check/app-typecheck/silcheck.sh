#!/bin/bash
# Step 6: SIL-level diagnostics (Swift 6 region-based isolation / `sending` checks, definite initialization, unreachable code,
# missing returns) only run after SIL generation, which `-typecheck` skips. Emit SIL for the whole module (no object code).
# Run typecheck.sh first (it prepares src-app / src-widget). Usage: silcheck.sh [app|widget|packages|all] [debug|release|both]
set -uo pipefail
HERE=$(cd "$(dirname "$0")" && pwd)
source "$HERE/env.sh"
M=$OUT/mods
LOG=$OUT/logs
which=${1:-all}
configs=${2:-debug}
flags=(-emit-sil -wmo -o /dev/null -swift-version 6 -I "$M" -Xfrontend -import-module -Xfrontend AppleFoundation
       -Xfrontend -import-module -Xfrontend CoreGraphics)
sil() {  # sil <module> <srcdir> <label> <defines...>
    local module=$1 dir=$2 label=$3; shift 3
    echo "== SIL $module $label"
    "$SW" "${flags[@]}" -module-name "$module" "$@" "$dir"/*.swift > "$LOG/sil-$module-$label.log" 2>&1
    local rc=$?
    grep -E '^/.*(error|warning):' "$LOG/sil-$module-$label.log" | sort -u
    local errors warnings
    errors=$(grep -cE '^(/|<unknown>).*error:' "$LOG/sil-$module-$label.log")
    warnings=$(grep -cE '^(/|<unknown>).*warning:' "$LOG/sil-$module-$label.log")
    echo "   rc=$rc errors=$errors warnings=$warnings"
    # A warning fails the step too: the bar is zero warnings, and swiftc exits 0 with warnings.
    [ "$rc" = 0 ] && [ "$errors" = 0 ] && [ "$warnings" = 0 ]
}
status=0
if [ "$which" = all ] || [ "$which" = app ]; then
    if [ "$configs" != release ]; then sil Longroad "$OUT/src-app" debug -D DEBUG -D LONGROAD_APP -D LONGROAD_WHOOP || status=1; fi
    if [ "$configs" != debug ]; then sil Longroad "$OUT/src-app" release -D LONGROAD_APP || status=1; fi
    if [ "$configs" != debug ]; then sil Longroad "$OUT/src-app" internal -D LONGROAD_APP -D LONGROAD_WHOOP -D LONGROAD_FREE -D LONGROAD_MOTION_TEST || status=1; fi
    if [ "$configs" != debug ]; then sil Longroad "$OUT/src-app" beta -D LONGROAD_APP -D LONGROAD_FREE || status=1; fi
fi
if [ "$which" = all ] || [ "$which" = widget ]; then
    if [ "$configs" != release ]; then sil LongroadWidget "$OUT/src-widget" debug -D DEBUG -D LONGROAD_WHOOP || status=1; fi
    if [ "$configs" != debug ]; then sil LongroadWidget "$OUT/src-widget" release || status=1; fi
    if [ "$configs" != debug ]; then sil LongroadWidget "$OUT/src-widget" internal -D LONGROAD_WHOOP -D LONGROAD_FREE -D LONGROAD_MOTION_TEST || status=1; fi
    if [ "$configs" != debug ]; then sil LongroadWidget "$OUT/src-widget" beta -D LONGROAD_FREE || status=1; fi
fi
if [ "$which" = all ] || [ "$which" = packages ]; then
    # The Mac-only packages the Field Notebook work changed, through the same SIL diagnostics (library mode); SceneRendering since
    # the figure's Metal path (3 November 2026: region-based isolation across the display link, Metal's handlers and the
    # first-use task).
    for pkg in AppPresentation WidgetCore AppCore SceneRendering; do
        extra=()
        [ "$pkg" = AppCore ] && extra=("$HERE/stubs/CFTypeID.swift")
        [ "$pkg" = SceneRendering ] && extra=("$HERE/stubs/BundleModule.swift")
        echo "== SIL $pkg"
        "$SW" -emit-sil -wmo -o /dev/null -parse-as-library -swift-version 6 -I "$M" -module-name "$pkg" \
            $(find "$WT/Sources/$pkg" -name '*.swift' | sort) "${extra[@]}" > "$LOG/sil-$pkg.log" 2>&1
        rc=$?
        grep -E '^/.*(error|warning):' "$LOG/sil-$pkg.log" | sort -u
        errors=$(grep -cE '^(/|<unknown>).*error:' "$LOG/sil-$pkg.log")
        warnings=$(grep -cE '^(/|<unknown>).*warning:' "$LOG/sil-$pkg.log")
        echo "   rc=$rc errors=$errors warnings=$warnings"
        [ "$rc" = 0 ] && [ "$errors" = 0 ] && [ "$warnings" = 0 ] || status=1
    done
fi
exit $status
