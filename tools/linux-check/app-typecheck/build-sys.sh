#!/bin/bash
# Step 2: system framework stubs (os, Security, CryptoKit, CommonCrypto, Metal, QuartzCore, UIKit, AuthenticationServices,
# HealthKit, SwiftData, SQLite3)
# and the Mac-only lower packages from real sources (Storage, WhoopClient, HealthKitSource, Ingestion) with bodies skipped
# (their bodies are type-checked by build-tests.sh; here only their API matters). The packages are emitted for testing, so that
# their test targets' `@testable import`s type-check in build-tests.sh.
set -euo pipefail
HERE=$(cd "$(dirname "$0")" && pwd)
source "$HERE/env.sh"
M=$OUT/mods
S=$HERE/stubs
G=$OUT/gen
mkdir -p "$M" "$G"
emit() {
    local name=$1; shift
    echo "-- $name"
    "$SW" -parse-as-library -swift-version "${MODE:-6}" -I "$M" -emit-module -module-name "$name" \
        -Xfrontend -experimental-skip-all-function-bodies \
        -emit-module-path "$M/$name.swiftmodule" "$@" 2>&1 | grep -E '^/.*error:' | sort -u | head -40 || true
    test -f "$M/$name.swiftmodule"
}
src() { find "$WT/Sources/$1" -name '*.swift' | sort; }
# Split the combined stub file into one file per module.
python3 - "$S/AuthSecCrypto.swift" "$G" <<'PY'
import sys, re
text = open(sys.argv[1]).read()
parts = re.split(r"^// MODULE: (\w+)\n", text, flags=re.M)
for i in range(1, len(parts), 2):
    open(f"{sys.argv[2]}/{parts[i]}.swift", "w").write(parts[i + 1])
PY
MODE=5 emit os "$S/os.swift"
MODE=5 emit Security "$G/Security.swift"
MODE=5 emit CryptoKit "$G/CryptoKit.swift"
MODE=5 emit CommonCrypto "$G/CommonCrypto.swift"
MODE=5 emit AppleFoundation "$S/ui/AppleFoundation.swift"
MODE=5 emit CoreGraphics "$S/ui/CoreGraphics.swift"
# Metal and QuartzCore (3 November 2026, the figure's Metal path); UIKit re-exports QuartzCore.
MODE=5 emit Metal "$S/Metal.swift"
MODE=5 emit QuartzCore "$S/QuartzCore.swift"
MODE=5 emit UIKit "$S/UIKit.swift"
MODE=5 emit AuthenticationServices "$G/AuthenticationServices.swift"
MODE=5 emit HealthKit "$S/HealthKit.swift"
MODE=5 emit SwiftData "$S/SwiftData.swift"
MODE=5 emit SQLite3 "$S/SQLite3.swift"
rm -rf "$G/Storage"; mkdir -p "$G/Storage"
for f in $(src Storage); do python3 "$HERE/prep-storage.py" "$f" "$G/Storage/$(basename "$f")"; done
emit Storage -enable-testing "$G"/Storage/*.swift
emit WhoopClient -enable-testing $(src WhoopClient) "$S/LinuxNetworking.swift"
emit HealthKitSource -enable-testing $(src HealthKitSource)
emit Ingestion -enable-testing $(src Ingestion) "$S/BundleModule.swift" "$S/LinuxNetworking.swift"
echo "system stubs and lower packages ok"
