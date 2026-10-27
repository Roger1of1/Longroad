#!/usr/bin/env bash
# 发布构建里没有 UI 测试工装（阶段 6 Task 3，裁定 R-P6-17；地基闸与收口闸各跑一次）。
#
# DEBUG 专用组合（`App/Debug/UITest/`）若泄进 Release，权益（脚本化购买）与数据隔离（临时库、内存凭据）就全部失效。这里建一次
# Release（通用 iOS 模拟器，不签名），在 .app 包里的全部文件（主 app、widget 扩展）按字节找这几个名字，找到任何一个即失败：
#   DVUITest               —— `UITestScenario.current` 读启动参数的字面量（Release 分支恒为 nil，不该编进来）
#   UITestComposition      —— DEBUG 组合所在的文件 / 名字
#   ScriptedPurchaseStore  —— 脚本化购买（类型名会以符号或元数据的形式出现）
#   UITestReadouts         —— 首页场景的样例数据来源（Field Notebook，D-UI-10 第 22 条：报告、序列、周更、记分卡、快照、步数）
#   DVPublicBuild          —— the DEBUG-only launch argument that forces the public behaviour (`BuildVariant.forcesPublicBuild`);
#                             Release (the public App Store build) is public by compilation, not by a switch
#   DVFreeBuild            —— the DEBUG-only launch argument that forces the purchase-free behaviour (`BuildVariant.forcesFreeBuild`);
#                             the Beta and Internal builds are purchase-free by compilation (`LONGROAD_FREE`), not by a switch
#
# 用法：tools/check-release-harness.sh            （产物放临时目录，跑完删掉）
#       DERIVED_DATA=<目录> tools/check-release-harness.sh   （复用已有的派生目录）
set -euo pipefail

cd "$(dirname "$0")/.."

NEEDLES=(DVUITest UITestComposition ScriptedPurchaseStore UITestReadouts DVPublicBuild DVFreeBuild)
CLEANUP=""
if [[ -z "${DERIVED_DATA:-}" ]]; then
    DERIVED_DATA="$(mktemp -d)"
    CLEANUP="$DERIVED_DATA"
fi
trap 'if [[ -n "$CLEANUP" ]]; then rm -rf "$CLEANUP"; fi' EXIT

tools/generate-project.sh
echo "Release 构建（通用 iOS 模拟器，不签名）……"
xcodebuild -project Longroad.xcodeproj -scheme Longroad -configuration Release \
    -destination 'generic/platform=iOS Simulator' -derivedDataPath "$DERIVED_DATA" \
    CODE_SIGNING_ALLOWED=NO build -quiet

APP="$DERIVED_DATA/Build/Products/Release-iphonesimulator/Longroad.app"
if [[ ! -d "$APP" ]]; then
    echo "没找到 Release 产物：$APP" >&2
    exit 1
fi

FAILED=0
for needle in "${NEEDLES[@]}"; do
    if hits="$(grep -r -l -a -F -- "$needle" "$APP")"; then
        echo "发布构建里有工装的痕迹「${needle}」：" >&2
        echo "$hits" | sed "s|$APP/|  |" >&2
        FAILED=1
    fi
done

if [[ "$FAILED" -ne 0 ]]; then
    exit 1
fi
echo "发布构建干净：${NEEDLES[*]} 都不在 $(basename "$APP") 里"
