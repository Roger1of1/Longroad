# Shared settings, sourced by every step. Override any of them in the environment.
#   WT      the checkout to check (default: the repository this harness lives in)
#   OUT     where modules, prepared sources and logs go (default: <repository>/.build/app-typecheck, git-ignored)
#   SWIFTC  the Linux swiftc (default: the toolchain tools/linux-check/setup-swift.sh installs)
#   TIMING  the frontend's timing warnings on every type-check with full bodies (12 November 2026; default: the limits
#           tools/linux-check/typecheck-time.py holds). run-all.sh lists the offenders from every log at the end and fails
#           on any. Lower limits list the slowest type-checks, for measuring the limits again:
#           TIMING="-Xfrontend -warn-long-expression-type-checking=300 -Xfrontend -warn-long-function-bodies=1000"
ROOT=$(cd "$HERE/../../.." && pwd)
export WT=${WT:-$ROOT}
export OUT=${OUT:-$ROOT/.build/app-typecheck}
SW=${SWIFTC:-/opt/swift-root/usr/bin/swiftc}
TIMING=${TIMING:-$(python3 -I "$ROOT/tools/linux-check/typecheck-time.py" flags)}
mkdir -p "$OUT"
