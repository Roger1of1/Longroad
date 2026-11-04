#!/bin/bash
# Builds the widget bake's pose export (main.swift beside this script) in a scratch SwiftPM package outside the repository
# (WIDGET_BAKE_PROBE_DIR, default $TMPDIR/longroad-widget-bake-probe) with the repository's own sources linked in, then runs it:
#
#   tools/widget-bake/probe/probe.sh export JOBS.json OUT_DIR
#
# The sources are the ones tools/figure-rig/app-probe/run.sh links: VitalsCore, SceneEngine, FigureRig and SceneRendering's
# pure figure files. Their list is read from app-probe/run.sh, so a file added there is linked here too; the bundled clips
# (Sources/FigureRig/Resources, Sources/SceneRendering/Resources/figure-clip-*.json) are whatever the branch holds. Fails on a
# compiler warning in the probed sources. Needs the Swift toolchain tools/linux-check/setup-swift.sh installs (or Xcode's).
set -euo pipefail
export PATH=/opt/swift-root/usr/bin:$PATH
HERE=$(cd "$(dirname "$0")" && pwd)
ROOT=$(cd "$HERE/../../.." && pwd)
WORK=${WIDGET_BAKE_PROBE_DIR:-${TMPDIR:-/tmp}/longroad-widget-bake-probe}
case "$WORK" in
    "$ROOT"|"$ROOT"/*) echo "widget-bake probe: WIDGET_BAKE_PROBE_DIR must be outside the repository" >&2; exit 2 ;;
esac
# app-probe's list of SceneRendering files (the words between "for file in" and "; do").
FILES=$(sed -n '/^for file in/,/; do/p' "$ROOT/tools/figure-rig/app-probe/run.sh" | tr '\\\n' '  ' \
    | sed -E 's/.*for file in (.*); do.*/\1/')
if [ -z "$FILES" ] || ! echo "$FILES" | grep -qw RigPoseSource; then
    echo "widget-bake probe: cannot read the source list from tools/figure-rig/app-probe/run.sh" >&2
    exit 2
fi
mkdir -p "$WORK/Sources/Probe/Resources"
for target in VitalsCore SceneEngine FigureRig; do
    ln -sfn "$ROOT/Sources/$target" "$WORK/Sources/$target"
done
find "$WORK/Sources/Probe" -maxdepth 1 -name '*.swift' -type l -delete
for file in $FILES; do
    ln -sf "$ROOT/Sources/SceneRendering/$file.swift" "$WORK/Sources/Probe/$file.swift"
done
find "$WORK/Sources/Probe/Resources" -type l -delete
for clip in "$ROOT"/Sources/SceneRendering/Resources/figure-clip-*.json; do
    ln -sf "$clip" "$WORK/Sources/Probe/Resources/$(basename "$clip")"
done
ln -sf "$HERE/main.swift" "$WORK/Sources/Probe/main.swift"
cat > "$WORK/Package.swift" <<'MANIFEST'
// swift-tools-version: 6.2
import PackageDescription

// Written by tools/widget-bake/probe/probe.sh: the app's pure figure code beside the packages it imports.
let package = Package(
    name: "WidgetBakeProbe",
    platforms: [.macOS(.v15)],
    targets: [
        .target(name: "VitalsCore", resources: [.process("Resources")]),
        .target(name: "SceneEngine", dependencies: ["VitalsCore"]),
        .target(name: "FigureRig", resources: [.process("Resources")]),
        .executableTarget(name: "Probe", dependencies: ["VitalsCore", "SceneEngine", "FigureRig"], resources: [.process("Resources")]),
    ]
)
MANIFEST
cd "$WORK"
if ! swift build -c release --product Probe > build.log 2>&1; then
    { grep -E "error:" build.log || tail -20 build.log; } | sort -u | awk 'NR <= 40'
    echo "widget-bake probe: the build failed (log: $WORK/build.log)" >&2
    exit 1
fi
if grep -E "^/.*warning:" build.log | grep -E "/Sources/(Probe|FigureRig|SceneRendering)/" | sort -u | grep .; then
    echo "widget-bake probe: warnings in the probed sources (log: $WORK/build.log)" >&2
    exit 1
fi
cd "$ROOT"
exec "$WORK/.build/release/Probe" "$@"
