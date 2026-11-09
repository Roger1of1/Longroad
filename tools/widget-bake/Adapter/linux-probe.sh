#!/usr/bin/env bash
# Builds and tests the widget bake's adapter against the repository's real SceneEngine and VitalsCore sources in a throwaway
# package (Linux or macOS), as examples/widget-animation-mvp/Adapter/linux-probe.sh does for the 22 October sketch. Nothing in
# the repository's Package.swift changes.
#
#   tools/widget-bake/Adapter/linux-probe.sh [probe-dir]
#
# The tests read the bake's manifest (WIDGET_BAKE_MANIFEST; default: the one installed in
# examples/widget-animation-mvp/Banks/widget-bake-manifest.json) and check that every catalog scene selects its own bank.
# Without a probe-dir it builds in a fresh temporary directory. An explicit probe-dir must be new, empty or left by an earlier
# run; anything else, such as the repository or another package, is refused. Every run starts clean and fails on any compiler
# warning. Uses /opt/swift-root/usr/bin when present (tools/linux-check/setup-swift.sh installs it there).
set -euo pipefail
here="$(cd "$(dirname "$0")" && pwd)"
repo="$(cd "$here/../../.." && pwd)"
probe="${1:-$(mktemp -d "${TMPDIR:-/tmp}/widget-bake-adapter-probe.XXXXXX")}"
[ -d /opt/swift-root/usr/bin ] && export PATH=/opt/swift-root/usr/bin:$PATH
export WIDGET_BAKE_MANIFEST="${WIDGET_BAKE_MANIFEST:-$repo/examples/widget-animation-mvp/Banks/widget-bake-manifest.json}"

mkdir -p "$probe"
probe="$(cd "$probe" && pwd)"
case "$repo/" in
  "${probe%/}/"*) echo "linux-probe: refusing $probe: it is or contains the repository" >&2; exit 2 ;;
esac
if [ -n "$(ls -A "$probe")" ] && ! grep -qs '"WidgetBakeAdapterProbe"' "$probe/Package.swift"; then
  echo "linux-probe: refusing $probe: not empty and not an earlier probe directory" >&2
  exit 2
fi
cat > "$probe/Package.swift" <<'MANIFEST'
// swift-tools-version: 6.2
import PackageDescription
let package = Package(
    name: "WidgetBakeAdapterProbe",
    platforms: [.macOS(.v15), .iOS(.v26)],
    targets: [
        .target(name: "VitalsCore", resources: [.process("Resources")]),
        .target(name: "SceneEngine", dependencies: ["VitalsCore"]),
        .target(name: "WidgetBakeAdapter", dependencies: ["SceneEngine"]),
        .testTarget(name: "WidgetBakeAdapterTests", dependencies: ["WidgetBakeAdapter", "SceneEngine"]),
    ]
)
MANIFEST
rm -rf "$probe/Sources" "$probe/Tests" "$probe/.build"
mkdir -p "$probe/Sources/WidgetBakeAdapter" "$probe/Tests/WidgetBakeAdapterTests"
cp -R "$repo/Sources/VitalsCore" "$probe/Sources/VitalsCore"
cp -R "$repo/Sources/SceneEngine" "$probe/Sources/SceneEngine"
cp "$here/WidgetBakeAdapter.swift" "$probe/Sources/WidgetBakeAdapter/"
cp "$here/WidgetBakeAdapterTests.swift" "$probe/Tests/WidgetBakeAdapterTests/"
[ -f "$WIDGET_BAKE_MANIFEST" ] || echo "linux-probe: no manifest at $WIDGET_BAKE_MANIFEST: the manifest test is skipped" >&2
cd "$probe"
log="$probe/swift-test.log"
if ! swift test -j 2 >"$log" 2>&1; then
  grep -E "error:|✘|failed" "$log" | head -40 || tail -40 "$log"
  exit 1
fi
grep -E "Test run with|passed after" "$log" | tail -3
if grep -n 'warning:' "$log"; then
  echo "linux-probe: compiler warnings found (full log: $log)" >&2
  exit 1
fi
echo "linux-probe: zero warnings (full log: $log)"
