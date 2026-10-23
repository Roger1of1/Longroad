#!/usr/bin/env bash
# Builds and tests the adapter sketch against the repository's real SceneEngine and VitalsCore sources
# in a throwaway package (Linux or macOS). Nothing in the repository's Package.swift changes.
#
#   examples/widget-animation-mvp/Adapter/linux-probe.sh [probe-dir]
#
# Without a probe-dir it builds in a fresh temporary directory. An explicit probe-dir must be new, empty
# or left by an earlier run (its Package.swift names WidgetAnimationAdapterProbe); anything else, such as
# the repository or another package, is refused because its Sources/, Tests/, .build and Package.swift
# are replaced. Every run starts clean (sources, tests and build cache), prints the tail of the log, and
# fails on any compiler warning.
# Uses /opt/swift-root/usr/bin when present (tools/linux-check/setup-swift.sh installs it there).
set -euo pipefail
here="$(cd "$(dirname "$0")" && pwd)"
repo="$(cd "$here/../../.." && pwd)"
probe="${1:-$(mktemp -d "${TMPDIR:-/tmp}/widget-animation-adapter-probe.XXXXXX")}"
[ -d /opt/swift-root/usr/bin ] && export PATH=/opt/swift-root/usr/bin:$PATH

mkdir -p "$probe"
probe="$(cd "$probe" && pwd)"
case "$repo/" in
  "${probe%/}/"*) echo "linux-probe: refusing $probe: it is or contains the repository" >&2; exit 2 ;;
esac
if [ -n "$(ls -A "$probe")" ] && ! grep -qs '"WidgetAnimationAdapterProbe"' "$probe/Package.swift"; then
  echo "linux-probe: refusing $probe: not empty and not an earlier probe directory" >&2
  exit 2
fi
# The manifest goes first, so a run that fails partway still leaves the marker for the next run.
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
rm -rf "$probe/Sources" "$probe/Tests" "$probe/.build"
mkdir -p "$probe/Sources" "$probe/Tests/WidgetAnimationAdapterTests"
cp -R "$repo/Sources/VitalsCore" "$probe/Sources/VitalsCore"
cp -R "$repo/Sources/SceneEngine" "$probe/Sources/SceneEngine"
mkdir -p "$probe/Sources/WidgetAnimationAdapter"
cp "$here/WidgetAnimationAdapter.swift" "$probe/Sources/WidgetAnimationAdapter/"
cp "$here/WidgetAnimationAdapterTests.swift" "$probe/Tests/WidgetAnimationAdapterTests/"
cd "$probe"
log="$probe/swift-test.log"
if ! WIDGET_ANIMATION_CATALOG="$here/../Evidence/slope-banks/scene-catalog.json" swift test -j 2 >"$log" 2>&1; then
  cat "$log"
  exit 1
fi
tail -25 "$log"
if grep -n 'warning:' "$log"; then
  echo "linux-probe: compiler warnings found (full log: $log)" >&2
  exit 1
fi
echo "linux-probe: zero warnings (full log: $log)"
