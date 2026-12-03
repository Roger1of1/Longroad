#!/usr/bin/env bash
# The Metal compiler before a Mac script builds the app (3 December 2026). The scene Home's drawn figure is bent to the slope it
# stands on by a Metal function in the app target (App/Home/Scene/StandOnSlope.metal), which Xcode compiles into the app's
# default.metallib in Debug, Internal and Beta. Since Xcode 26 the Metal compiler is a component of its own ("Metal Toolchain",
# downloaded once: Xcode, Settings, Components), and a build without it stops with "cannot execute tool 'metal' due to missing
# Metal Toolchain". So the scripts that build the app call this first, after their disk check: tools/mac-close-out.sh,
# tools/testflight-upload.sh and tools/widget-sim-check.sh.
#
# Usage: tools/mac-metal-toolchain.sh <calling script>
#   The compiler runs: prints one line and exits 0.
#   It does not: downloads the component once (`xcodebuild -downloadComponent MetalToolchain`, several hundred MB), looks
#   again, and exits 0 when that worked; otherwise says what to do and exits 1, before anything is built.
# LONGROAD_XCRUN and LONGROAD_XCODEBUILD name stand-ins for the tests. Written for the bash 3.2 macOS ships.
set -u

WHO=${1:?usage: tools/mac-metal-toolchain.sh <calling script>}
XCRUN=${LONGROAD_XCRUN:-xcrun}
XCODEBUILD=${LONGROAD_XCODEBUILD:-xcodebuild}

version() {
  "${XCRUN}" metal --version 2>/dev/null | head -1
}

if "${XCRUN}" metal --version >/dev/null 2>&1; then
  echo "== ${WHO}: the Metal compiler is installed ($(version))"
  exit 0
fi
echo "== ${WHO}: Xcode has no Metal compiler (its Metal Toolchain component); downloading it once"
if "${XCODEBUILD}" -downloadComponent MetalToolchain && "${XCRUN}" metal --version >/dev/null 2>&1; then
  echo "   the Metal compiler is installed ($(version))"
  exit 0
fi
{
  echo "${WHO}: the Metal compiler is still missing, so the app (App/Home/Scene/StandOnSlope.metal) cannot be built; nothing was built."
  echo "  Xcode 缺 Metal 工具链（Metal Toolchain）：打开 Xcode → Settings → Components，点 Metal Toolchain 旁边的 Get，装好后再跑一次。"
  echo "  Or in Terminal: xcodebuild -downloadComponent MetalToolchain"
} >&2
exit 1
