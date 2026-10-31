#!/bin/bash
# The app's pure figure code (SceneRendering's FigurePartArt, FigurePlacement, FigurePoseSource and RigPoseSource, which import
# only Foundation, Synchronization, SceneEngine and FigureRig) built off the Mac, in a scratch SwiftPM package outside the
# repository (FIGURE_PROBE_DIR, default $TMPDIR/longroad-figure-probe) with the repository's own files linked in, then
# main.swift run on it (optimized):
#
#   tools/figure-rig/app-probe/run.sh check                     # the adapter's mapping and caches, the placement maths
#   tools/figure-rig/app-probe/run.sh measure                   # strips per pose and the time a pose takes, per tolerance
#   tools/figure-rig/app-probe/run.sh export OUT.json [frames]  # the app's walk at 30 fps and its stills, for
#                                                               # tools/watercolor-art/render_figure_walk.py
#   tools/figure-rig/app-probe/run.sh clips [--adaptive]        # each bundled clip as the DEBUG preview plays it: strips per
#                                                               # pose and a frame's time, per tolerance or with the budget
#   tools/figure-rig/app-probe/run.sh export-actions OUT.json CLIP|director|triggers SECONDS [FREEZE_AT]
#                                                               # the pose source playing actions, for render_figure_walk.py
#
# SceneRendering itself builds only on macOS; its tests (SceneRenderingTests) hold the same checks for the Mac round.
set -euo pipefail
ROOT=$(cd "$(dirname "$0")/../../.." && pwd)
WORK=${FIGURE_PROBE_DIR:-${TMPDIR:-/tmp}/longroad-figure-probe}
mkdir -p "$WORK/Sources/Probe"
for target in VitalsCore SceneEngine FigureRig; do
    ln -sfn "$ROOT/Sources/$target" "$WORK/Sources/$target"
done
for file in FigurePartArt FigurePlacement FigurePoseSource RigPoseSource; do
    ln -sf "$ROOT/Sources/SceneRendering/$file.swift" "$WORK/Sources/Probe/$file.swift"
done
ln -sf "$ROOT/tools/figure-rig/app-probe/main.swift" "$WORK/Sources/Probe/main.swift"
cat > "$WORK/Package.swift" <<'MANIFEST'
// swift-tools-version: 6.2
import PackageDescription

// Written by tools/figure-rig/app-probe/run.sh: the app's pure figure code beside the packages it imports.
let package = Package(
    name: "FigureProbe",
    platforms: [.macOS(.v15)],
    targets: [
        .target(name: "VitalsCore", resources: [.process("Resources")]),
        .target(name: "SceneEngine", dependencies: ["VitalsCore"]),
        .target(name: "FigureRig", resources: [.process("Resources")]),
        .executableTarget(name: "Probe", dependencies: ["SceneEngine", "FigureRig"]),
    ]
)
MANIFEST
cd "$WORK"
if ! swift build -c release --product Probe > build.log 2>&1; then
    grep -E "error:" build.log | sort -u | head -40
    exit 1
fi
if grep -E "^/.*warning:" build.log | grep -E "/Sources/(Probe|FigureRig|SceneRendering)/" | sort -u | grep .; then
    echo "app-probe: warnings in the probed sources"
    exit 1
fi
cd "$ROOT"
exec "$WORK/.build/release/Probe" "$@"
