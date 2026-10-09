#!/usr/bin/env python3
"""把 `xcrun xcresulttool export attachments` 导出的附件按附件名改名（阶段 6 Task 13 截图巡览，`tools/mac-close-out.sh --ui-tests` 调用）。

导出目录里是 `<UUID>.png` 加一份 `manifest.json`；清单里每个附件有 `exportedFileName` 与 `suggestedHumanReadableName`
（附件名 + `_<序号>_<UUID>.png`）。这里改成 `<附件名>.png`，即 `<屏>_<语言>_<深浅>_<字号>.png`；重名或认不出形状的保留建议名。
清单的形状随 Xcode 变过，只按这两个键找，找不到就什么也不改（不报错，脚本里是 `|| true`）。

用法：python3 tools/name-screenshots.py <导出目录>
"""

import json
import os
import re
import sys

SUFFIX = re.compile(r"^(?P<name>.+?)_\d+_[0-9A-Fa-f-]{36}(?P<ext>\.[A-Za-z0-9]+)$")


def attachments(node):
    """清单里所有带 `exportedFileName` 的字典（不管嵌在哪一层）。"""
    if isinstance(node, dict):
        if "exportedFileName" in node:
            yield node
        for value in node.values():
            yield from attachments(value)
    elif isinstance(node, list):
        for value in node:
            yield from attachments(value)


def main(directory):
    manifest_path = os.path.join(directory, "manifest.json")
    if not os.path.exists(manifest_path):
        return 0
    with open(manifest_path, encoding="utf-8") as handle:
        manifest = json.load(handle)
    renamed = 0
    for item in attachments(manifest):
        source = os.path.join(directory, item["exportedFileName"])
        suggested = item.get("suggestedHumanReadableName") or item["exportedFileName"]
        match = SUFFIX.match(suggested)
        target_name = match.group("name") + match.group("ext") if match else suggested
        if item.get("isAssociatedWithFailure"):
            target_name = "failure_" + suggested
        target = os.path.join(directory, os.path.basename(target_name))
        if os.path.exists(target):
            target = os.path.join(directory, os.path.basename(suggested))
        if os.path.exists(source) and not os.path.exists(target):
            os.rename(source, target)
            renamed += 1
    print(f"截图改名 {renamed} 个")
    return 0


if __name__ == "__main__":
    sys.exit(main(sys.argv[1]))
