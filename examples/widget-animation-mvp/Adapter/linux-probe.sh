#!/usr/bin/env bash
# Builds and tests the adapter sketch against the repository's real SceneEngine and VitalsCore sources
# in a throwaway package (Linux or macOS). Nothing in the repository's Package.swift changes.
#
#   examples/widget-animation-mvp/Adapter/linux-probe.sh [probe-dir]
#
# Uses /opt/swift-root/usr/bin when present (tools/linux-check/setup-swift.sh installs it there).
set -euo pipefail
here="$(cd "$(dirname "$0")" && pwd)"
repo="$(cd "$here/../../.." && pwd)"
probe="${1:-${TMPDIR:-/tmp}/widget-animation-adapter-probe}"
[ -d /opt/swift-root/usr/bin ] && export PATH=/opt/swift-root/usr/bin:$PATH

mkdir -p "$probe/Sources" "$probe/Tests/WidgetAnimationAdapterTests"
rm -rf "$probe/Sources/VitalsCore" "$probe/Sources/SceneEngine" "$probe/Sources/WidgetAnimationAdapter"
cp -R "$repo/Sources/VitalsCore" "$probe/Sources/VitalsCore"
cp -R "$repo/Sources/SceneEngine" "$probe/Sources/SceneEngine"
mkdir -p "$probe/Sources/WidgetAnimationAdapter"
cp "$here/WidgetAnimationAdapter.swift" "$probe/Sources/WidgetAnimationAdapter/"
cp "$here/WidgetAnimationAdapterTests.swift" "$probe/Tests/WidgetAnimationAdapterTests/"
cat > "$probe/Package.swift" <<'MANIFEST'
// swift-tools-version: 6.2
import PackageDescription
let package = Package(
    name: "WidgetAnimationAdapterProbe",
    platforms: [.macOS(.v15), .iOS(.v26)],
    targets: [
        .target(name: "VitalsCore", resources: [.process("Resources")]),
        .target(name: "SceneEngine", dependencies: ["VitalsCore"]),
        .target(name: "WidgetAnimationAdapter", dependencies: ["SceneEngine"]),
        .testTarget(name: "WidgetAnimationAdapterTests", dependencies: ["WidgetAnimationAdapter", "SceneEngine"]),
    ]
)
MANIFEST
cd "$probe"
WIDGET_ANIMATION_CATALOG="$here/../Evidence/slope-banks/scene-catalog.json" swift test -j 2 2>&1 | tail -25
