#!/usr/bin/env bash
# 把真机上 DualVitals 的库（App Group 容器里的 VitalsStore/：default.store 与 -wal / -shm / schema-version）拷到本机，
# 连同用户设置（App Group 的 UserDefaults：Library/Preferences/group.com.thinkspace.dualvitals.plist——假日区域、换设备日期、
# VO2 max 校准都在这里，不在库里）一起，给 dv-inspect 做真实数据核对。数据只落在这台 Mac 的本地目录里，不上传任何地方。
#
# 用法：
#   tools/pull-device-store.sh [-d <设备>] [-o <目标目录>]
#
#     -d <设备>      devicectl 认的设备标识（UUID / UDID / 名字）。不给就取 `xcrun devicectl list devices`
#                    里第一台可用的 iPhone（已连接的优先）。
#     -o <目标目录>  拷到这里（不存在就建；已存在则必须是空目录）。不给就 `mktemp -d` 一个临时目录。
#     -h             显示本说明。
#
# 拷完之后：
#   swift run -c release dv-inspect <脚本最后打印的目录> > report.md
#
# 注意：
# - 拷之前在手机上把 DualVitals 从后台划掉（或至少别让它正在结算），拷到的 -wal 与主文件才是同一时刻的一致快照。
# - 拷不到 default.store-wal 也能用：dv-inspect 只读主文件，SQLite 会丢掉最后一次 checkpoint 之后的写入（通常是最近
#   几小时到几天），报告头里会提示。
# - 设置 plist 放在 default.store 旁边，dv-inspect 自动读。拷不到（设置页从没打开过、或刚改完 cfprefsd 还没落盘）也能用：
#   按默认设置建行，报告头里会提示；刚改过设置的话，把 app 从后台划掉再拷。
# - 需要手机已与这台 Mac 配对、开着开发者模式、解锁；装的是本仓库构建的 app（App Group group.com.thinkspace.dualvitals）。
# - 用完删掉拷贝与报告：rm -rf <目标目录>。里面是健康数据。
set -euo pipefail

APP_GROUP="group.com.thinkspace.dualvitals"
SOURCE_DIR="VitalsStore"
STORE_FILE="default.store"
# App Group UserDefaults 在容器里的位置（`UserDefaults(suiteName:)` 的落盘文件，InspectSettings.plistFileName）。
SETTINGS_PLIST="$APP_GROUP.plist"
SETTINGS_SOURCE="Library/Preferences/$SETTINGS_PLIST"

usage() {
    sed -n '2,24p' "$0" | sed 's/^# \{0,1\}//'
}

DEVICE=""
OUT=""
while getopts ":d:o:h" option; do
    case "$option" in
        d) DEVICE="$OPTARG" ;;
        o) OUT="$OPTARG" ;;
        h) usage; exit 0 ;;
        :) echo "选项 -$OPTARG 缺值" >&2; usage >&2; exit 2 ;;
        \?) echo "不认识的选项 -$OPTARG" >&2; usage >&2; exit 2 ;;
    esac
done
shift $((OPTIND - 1))
if [[ $# -gt 0 ]]; then
    echo "多余的参数：$*" >&2
    usage >&2
    exit 2
fi

# -o 指向已有内容的目录一律拒绝：上次拷下来的 default.store-wal / -shm 若这次没拷到而残留在那里，会和这次的主文件
# 拼在一起——SQLite 不校验 WAL 属于哪一版主文件，会把旧的 WAL 帧叠到新主文件上，读出错乱的数据。先于选设备检查，不白拷。
if [[ -n "$OUT" && -e "$OUT" ]]; then
    if [[ ! -d "$OUT" ]]; then
        echo "-o $OUT 已存在且不是目录" >&2
        exit 2
    fi
    if [[ -n "$(ls -A "$OUT")" ]]; then
        echo "-o $OUT 不是空目录：换一个新目录，或先删掉里面的旧拷贝（残留的 -wal / -shm 会与这次的主文件错配）" >&2
        exit 2
    fi
fi

if ! command -v xcrun >/dev/null 2>&1; then
    echo "缺 xcrun：先装 Xcode 与命令行工具" >&2
    exit 1
fi

# ---- 选设备 -------------------------------------------------------------------------------------------------
if [[ -z "$DEVICE" ]]; then
    LIST_JSON="$(mktemp -t dv-devices)"
    trap 'rm -f "$LIST_JSON"' EXIT
    if ! xcrun devicectl list devices --json-output "$LIST_JSON" >/dev/null 2>&1; then
        echo "xcrun devicectl list devices 失败；用 -d 指定设备" >&2
        exit 1
    fi
    # 第一台 iPhone：tunnelState 为 connected 的优先，其次任何不是 unavailable 的。
    DEVICE="$(/usr/bin/python3 - "$LIST_JSON" <<'PY'
import json, sys
devices = json.load(open(sys.argv[1])).get("result", {}).get("devices", [])
phones = [d for d in devices if d.get("hardwareProperties", {}).get("deviceType") == "iPhone"]
def state(d):
    return d.get("connectionProperties", {}).get("tunnelState", "")
ranked = [d for d in phones if state(d) == "connected"] + [d for d in phones if state(d) not in ("connected", "unavailable")]
print(ranked[0].get("identifier", "") if ranked else "")
PY
)"
    if [[ -z "$DEVICE" ]]; then
        echo "没找到可用的 iPhone（xcrun devicectl list devices 里没有已配对且可达的 iPhone）；连上手机或用 -d 指定" >&2
        exit 1
    fi
    echo "设备：$DEVICE（自动选的第一台可用 iPhone）"
else
    echo "设备：$DEVICE"
fi

# ---- 目标目录 -----------------------------------------------------------------------------------------------
if [[ -z "$OUT" ]]; then
    OUT="$(mktemp -d -t dv-store)"
else
    mkdir -p "$OUT"
fi
echo "目标：$OUT"

copy_from_device() {
    # $1 = 设备上相对 App Group 容器根的路径，$2 = 本机目标路径
    xcrun devicectl device copy from \
        --device "$DEVICE" \
        --domain-type appGroupDataContainer \
        --domain-identifier "$APP_GROUP" \
        --source "$1" \
        --destination "$2" >/dev/null
}

# ---- 拷：先整目录，拿不到再逐个文件 ---------------------------------------------------------------------------
if copy_from_device "$SOURCE_DIR" "$OUT" 2>/dev/null; then
    echo "已整目录拷贝 $SOURCE_DIR/"
else
    echo "整目录拷贝失败，改为逐个文件拷贝"
fi

# devicectl 把目录拷成 <目标>/ 下的文件，还是 <目标>/VitalsStore/ 下，取决于版本；两种都认。
STORE_DIR="$OUT"
if [[ ! -f "$STORE_DIR/$STORE_FILE" && -f "$OUT/$SOURCE_DIR/$STORE_FILE" ]]; then
    STORE_DIR="$OUT/$SOURCE_DIR"
fi

# 主文件必须有；-wal / -shm / schema-version 缺了就单独再试一次，还拿不到就算了。
for name in "$STORE_FILE" "$STORE_FILE-wal" "$STORE_FILE-shm" "schema-version"; do
    if [[ ! -f "$STORE_DIR/$name" ]]; then
        copy_from_device "$SOURCE_DIR/$name" "$STORE_DIR/$name" 2>/dev/null || true
    fi
done

if [[ ! -f "$STORE_DIR/$STORE_FILE" ]]; then
    echo "拷不到 $SOURCE_DIR/$STORE_FILE：app 装了吗、打开过一次吗、手机解锁了吗？" >&2
    exit 1
fi

# 用户设置 plist：放在 default.store 旁边（dv-inspect 在 store 目录里找它）。拷不到不算失败。
copy_from_device "$SETTINGS_SOURCE" "$STORE_DIR/$SETTINGS_PLIST" 2>/dev/null || true

echo
ls -l "$STORE_DIR"
echo
if [[ ! -f "$STORE_DIR/$STORE_FILE-wal" ]]; then
    echo "⚠ 没拷到 $STORE_FILE-wal：dv-inspect 照样能读，但 SQLite 会丢掉最后一次 checkpoint 之后的写入（报告头里会提示）。"
fi
if [[ ! -f "$STORE_DIR/schema-version" ]]; then
    echo "⚠ 没拷到 schema-version：dv-inspect 会在临时副本上走一遍迁移再读（原始拷贝不动）。"
fi
if [[ ! -f "$STORE_DIR/$SETTINGS_PLIST" ]]; then
    echo "⚠ 没拷到 $SETTINGS_SOURCE：dv-inspect 按默认设置建行（假日区域跟随设备地区、没有换设备日期），报告头里会提示。"
fi
echo "下一步：swift run -c release dv-inspect \"$STORE_DIR\" > report.md"
echo "用完删掉：rm -rf \"$OUT\""
