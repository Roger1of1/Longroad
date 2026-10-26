# Shared settings, sourced by every step. Override any of them in the environment.
#   WT      the checkout to check (default: the repository this harness lives in)
#   OUT     where modules, prepared sources and logs go (default: <repository>/.build/app-typecheck, git-ignored)
#   SWIFTC  the Linux swiftc (default: the toolchain tools/linux-check/setup-swift.sh installs)
ROOT=$(cd "$HERE/../../.." && pwd)
export WT=${WT:-$ROOT}
export OUT=${OUT:-$ROOT/.build/app-typecheck}
SW=${SWIFTC:-/opt/swift-root/usr/bin/swiftc}
mkdir -p "$OUT"
