#!/bin/bash
# 云端 Linux 自查：把当前工作区的 Sources / Tests / App / docs 同步进一个只含纯逻辑包与回放实验室的工作树（Package.swift.linux，
# Ingestion 只收 import 纯的文件，加 shims/ 的两个替身），编译并跑测试。
# 用法：tools/linux-check/run.sh [swift test 的参数，如 --filter InsightsTests]；先跑过 setup-swift.sh。
# 已知的平台差异（macOS 上是绿的，不是回归）：按位指纹一类（名字里带「指纹」「逐位」，Linux 与 macOS 的数学库末位不同，阻断 B3）
# （「档案编码：WHOOP 与 2.13.0 的合成编码逐字节相同」2026-10-02 起比较前先排键，不再是平台差异）。其余失败都当真的看。
set -euo pipefail
ROOT=$(git -C "$(dirname "$0")" rev-parse --show-toplevel)
CHECK=${LINUX_CHECK_DIR:-/tmp/longroad-linux-check}
export PATH=/opt/swift-root/usr/bin:$PATH
if [ ! -d "$CHECK" ]; then
    git -C "$ROOT" worktree add --detach "$CHECK" HEAD -q
fi
for d in Sources Tests App Widget Shared UITests tools docs; do rsync -a --delete "$ROOT/$d/" "$CHECK/$d/"; done
cp "$ROOT/tools/linux-check/Package.swift.linux" "$CHECK/Package.swift"
# 源码守门要读工程声明（ThirdPartyDependencyGuardTests）；真的 Package.swift 只在 Mac 上读（这里是 Linux 清单）。
cp "$ROOT/project.yml" "$CHECK/project.yml"
cp "$ROOT"/tools/linux-check/shims/*.swift "$CHECK/Sources/Ingestion/"
# HealthKitSource 的 os 替身（Package.swift.linux 的 `os` target）。
mkdir -p "$CHECK/Sources/os"
cp "$ROOT/tools/linux-check/os-shim/os.swift" "$CHECK/Sources/os/"
cd "$CHECK"
# 清单按目录现挑文件（Package.swift.linux），SwiftPM 的清单缓存只认清单本身的内容：新加的纯文件或测试不会被编进去
#（只报 unhandled 警告）。所以每次都重新求值清单。
if ! swift build --build-tests --manifest-cache none > build.log 2>&1; then
    grep -E "error:" build.log | sort -u | head -40
    exit 1
fi
swift test --no-parallel --skip-build --manifest-cache none "$@" > test.log 2>&1 || true
grep -E "^✘ Test .* failed after" test.log | sed -E 's/ failed after.*//' | sort -u || true
tail -1 test.log
