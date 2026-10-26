#!/bin/bash
# Sanity check for silcheck.sh: a module that type-checks but has Swift 6 data-race / definite-initialization errors
# must fail at the SIL stage.
set -uo pipefail
HERE=$(cd "$(dirname "$0")" && pwd)
source "$HERE/env.sh"
M=$OUT/mods
T=$OUT/sanity-sil
rm -rf "$T"; mkdir -p "$T"
cp "$OUT"/src-app/*.swift "$T/"
cat > "$T/zz_injected.swift" <<'EOF'
import Foundation

final class InjectedBox {
    var value = 0
}

func injectedRace(_ box: InjectedBox) {
    Task.detached { box.value += 1 }                  // S1: sending a task-isolated non-Sendable value
}

@MainActor final class InjectedMainState {
    var count = 0
}

func injectedUninitialized() -> Int {
    let x: Int
    return x                                           // S2: constant used before initialization
}
EOF
"$SW" -emit-sil -wmo -o /dev/null -swift-version 6 -I "$M" -Xfrontend -import-module -Xfrontend AppleFoundation \
    -Xfrontend -import-module -Xfrontend CoreGraphics -module-name Longroad -D DEBUG -D LONGROAD_APP "$T"/*.swift 2>&1 \
    | grep -E 'zz_injected.swift:[0-9]+:[0-9]+: error' | sort -u
