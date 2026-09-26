#!/usr/bin/env bash
# 生成 Longroad.xcodeproj（xcodegen）。
#
# `.xcodeproj` 是生成物（.gitignore），pbxproj 永不手改；改工程只改 project.yml 然后重跑本脚本。
# 注入三个环境变量供 project.yml 的 ${…} 替换：
#   MARKETING_VERSION        ← 仓库根 VERSION 文件（包版本，两个 target 同一份）
#   CURRENT_PROJECT_VERSION  ← git 提交数（单调递增的构建号）
#   DEVELOPMENT_TEAM         ← 调用方环境变量，装真机时设；不设则为空（模拟器构建不需要）
set -euo pipefail

cd "$(dirname "$0")/.."

if ! command -v xcodegen >/dev/null 2>&1; then
    echo "缺 xcodegen：brew install xcodegen" >&2
    exit 1
fi

MARKETING_VERSION="$(tr -d '[:space:]' < VERSION)"
if [[ ! "$MARKETING_VERSION" =~ ^[0-9]+\.[0-9]+\.[0-9]+$ ]]; then
    echo "VERSION 文件不是 x.y.z：'$MARKETING_VERSION'" >&2
    exit 1
fi
CURRENT_PROJECT_VERSION="$(git rev-list --count HEAD 2>/dev/null || echo 1)"
export MARKETING_VERSION CURRENT_PROJECT_VERSION
export DEVELOPMENT_TEAM="${DEVELOPMENT_TEAM:-}"

xcodegen generate --spec project.yml --quiet
echo "已生成 Longroad.xcodeproj（MARKETING_VERSION=${MARKETING_VERSION} CURRENT_PROJECT_VERSION=${CURRENT_PROJECT_VERSION}）"
