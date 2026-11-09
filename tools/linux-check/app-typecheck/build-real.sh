#!/bin/bash
# Step 1: emit .swiftmodule files for the Linux-capable pure packages from the worktree's real sources.
# Bodies are skipped (they are type-checked and tested by tools/linux-check/run.sh); only the API matters here. Emitted for
# testing (`-enable-testing`), so that the Mac-only test targets' `@testable import`s type-check in build-tests.sh.
# Usage: build-real.sh [worktree root]
set -euo pipefail
HERE=$(cd "$(dirname "$0")" && pwd)
source "$HERE/env.sh"
WT=${1:-$WT}
M=$OUT/mods
mkdir -p "$M"
emit() {
    local name=$1; shift
    echo "-- $name"
    "$SW" -parse-as-library -swift-version 6 -I "$M" -emit-module -module-name "$name" -enable-testing \
        -Xfrontend -experimental-skip-all-function-bodies \
        -emit-module-path "$M/$name.swiftmodule" "$@" 2>&1 | grep -E 'error' | head -20 || true
    test -f "$M/$name.swiftmodule"
}
src() { find "$WT/Sources/$1" -name '*.swift' | sort; }
BM=$HERE/stubs/BundleModule.swift
emit VitalsCore $(src VitalsCore) "$BM"
emit ModelEngine $(src ModelEngine)
emit AgeEngine $(src AgeEngine) "$BM"
emit SceneEngine $(src SceneEngine)
emit Insights $(src Insights)
emit FocusSession $(src FocusSession)
emit Experiment $(src Experiment)
emit ActionEngine $(src ActionEngine)
# The figure's pose types and skeleton (28 October 2026): SceneRendering draws its `FigurePose`.
emit FigureRig $(src FigureRig)
echo "real pure modules ok"
