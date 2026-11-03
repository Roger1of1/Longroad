#!/bin/bash
# Builds loop_probe.swift against the repository's FigureRig in a scratch SwiftPM package outside the repository
# (LOOP_PROBE_DIR, default $TMPDIR/longroad-loop-probe), as tools/figure-rig/app-probe/run.sh does, then runs it:
#
#   run_loop_probe.sh loop OUT.json SECONDS [SLOPE] [TOLERANCE]   the walk in loop mode (WalkParameters.loopSeconds)
#   run_loop_probe.sh home OUT.json [SLOPE] [TOLERANCE]           the walk as Home plays it (1.08 s cycle)
#
# Needs the Swift toolchain tools/linux-check/setup-swift.sh installs (or Xcode's on a Mac). Research tool; nothing in the app
# uses it.
set -euo pipefail
export PATH=/opt/swift-root/usr/bin:$PATH
HERE=$(cd "$(dirname "$0")" && pwd)
ROOT=$(cd "$HERE/../../../.." && pwd)
WORK=${LOOP_PROBE_DIR:-${TMPDIR:-/tmp}/longroad-loop-probe}
case "$WORK" in
    "$ROOT"|"$ROOT"/*) echo "run_loop_probe: LOOP_PROBE_DIR must be outside the repository" >&2; exit 2 ;;
esac
mkdir -p "$WORK/Sources/LoopProbe"
ln -sfn "$ROOT/Sources/FigureRig" "$WORK/Sources/FigureRig"
ln -sf "$HERE/loop_probe.swift" "$WORK/Sources/LoopProbe/main.swift"
cat > "$WORK/Package.swift" <<'MANIFEST'
// swift-tools-version: 6.2
import PackageDescription

// Written by examples/widget-animation-mvp/Tools/watercolor/run_loop_probe.sh.
let package = Package(
    name: "LoopProbe",
    platforms: [.macOS(.v15)],
    targets: [
        .target(name: "FigureRig", resources: [.process("Resources")]),
        .executableTarget(name: "LoopProbe", dependencies: ["FigureRig"]),
    ]
)
MANIFEST
cd "$WORK"
if ! swift build -c release --product LoopProbe > build.log 2>&1; then
    { grep -E "error:" build.log || tail -20 build.log; } | sort -u | head -40
    echo "run_loop_probe: the build failed (log: $WORK/build.log)" >&2
    exit 1
fi
cd - > /dev/null
exec "$WORK/.build/release/LoopProbe" "$@"
