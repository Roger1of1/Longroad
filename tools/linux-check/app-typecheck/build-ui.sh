#!/bin/bash
# Step 4: UI framework stubs (CoreGraphics, UniformTypeIdentifiers, CoreText, AppIntents, ActivityKit, UserNotifications,
# BackgroundTasks, MetricKit, StoreKit, SwiftUI, WidgetKit), then SceneRendering and WidgetCore from real sources with full
# body type-checking, and SceneRenderingTests.
# shellcheck disable=SC2086 # $TIMING is two flag pairs (env.sh)
set -uo pipefail
HERE=$(cd "$(dirname "$0")" && pwd)
source "$HERE/env.sh"
M=$OUT/mods
U=$HERE/stubs/ui
G=$OUT/gen
LOG=$OUT/logs
mkdir -p "$M" "$G" "$LOG"
emit() {
    local name=$1; shift
    echo "-- $name"
    "$SW" -parse-as-library -swift-version "${MODE:-6}" -I "$M" -emit-module -module-name "$name" $TIMING \
        ${SKIP:+-Xfrontend -experimental-skip-all-function-bodies} -emit-module-path "$M/$name.swiftmodule" "$@" > "$LOG/$name.log" 2>&1
    local rc=$?
    grep -E '^/.*(error|warning):' "$LOG/$name.log" | sort -u | head -60 || true
    return $rc
}
src() { find "$WT/Sources/$1" -name '*.swift' | sort; }
python3 - "$U/SystemKits.swift" "$G" <<'PY'
import sys, re
text = open(sys.argv[1]).read()
parts = re.split(r"^// MODULE: (\w+)\n", text, flags=re.M)
for i in range(1, len(parts), 2):
    open(f"{sys.argv[2]}/{parts[i]}.swift", "w").write(parts[i + 1])
PY
stop() { echo "stub module failed"; exit 2; }
MODE=5 emit UniformTypeIdentifiers "$U/UniformTypeIdentifiers.swift" || stop
MODE=5 emit CoreText "$U/CoreText.swift" || stop
MODE=5 emit AppIntents "$G/AppIntents.swift" || stop
MODE=5 emit ActivityKit "$G/ActivityKit.swift" || stop
MODE=5 emit UserNotifications "$G/UserNotifications.swift" || stop
MODE=5 emit BackgroundTasks "$G/BackgroundTasks.swift" || stop
MODE=5 emit MetricKit "$G/MetricKit.swift" || stop
MODE=5 emit StoreKit "$G/StoreKit.swift" || stop
emit SwiftUI "$U/SwiftUI.swift" "$U/SwiftUIExtra.swift" "$U/SwiftUILane5.swift" "$U/SwiftUIWidget.swift" "$U"/SwiftUIMore*.swift || stop
emit WidgetKit "$U/WidgetKit.swift" "$U/WidgetKitMore.swift" || stop
MODE=5 emit XCTest "$U/XCTest.swift" || stop
MODE=5 emit ImageIO "$U/ImageIO.swift" || stop

status=0
# Emitted for testing too, so that SceneRenderingTests' `@testable import` type-checks below (3 November 2026).
SKIP=1 emit SceneRendering -enable-testing $(src SceneRendering) "$HERE/stubs/BundleModule.swift" || status=1
# Full bodies of the watercolor renderer (24 October 2026): typecheck only, against the module just emitted.
"$SW" -typecheck -parse-as-library -swift-version 6 -I "$M" $TIMING -module-name SceneRenderingFull $(src SceneRendering) "$HERE/stubs/BundleModule.swift" > "$LOG/SceneRendering-full.log" 2>&1
rc_full=$?
# The same in DEBUG with the `#Preview` blocks as functions (28 October 2026: the previews, the figure's strip grid among them).
rm -rf "$G/scene-debug"; mkdir -p "$G/scene-debug"
for f in $(src SceneRendering); do python3 "$HERE/preview.py" "$f" "$G/scene-debug/$(basename "$f")"; done
"$SW" -typecheck -parse-as-library -swift-version 6 -D DEBUG -I "$M" $TIMING -module-name SceneRenderingDebug "$G"/scene-debug/*.swift "$HERE/stubs/BundleModule.swift" > "$LOG/SceneRendering-debug.log" 2>&1
rc_debug=$?
for pass in full debug; do
    log="$LOG/SceneRendering-$pass.log"
    rc_var=rc_$pass
    errors=$(grep -cE '^(/|<unknown>).*error:' "$log")
    warnings=$(grep -cE '^(/|<unknown>).*warning:' "$log")
    echo "-- SceneRendering full bodies ($pass): rc=${!rc_var} errors=$errors warnings=$warnings"
    grep -E '^(/|<unknown>).*(error|warning):' "$log" | sort -u | awk 'NR <= 40'
    if [ "${!rc_var}" != 0 ] || [ "$errors" != 0 ] || [ "$warnings" != 0 ]; then status=1; fi
done
# SceneRenderingTests (Mac-only; 3 November 2026, with the figure's Metal path and its pixel tests): type-checked against the
# stubs with Swift Testing, as `swift test` builds them on the Mac (DEBUG).
find "$WT/Tests/SceneRenderingTests" -name '*.swift' | sort > "$G/scene-tests.list"
"$SW" -typecheck -parse-as-library -swift-version 6 -D DEBUG -I "$M" $TIMING -module-name SceneRenderingTests $(cat "$G/scene-tests.list") \
    > "$LOG/SceneRenderingTests.log" 2>&1
rc_tests=$?
errors=$(grep -cE '^(/|<unknown>).*error:' "$LOG/SceneRenderingTests.log")
warnings=$(grep -cE '^(/|<unknown>).*warning:' "$LOG/SceneRenderingTests.log")
echo "-- SceneRenderingTests: rc=$rc_tests errors=$errors warnings=$warnings"
grep -E '^(/|<unknown>).*(error|warning):' "$LOG/SceneRenderingTests.log" | sort -u | awk 'NR <= 40'
if [ "$rc_tests" != 0 ] || [ "$errors" != 0 ] || [ "$warnings" != 0 ]; then status=1; fi
emit WidgetCore -enable-testing $(src WidgetCore) || status=1
exit $status
