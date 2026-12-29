#!/bin/bash
# Step 6: SIL-level diagnostics (Swift 6 region-based isolation / `sending` checks, definite initialization, unreachable code,
# missing returns) only run after SIL generation, which `-typecheck` skips. Emit SIL for the whole module (no object code).
# Run typecheck.sh first (it prepares src-app / src-widget / src-uitests). Usage: silcheck.sh [app|widget|uitests|packages|tests|all] [debug|release|both]
# `uitests` (28 December 2026): every UI test is in the one target the widget's simulator check builds first on a Mac.
# `tests` (25 December 2026) is not part of `all`: the Mac-only test targets and the packages `packages` leaves out, as `swift test`
# builds them (DEBUG), about 6 minutes; run build-tests.sh first (it expands SwiftData's macros). Names after it pick single ones:
# silcheck.sh tests AppCoreTests Storage.
# shellcheck disable=SC1091,SC2046 # env.sh is sourced from this folder; $(find …) is a file list (no spaces).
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
    grep -E "$DIAG.*(error|warning):" "$LOG/sil-$module-$label.log" | sort -u
    local errors warnings
    errors=$(grep -cE "$DIAG.*error:" "$LOG/sil-$module-$label.log")
    warnings=$(grep -cE "$DIAG.*warning:" "$LOG/sil-$module-$label.log")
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
if [ "$which" = all ] || [ "$which" = uitests ]; then
    sil LongroadUITests "$OUT/src-uitests" debug -D DEBUG || status=1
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
        grep -E "$DIAG.*(error|warning):" "$LOG/sil-$pkg.log" | sort -u
        errors=$(grep -cE "$DIAG.*error:" "$LOG/sil-$pkg.log")
        warnings=$(grep -cE "$DIAG.*warning:" "$LOG/sil-$pkg.log")
        echo "   rc=$rc errors=$errors warnings=$warnings"
        [ "$rc" = 0 ] && [ "$errors" = 0 ] && [ "$warnings" = 0 ] || status=1
    done
fi
if [ "$which" = tests ]; then
    [ $# -gt 0 ] && shift
    names=("$@")
    if [ "${#names[@]}" = 0 ]; then
        names=(AppCoreTests AppPresentationTests WidgetCoreTests InspectCoreTests WhoopClientTests HealthKitSourceTests StorageTests
               IngestionTests Storage Ingestion WhoopClient HealthKitSource InspectCore)
    fi
    for name in "${names[@]}"; do
        dir=$WT/Sources/$name
        extra=()
        case "$name" in
            Storage|StorageTests|IngestionTests) dir=$OUT/gen/tests-$name ;;
            *Tests) dir=$WT/Tests/$name ;;
            Ingestion) extra=("$HERE/stubs/BundleModule.swift" "$HERE/stubs/LinuxNetworking.swift") ;;
            WhoopClient) extra=("$HERE/stubs/LinuxNetworking.swift") ;;
        esac
        echo "== SIL $name"
        "$SW" -emit-sil -wmo -o /dev/null -parse-as-library -swift-version 6 -D DEBUG -enable-testing -I "$M" -module-name "$name" \
            -Xfrontend -import-module -Xfrontend AppleFoundation -Xfrontend -import-module -Xfrontend Security \
            $(find "$dir" -name '*.swift' | sort) "${extra[@]}" > "$LOG/sil-$name.log" 2>&1
        rc=$?
        grep -E "$DIAG.*(error|warning):" "$LOG/sil-$name.log" | sort -u
        errors=$(grep -cE "$DIAG.*error:" "$LOG/sil-$name.log")
        warnings=$(grep -cE "$DIAG.*warning:" "$LOG/sil-$name.log")
        echo "   rc=$rc errors=$errors warnings=$warnings"
        [ "$rc" = 0 ] && [ "$errors" = 0 ] && [ "$warnings" = 0 ] || status=1
    done
fi
exit $status
