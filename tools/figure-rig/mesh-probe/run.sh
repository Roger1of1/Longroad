#!/bin/bash
# The figure's parts as fixed GPU-style meshes (FigureRig's FigureMesh) against today's strips, measured off the Mac (a probe for
# docs/research/2026-11-01-gpu-mesh-and-pacing-plan.md and its phase P1, docs/research/2026-11-02-mesh-p1.md; nothing here
# ships). It builds a scratch SwiftPM package outside the repository (FIGURE_PROBE_DIR, default $TMPDIR/longroad-mesh-probe)
# whose FigureRig target is the repository's own files, linked one by one, plus MeshProbe.swift, so the probe can read
# FigureRig's internal types; then runs it (optimized):
#
#   tools/figure-rig/mesh-probe/run.sh counts     # vertices and triangles per mesh variant; strips if the tiles were fixed
#   tools/figure-rig/mesh-probe/run.sh time       # CPU a frame and a second at 30 and 60 fps: strips against the mesh
#   tools/figure-rig/mesh-probe/run.sh accuracy   # error against the continuous bend, and its jump between frames
#   tools/figure-rig/mesh-probe/run.sh flips      # triangles that flip, and whether the continuous bend folds there too
#   tools/figure-rig/mesh-probe/run.sh seams      # neighbouring parts at their joints: mesh and strips against the bend
#   tools/figure-rig/mesh-probe/run.sh golden [OUT.json]   # writes tools/figure-rig/fixtures/mesh-poses.json (MeshGoldenTests)
#   tools/figure-rig/mesh-probe/run.sh golden pick         # how the golden frames were chosen
#   tools/figure-rig/mesh-probe/run.sh export OUT.json walk|CLIP [--rate HZ] [--from S] [--seconds S]
#                                                 # each frame's strips and mesh, for render_mesh_pair.py
#   tools/figure-rig/mesh-probe/run.sh            # counts, time and accuracy (about a minute on 4 cores after the build)
set -euo pipefail
# The toolchain tools/linux-check/setup-swift.sh installs (a fresh shell does not have it on PATH).
export PATH=/opt/swift-root/usr/bin:$PATH
ROOT=$(cd "$(dirname "$0")/../../.." && pwd)
WORK=${FIGURE_PROBE_DIR:-${TMPDIR:-/tmp}/longroad-mesh-probe}
mkdir -p "$WORK/Sources/FigureRig" "$WORK/Sources/Probe"
find "$WORK/Sources/FigureRig" -maxdepth 1 -name '*.swift' -type l -delete
for file in "$ROOT"/Sources/FigureRig/*.swift; do
    ln -sf "$file" "$WORK/Sources/FigureRig/$(basename "$file")"
done
ln -sfn "$ROOT/Sources/FigureRig/Resources" "$WORK/Sources/FigureRig/Resources"
ln -sf "$ROOT/tools/figure-rig/mesh-probe/MeshProbe.swift" "$WORK/Sources/FigureRig/MeshProbe.swift"
cat > "$WORK/Sources/Probe/main.swift" <<'MAIN'
import FigureRig

MeshProbe.run(Array(CommandLine.arguments.dropFirst()))
MAIN
cat > "$WORK/Package.swift" <<'MANIFEST'
// swift-tools-version: 6.2
import PackageDescription

// Written by tools/figure-rig/mesh-probe/run.sh: FigureRig (the repository's files) with MeshProbe.swift, and a runner.
let package = Package(
    name: "MeshProbe",
    platforms: [.macOS(.v15)],
    targets: [
        .target(name: "FigureRig", resources: [.process("Resources")]),
        .executableTarget(name: "Probe", dependencies: ["FigureRig"]),
    ]
)
MANIFEST
cd "$WORK"
if ! swift build -c release --product Probe > build.log 2>&1; then
    { grep -E "error:" build.log || tail -20 build.log; } | sort -u | awk 'NR <= 40'
    echo "mesh-probe: the build failed (log: $WORK/build.log)" >&2
    exit 1
fi
if grep -E "^/.*warning:" build.log | grep -E "/Sources/FigureRig/" | sort -u | grep .; then
    echo "mesh-probe: warnings in the probed sources"
    exit 1
fi
cd "$ROOT"
exec "$WORK/.build/release/Probe" "$@"
