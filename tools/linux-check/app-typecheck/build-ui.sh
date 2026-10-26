#!/bin/bash
# Step 4: UI framework stubs (CoreGraphics, UniformTypeIdentifiers, CoreText, AppIntents, ActivityKit, UserNotifications,
# BackgroundTasks, MetricKit, StoreKit, SwiftUI, WidgetKit), then SceneRendering and WidgetCore from real sources with full
# body type-checking.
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
    "$SW" -parse-as-library -swift-version "${MODE:-6}" -I "$M" -emit-module -module-name "$name" \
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
SKIP=1 emit SceneRendering $(src SceneRendering) "$HERE/stubs/BundleModule.swift" || status=1
# Full bodies of the watercolor renderer (24 October 2026): typecheck only, against the module just emitted.
"$SW" -typecheck -parse-as-library -swift-version 6 -I "$M" -module-name SceneRenderingFull $(src SceneRendering) "$HERE/stubs/BundleModule.swift" > "$LOG/SceneRendering-full.log" 2>&1
echo "-- SceneRendering full bodies: errors=$(grep -cE '^/.*error:' "$LOG/SceneRendering-full.log") warnings=$(grep -cE '^/.*warning:' "$LOG/SceneRendering-full.log")"
emit WidgetCore $(src WidgetCore) || status=1
exit $status
