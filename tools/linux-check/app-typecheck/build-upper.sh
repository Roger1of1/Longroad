#!/bin/bash
# Step 3: AppCore and AppPresentation from real sources with full body type-checking (both changed in the Field Notebook work),
# emitted for testing (their test targets' `@testable import`s, build-tests.sh).
# Usage: build-upper.sh [AppCore|AppPresentation|all]   (default all)
set -uo pipefail
HERE=$(cd "$(dirname "$0")" && pwd)
source "$HERE/env.sh"
M=$OUT/mods
S=$HERE/stubs
LOG=$OUT/logs
mkdir -p "$LOG"
src() { find "$WT/Sources/$1" -name '*.swift' | sort; }
emit_full() {
    local name=$1; shift
    echo "-- $name (full type-check)"
    # shellcheck disable=SC2086 # $TIMING is two flag pairs (env.sh)
    "$SW" -parse-as-library -swift-version 6 -I "$M" -emit-module -module-name "$name" -enable-testing $TIMING \
        -emit-module-path "$M/$name.swiftmodule" "$@" > "$LOG/$name.log" 2>&1
    local rc=$?
    grep -E '^(/|<unknown>).*(error|warning):' "$LOG/$name.log" | sort -u | awk 'NR <= 60'
    # swiftc exits 0 with warnings; the bar is zero.
    [ "$rc" = 0 ] && ! grep -qE '^(/|<unknown>).*warning:' "$LOG/$name.log"
}
what=${1:-all}
status=0
if [ "$what" = all ] || [ "$what" = AppCore ]; then
    emit_full AppCore $(src AppCore) "$S/CFTypeID.swift" || status=1
fi
if [ "$what" = all ] || [ "$what" = AppPresentation ]; then
    emit_full AppPresentation $(src AppPresentation) || status=1
fi
exit $status
