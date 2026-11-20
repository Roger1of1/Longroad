#!/usr/bin/env python3
"""视图字串目录工具（阶段 6 Task 2，裁定 R-P6-2、R-P6-19）。纯标准库。

目录是 Xcode 的 String Catalog（`Shared/Localizable.xcstrings`，app 与 widget 共用一张表）。视图字用**语义键**
（`settings.whoop.disconnect.title`），英文在目录里显式给值；App Intents 的英文句子键（阶段 5）照旧。车道只经本工具改目录：

    tools/strings.py add <键> --en "<英文>" --zh "<中文>" [--comment "<说明>"] [--replace] [--sentence]
    tools/strings.py remove <键>
    tools/strings.py format [目录 ...]         # Xcode 的写法：两格缩进、" : "、键排序、末尾换行；幂等
    tools/strings.py check                     # 与 UIStringCatalogTests、ReadoutCatalogTests 同规则的快速版，另查付费墙与锁定的数字
                                               #（禁用词表除外，那张表在 Swift 里）
    tools/strings.py merge <祖先> <ours> <theirs>   # git 合并驱动（结果写回 ours）
    tools/strings.py selftest

合并驱动的一次性配置（worktree 共用仓库配置）：

    git config merge.xcstrings.driver "python3 tools/strings.py merge %O %A %B"

合并规则（按键三方合并）：一边加的键收下（两边都加取并集）；只有一边改了值取改的那边；一边删了、另一边没动就删；两边改成不同的值
以 ours 为准并在 stderr 报出（不中断合并，报出的键要人看一眼）。`sourceLanguage` / `version` 取 ours。
"""

from __future__ import annotations

import argparse
import copy
import json
import re
import sys
import tempfile
from collections import Counter
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
DEFAULT_CATALOG = ROOT / "Shared" / "Localizable.xcstrings"
ALL_CATALOGS = [ROOT / "Shared" / "Localizable.xcstrings", ROOT / "App" / "AppShortcuts.xcstrings", ROOT / "App" / "InfoPlist.xcstrings"]
SOURCE_FOLDERS = ["App", "Shared", "Widget", "Sources/AppPresentation"]
LANGUAGES = ["en", "zh-Hans"]

# 语义键：前缀按车道分区（第 2 节），再跟 SwiftUI 插值生成的格式说明符（`Text("paywall.price \(p)")` 的键是 `paywall.price %@`，裁定 R-P6-27）。
# `home.` 与 `detail.` 是 Field Notebook 的读数区与详情页（D-UI-10 第 18 条）。
PREFIXES = [
    "common", "root", "onboarding", "paywall", "locked", "scene", "focus", "landing", "settings", "methods", "widget", "home", "detail",
]
STEM = r"(?:" + "|".join(PREFIXES) + r")(?:\.[A-Za-z0-9]+)+"
SPECIFIER = r"%(?:\d+\$)?[-+#0]*\d*(?:\.\d+)?(?:hh|h|ll|l|q|L|z|t|j)?[@dDuUxXoOfFeEgGcCsSaAp]"
SEMANTIC_STEM = re.compile(r"^" + STEM + r"(?=$| )")
SEMANTIC_KEY = re.compile(r"^" + STEM + r"(?: " + SPECIFIER + r")*$")
SPECIFIER_RE = re.compile(r"%%|" + SPECIFIER)
POSITION_RE = re.compile(r"^%\d+\$")
# 值里除占位符外不许有数字的区域（第 4 节第 6 条；规格 10.6 无数字原则）。
NO_DIGIT_PREFIXES = ("scene.", "focus.", "landing.", "widget.", "onboarding.tour.")
# 可以有数字、但数字一律经占位符进来的区域：读数区与详情页（D-UI-10 第 18 条；常数取引擎常量作占位符，不写死，与 ReadoutCatalogTests
# 同规则）、付费墙与锁定（试用天数、价格来自常量与 App Store，与 PaywallCatalogTests 同规则）。查法与无数字区域相同，报的话不同。
PLACEHOLDER_DIGIT_PREFIXES = ("home.", "detail.", "paywall.", "locked.")
# 读数区与详情页来源中立（R-P6-36 延伸到 D-UI-8 的读数）：只有详情页的数据来源行（`detail.source.*`，「Data by WHOOP」）可以点名 WHOOP。
READOUT_PREFIXES = ("home.", "detail.")
READOUT_SOURCE_PREFIX = "detail.source."
# 英文句首大写（D-UI-10 第 18 条，sentence case；第 6 步定成守门，与 UIStringCatalogTests.englishValuesStartUppercase 同规则）：目录里任何英文值
# 不以小写字母开头，只有三种例外——跟在数后面的单位（下面的显式清单；加单位键要同时加进这里与 Swift 那张表）、以占位符开头的值
# （句首是数或日期）、以小写字母开头的专有名词（`iPhone`）。
LOWERCASE_START_KEYS = [
    "detail.unit.bpm", "focus.endSheet.unit.bpm", "focus.endSheet.unit.minutes", "home.unit.hours", "home.unit.minutes", "home.unit.ms",
    "home.unit.steps", "home.unit.years", "paywall.price.once", "paywall.terms.daysUnit", "settings.rhythm.minUnit",
    "scene.why.clause.clearUntil %@", "scene.why.clause.clear", "scene.why.clause.fadingAfternoon", "scene.why.clause.fading", "scene.why.clause.low",
]
LOWERCASE_START_WORDS = ["iPhone"]
EMOJI_RANGES = [(0x1F000, 0x1FAFF), (0x2600, 0x27BF), (0x2B00, 0x2BFF), (0xFE0F, 0xFE0F), (0x1F1E6, 0x1F1FF)]


# MARK: - 读写


def load(path: Path) -> dict:
    with open(path, encoding="utf-8") as handle:
        return json.load(handle)


def dumps(catalog: dict) -> str:
    return json.dumps(catalog, indent=2, separators=(",", " : "), sort_keys=True, ensure_ascii=False) + "\n"


def save(path: Path, catalog: dict) -> None:
    text = dumps(catalog)
    with open(path, "w", encoding="utf-8") as handle:
        handle.write(text)


def empty_catalog() -> dict:
    return {"sourceLanguage": "en", "strings": {}, "version": "1.0"}


# MARK: - 键与值


def is_semantic(key: str) -> bool:
    return SEMANTIC_STEM.match(key) is not None


def specifiers(text: str) -> list[str]:
    return [token for token in SPECIFIER_RE.findall(text) if token != "%%"]


def specifier_types(text: str) -> Counter:
    return Counter(POSITION_RE.sub("%", token) for token in specifiers(text))


def strip_specifiers(text: str) -> str:
    return SPECIFIER_RE.sub("", text)


def has_emoji(text: str) -> bool:
    return any(low <= ord(char) <= high for char in text for low, high in EMOJI_RANGES)


def starts_lowercase(key: str, english: str) -> bool:
    """英文值以小写字母开头、又不在例外里（单位键、占位符开头、小写开头的专有名词）。"""
    text = english.lstrip()
    if not text or key in LOWERCASE_START_KEYS or SPECIFIER_RE.match(text):
        return False
    if any(text.startswith(word) for word in LOWERCASE_START_WORDS):
        return False
    return text[0].islower()


def unit(entry: dict, language: str) -> tuple[str | None, str | None]:
    """（值, 状态）；没有这一语言为 (None, None)。A value with plural forms (`variations.plural`) is read as its `other` form,
    as `StringCatalogFile.stringUnit(of:)` reads it."""
    localization = entry.get("localizations", {}).get(language, {})
    string_unit = localization.get("stringUnit") or (
        localization.get("variations", {}).get("plural", {}).get("other", {}).get("stringUnit")
    )
    if not string_unit:
        return None, None
    return string_unit.get("value"), string_unit.get("state")


def make_entry(en: str, zh: str, comment: str | None) -> dict:
    entry: dict = {
        "extractionState": "manual",
        "localizations": {
            "en": {"stringUnit": {"state": "translated", "value": en}},
            "zh-Hans": {"stringUnit": {"state": "translated", "value": zh}},
        },
    }
    if comment:
        entry["comment"] = comment
    return entry


# MARK: - add / remove


def add(catalog: dict, key: str, en: str, zh: str, comment: str | None, replace: bool = False, sentence: bool = False) -> None:
    if not sentence and not SEMANTIC_KEY.match(key):
        raise ValueError(f"不是语义键（{STEM}，可跟格式说明符）：{key}")
    if sentence and is_semantic(key):
        raise ValueError(f"--sentence 只给 App Intents 的英文句子键：{key}")
    strings = catalog.setdefault("strings", {})
    if key in strings and not replace:
        raise ValueError(f"键已存在（改值用 --replace）：{key}")
    problems = entry_problems(key, make_entry(en, zh, comment))
    if problems:
        raise ValueError("；".join(problems))
    strings[key] = make_entry(en, zh, comment)


def remove(catalog: dict, key: str) -> None:
    strings = catalog.get("strings", {})
    if key not in strings:
        raise ValueError(f"没有这个键：{key}")
    del strings[key]


# MARK: - check


def entry_problems(key: str, entry: dict) -> list[str]:
    """一条目录项的问题（与 UIStringCatalogTests 的目录规则一致；禁用词表除外）。"""
    if entry.get("shouldTranslate") is False:
        return []
    problems: list[str] = []
    semantic = is_semantic(key)
    values: dict[str, str] = {}
    for language in LANGUAGES:
        value, state = unit(entry, language)
        if value is None and language == "en" and not semantic:
            value, state = key, "translated"  # 句子键：源语言英文可以拿键当值
        if value is None or state != "translated" or not value.strip():
            problems.append(f"{key}: {language} 缺或不是 translated" + ("（语义键的 en 必须显式）" if semantic and language == "en" else ""))
            continue
        values[language] = value
    if semantic and not SEMANTIC_KEY.match(key):
        problems.append(f"{key}: 键不合语义键规则")
    if "en" in values and starts_lowercase(key, values["en"]):
        problems.append(f"{key}: en 句首小写（英文一律句首大写；单位键只许 LOWERCASE_START_KEYS 里的）")
    if len(values) == 2:
        if Counter(specifiers(values["en"])) != Counter(specifiers(values["zh-Hans"])):
            problems.append(f"{key}: 占位符两种语言不成对")
        if semantic and specifier_types(key) != specifier_types(values["en"]):
            problems.append(f"{key}: 键的格式说明符与值不一致")
    for language, value in values.items():
        if "!" in value or "！" in value:
            problems.append(f"{key}: {language} 有感叹号")
        if has_emoji(value):
            problems.append(f"{key}: {language} 有 emoji")
        # 数字 = 十进制数字（Unicode Nd，`str.isdecimal`），与 Swift 端 `CharacterSet.decimalDigits` 同一口径；`isdigit` 还收下标「₂」这类 No，
        # 会拦下「VO₂ max」而 Swift 的测试放行（两边就不一致了）。
        if semantic and key.startswith(NO_DIGIT_PREFIXES) and any(char.isdecimal() for char in strip_specifiers(value)):
            problems.append(f"{key}: {language} 在无数字区域里有数字")
        if semantic and key.startswith(PLACEHOLDER_DIGIT_PREFIXES) and any(char.isdecimal() for char in strip_specifiers(value)):
            problems.append(f"{key}: {language} 的数字要经占位符进来（常数取引擎常量，不写死）")
        if semantic and key.startswith(READOUT_PREFIXES):
            if "whoop" in value.lower() and not key.startswith(READOUT_SOURCE_PREFIX):
                problems.append(f"{key}: {language} 点名了 WHOOP（读数区来源中立，只有 {READOUT_SOURCE_PREFIX}* 可以）")
            if "dualvitals" in value.lower():
                problems.append(f"{key}: {language} 用了旧名 DualVitals")
    return problems


def source_text(root: Path) -> str:
    chunks: list[str] = []
    for folder in SOURCE_FOLDERS:
        for path in sorted((root / folder).rglob("*.swift")):
            chunks.append(path.read_text(encoding="utf-8"))
    return "\n".join(chunks)


def key_in_source(key: str, source: str) -> bool:
    parts = SPECIFIER_RE.split(key)
    if len(parts) == 1:
        return '"' + key + '"' in source
    pattern = '"' + r"\\\(.+?\)".join(re.escape(part) for part in parts) + '"'
    return re.search(pattern, source) is not None


# Where a view names a catalog key (outside review A-23, 20 November 2026): `Text("…")`, `LocalizedStringKey("…")`, and a
# `case …: "…"` arm, the shape every key-returning switch in App/ has. Only literals that look like semantic keys count, so an
# accessibility identifier ("scene.notebookButton", a `static let`) is never read as one.
# Literals of a key's shape in a `case` arm that are not catalog keys, and why.
NOT_CATALOG_KEYS = {
    "widget.drawnFigure.prototype": "a defaults key of the widget's breadcrumb (DrawnFigureBreadcrumb.key), never shown",
    "widget.drawnFigure.motionTest": "a defaults key of the widget's breadcrumb (DrawnFigureBreadcrumb.key), never shown",
}
KEY_USE_STARTS = [
    re.compile(r'Text\("(?=' + STEM + r')'),
    re.compile(r'LocalizedStringKey\("(?=' + STEM + r')'),
    re.compile(r'^[ \t]*case [^:\n]+: "(?=' + STEM + r')', re.MULTILINE),
]


def literal_parts(source: str, start: int) -> list[str] | None:
    """The text parts of the string literal that starts at `start` (just after its opening quote), split at each `\\(…)`
    interpolation (nested parentheses and string literals inside one are skipped); None when it is not closed on its line."""
    parts: list[str] = []
    current: list[str] = []
    index = start
    while index < len(source):
        char = source[index]
        if char == "\n":
            return None
        if char == '"':
            parts.append("".join(current))
            return parts
        if char == "\\" and source.startswith("\\(", index):
            parts.append("".join(current))
            current = []
            depth = 1
            index += 2
            in_string = False
            while index < len(source) and depth > 0:
                inner = source[index]
                if inner == "\n":
                    return None
                if inner == '"':
                    in_string = not in_string
                elif not in_string and inner == "(":
                    depth += 1
                elif not in_string and inner == ")":
                    depth -= 1
                index += 1
            continue
        if char == "\\":
            current.append(source[index:index + 2])
            index += 2
            continue
        current.append(char)
        index += 1
    return None


def used_keys(source: str) -> set[tuple[str, ...]]:
    """The keys the views name, as the text between their interpolations (`("detail.slope.chart.title ", "")`)."""
    found: set[tuple[str, ...]] = set()
    for pattern in KEY_USE_STARTS:
        for match in pattern.finditer(source):
            parts = literal_parts(source, match.end())
            if parts is not None:
                found.add(tuple(parts))
    return found


def missing_keys(source: str, keys: set[str]) -> list[str]:
    """Keys a view names that the catalog lacks (the screen would show the key itself). An interpolation matches any specifier."""
    missing: list[str] = []
    for parts in sorted(used_keys(source)):
        literal = "\\(…)".join(parts)
        if len(parts) == 1:
            if literal not in keys and literal not in NOT_CATALOG_KEYS:
                missing.append(literal)
            continue
        any_specifier: str = r"(?:" + SPECIFIER + r")"
        pattern = re.compile("^" + any_specifier.join(re.escape(part) for part in parts) + "$")
        if not any(pattern.match(key) for key in keys):
            missing.append(literal)
    return missing


def check(root: Path, catalog: dict | None = None) -> list[str]:
    catalog = catalog if catalog is not None else load(root / "Shared" / "Localizable.xcstrings")
    problems: list[str] = []
    strings = catalog.get("strings", {})
    source = source_text(root)
    for key in sorted(strings):
        problems.extend(entry_problems(key, strings[key]))
        if is_semantic(key) and not key_in_source(key, source):
            problems.append(f"{key}: 死键（App / Shared / Widget / AppPresentation 源码里没有）")
    for literal in missing_keys(source, set(strings)):
        problems.append(f"{literal}: used in the source but not in the catalog (the screen would show the key)")
    if (root / "tools" / "ui-strings-legacy.txt").exists():
        problems.append("tools/ui-strings-legacy.txt 在阶段 6 收口时已清空删除，不许再加回来（新文件直接写语义键）")
    return problems


# MARK: - merge


def merge(base: dict, ours: dict, theirs: dict, report=None) -> dict:
    """按键三方合并（规则见文件头）。返回合并结果；冲突（两边改成不同的值）经 `report` 报出。"""
    report = report or (lambda message: print(message, file=sys.stderr))
    result = copy.deepcopy(ours)
    base_strings = base.get("strings", {})
    ours_strings = ours.get("strings", {})
    theirs_strings = theirs.get("strings", {})
    merged: dict = {}
    for key in sorted(set(ours_strings) | set(theirs_strings)):
        in_ours, in_theirs, in_base = key in ours_strings, key in theirs_strings, key in base_strings
        if in_ours and in_theirs:
            mine, other = ours_strings[key], theirs_strings[key]
            if mine == other:
                merged[key] = mine
            elif in_base and base_strings[key] == mine:
                merged[key] = copy.deepcopy(other)
            else:
                if not (in_base and base_strings[key] == other):
                    report(f"strings.py merge：「{key}」两边改成了不同的值，取 ours")
                merged[key] = mine
        elif in_ours:
            if in_base and base_strings[key] == ours_strings[key]:
                continue  # theirs 删了、ours 没动
            if in_base:
                report(f"strings.py merge：「{key}」theirs 删了、ours 改了，保留 ours")
            merged[key] = ours_strings[key]
        else:
            if in_base and base_strings[key] == theirs_strings[key]:
                continue  # ours 删了、theirs 没动
            if in_base:
                report(f"strings.py merge：「{key}」ours 删了、theirs 改了，保留 theirs")
            merged[key] = copy.deepcopy(theirs_strings[key])
    result["strings"] = merged
    return result


def load_or_empty(path: str) -> dict:
    try:
        return load(Path(path))
    except (OSError, json.JSONDecodeError):
        return empty_catalog()


# MARK: - selftest


def selftest() -> int:
    failures: list[str] = []

    def expect(condition: bool, message: str) -> None:
        if not condition:
            failures.append(message)

    def entry(en: str, zh: str) -> dict:
        return make_entry(en, zh, None)

    # format：与 Xcode 同一写法，幂等。
    sample = {"version": "1.0", "strings": {"b": entry("B", "乙"), "a": entry("A", "甲")}, "sourceLanguage": "en"}
    once = dumps(sample)
    expect(dumps(json.loads(once)) == once, "format 不幂等")
    expect(once.startswith('{\n  "sourceLanguage" : "en",\n  "strings" : {\n    "a" : {'), "format 不是两格缩进 + \" : \" + 键排序")
    expect(once.endswith("}\n"), "format 末尾没有换行")

    # add / remove。
    catalog = empty_catalog()
    add(catalog, "common.done", "Done", "完成", None)
    expect("common.done" in catalog["strings"], "add 没加上")
    for bad_key in ["Done", "common", "common.done!", "foo.bar"]:
        try:
            add(catalog, bad_key, "x", "乙", None)
            failures.append(f"add 收了非语义键 {bad_key}")
        except ValueError:
            pass
    try:
        add(catalog, "common.done", "Done", "完成", None)
        failures.append("add 覆盖了已有键")
    except ValueError:
        pass
    try:
        add(catalog, "scene.hint", "Walk 3 min", "走三分钟", None)
        failures.append("add 收了无数字区域里带数字的值")
    except ValueError:
        pass
    add(catalog, "paywall.price %@", "Then %@ once", "之后一次性 %@", None)
    # 读数区与详情页的前缀（D-UI-10 第 18 条）：是语义键；数字只经占位符；不在无数字区域里。
    for readout_key, en, zh in [("home.entry.slope", "Slope", "坡度"), ("detail.slope.window %lld", "Last %lld nights", "近 %lld 晚")]:
        try:
            add(catalog, readout_key, en, zh, None)
        except ValueError as error:
            failures.append(f"add 没收读数区的键 {readout_key}：{error}")
    expect(not any(prefix.startswith(("home", "detail")) for prefix in NO_DIGIT_PREFIXES), "home. / detail. 不该进无数字区域")
    try:
        add(catalog, "detail.slope.fixedWindow", "Last 7 nights", "近 7 晚", None)
        failures.append("add 收了 detail. 里写死的数字")
    except ValueError:
        pass
    remove(catalog, "common.done")
    expect("common.done" not in catalog["strings"], "remove 没删掉")
    # 英文句首大写：小写开头的值不收；单位键、占位符开头与 iPhone 照收。
    try:
        add(catalog, "settings.stamp", "from Health", "来自健康 app", None)
        failures.append("add 收了句首小写的英文值")
    except ValueError:
        pass
    for allowed_key, en, zh in [("home.unit.steps", "steps", "步"), ("detail.road.left %lld", "%lld to go", "还差 %lld"),
                                ("detail.source.iPhone", "iPhone", "iPhone")]:
        try:
            add(catalog, allowed_key, en, zh, None, replace=True)
        except ValueError as error:
            failures.append(f"add 没收句首小写的例外 {allowed_key}：{error}")

    # check 的目录规则。
    expect(entry_problems("common.ok", entry("OK", "好")) == [], "合格条目被报问题")
    expect(entry_problems("Start Focus", {"localizations": {"zh-Hans": {"stringUnit": {"state": "translated", "value": "开始"}}}}) == [],
           "句子键拿键当英文被报问题")
    expect(entry_problems("common.ok", {"localizations": {"zh-Hans": {"stringUnit": {"state": "translated", "value": "好"}}}}) != [],
           "语义键缺 en 没报")
    expect(entry_problems("common.ok", {"localizations": {"en": {"stringUnit": {"state": "translated", "value": "OK"}}}}) != [], "缺 zh-Hans 没报")
    expect(entry_problems("paywall.price %@", entry("Then %@", "之后")) != [], "占位符不成对没报")
    plural = {"localizations": {
        "en": {"variations": {"plural": {
            "one": {"stringUnit": {"state": "translated", "value": "%lld night"}},
            "other": {"stringUnit": {"state": "translated", "value": "%lld nights"}},
        }}},
        "zh-Hans": {"stringUnit": {"state": "translated", "value": "%lld 晚"}},
    }}
    expect(entry_problems("detail.nights %lld", plural) == [], "plural variations (read as their other form) reported")
    expect(entry_problems("paywall.pair %1$@ %2$lld", entry("%1$@ and %2$lld", "%2$lld 与 %1$@")) == [], "位置占位符换序被报")
    expect(entry_problems("scene.hint", entry("Walk 3 min", "走")) != [], "无数字区域的数字没报")
    expect(entry_problems("scene.hint %lld", entry("Walk %lld min", "走 %lld 分钟")) == [], "占位符被当成数字")
    expect(entry_problems("settings.rhythm %lld", entry("Read 25 min", "读 25 分钟")) != [], "键的说明符与值不一致没报")
    expect(entry_problems("home.entry.road", entry("62% of today's road", "今天的路走了 62%")) != [], "home. 写死的数字没报")
    expect(entry_problems("detail.weather.window", entry("Next 3 hours", "接下来几个小时")) != [], "detail. 只有英文写死数字也该报")
    expect(entry_problems("home.entry.road %lld", entry("%lld%% of today's road", "今天的路走了 %lld%%")) == [],
           "home. 的占位符与 %% 被当成数字")
    expect(entry_problems("paywall.terms.days", entry("Free for 14 days", "免费 14 天")) != [], "paywall. 写死的数字没报")
    expect(entry_problems("detail.bodyAge.cardio.unit", entry("VO₂ max", "VO₂ max")) == [],
           "下标「₂」（U+2082，Unicode No）被当成数字（与 CharacterSet.decimalDigits 不一致）")
    expect(entry_problems("home.entry.streak", entry("Streak", "连续 ３ 晚")) != [], "全角数字（Nd）没报")
    expect(entry_problems("home.source", entry("Data by WHOOP", "数据来自 WHOOP")) != [], "home. 点名 WHOOP 没报（来源中立）")
    expect(entry_problems("detail.slope.note", entry("From your WHOOP nights", "来自 WHOOP 的夜")) != [], "detail. 来源行之外点名 WHOOP 没报")
    expect(entry_problems("detail.source.whoop", entry("Data by WHOOP", "数据来自 WHOOP")) == [], "detail.source.* 点名 WHOOP 被报")
    expect(entry_problems("home.title", entry("DualVitals", "DualVitals")) != [], "home. 的旧名没报")
    expect(entry_problems("common.ok", entry("OK!", "好")) != [], "感叹号没报")
    expect(entry_problems("common.ok", entry("OK \U0001F600", "好")) != [], "emoji 没报")

    # 源码匹配：带说明符的键按 \(…) 对。
    expect(key_in_source("paywall.price %@", 'Text("paywall.price \\(offer.price)")'), "说明符键没对上 \\(…)")
    expect(key_in_source("focus.left %lld", 'Text("focus.left \\(count(of: x))")'), "嵌套括号的插值没对上")
    expect(not key_in_source("common.done", 'Text("common.doneLater")'), "前缀相同的键误对")

    # merge：三方按键。
    messages: list[str] = []
    base = {"sourceLanguage": "en", "version": "1.0", "strings": {
        "common.kept": entry("Kept", "留"), "common.changedByTheirs": entry("Old", "旧"), "common.changedByBoth": entry("Old", "旧"),
        "common.deletedByOurs": entry("Gone", "删"), "common.deletedByTheirs": entry("Gone", "删"),
    }}
    ours = copy.deepcopy(base)
    theirs = copy.deepcopy(base)
    ours["strings"]["settings.oursOnly"] = entry("Ours", "我方")
    theirs["strings"]["scene.theirsOnly"] = entry("Theirs", "对方")
    theirs["strings"]["common.changedByTheirs"] = entry("New", "新")
    ours["strings"]["common.changedByBoth"] = entry("Ours value", "我方值")
    theirs["strings"]["common.changedByBoth"] = entry("Theirs value", "对方值")
    del ours["strings"]["common.deletedByOurs"]
    del theirs["strings"]["common.deletedByTheirs"]
    merged = merge(base, ours, theirs, report=messages.append)["strings"]
    expect("settings.oursOnly" in merged and "scene.theirsOnly" in merged, "merge 没取并集")
    expect(merged.get("common.changedByBoth") == entry("Ours value", "我方值"), "merge 同键不同值没取 ours")
    expect(any("common.changedByBoth" in message for message in messages), "merge 同键不同值没在 stderr 报出")
    expect(merged.get("common.changedByTheirs") == entry("New", "新"), "merge 只有 theirs 改了却没取 theirs")
    expect("common.deletedByOurs" not in merged and "common.deletedByTheirs" not in merged, "merge 把一边删掉的键复活了")
    expect("common.kept" in merged, "merge 丢了没动的键")

    # merge 走文件（git 的调用方式）：结果写回 ours。
    with tempfile.TemporaryDirectory() as directory:
        paths = [Path(directory) / name for name in ("base.xcstrings", "ours.xcstrings", "theirs.xcstrings")]
        for path, content in zip(paths, (base, ours, theirs)):
            save(path, content)
        status = run_merge(str(paths[0]), str(paths[1]), str(paths[2]), report=lambda _: None)
        written = load(paths[1])
        expect(status == 0 and "scene.theirsOnly" in written["strings"], "merge 没把结果写回 ours")
        expect(paths[1].read_text(encoding="utf-8") == dumps(written), "merge 写回的不是 Xcode 格式")

    # A key a view names that the catalog lacks (outside review A-23): plain, interpolated (nested parentheses), or a case arm;
    # an accessibility identifier of the same shape in a `static let` is no key.
    source = "\n".join([
        'Text("home.present")',
        'Text("home.absent")',
        'Text("detail.when \\(date, format: .dateTime.hour().minute())")',
        'Text("detail.gone \\(count)")',
        '        case .one: "scene.arm.missing"',
        'static let id = "scene.notAKey"',
    ])
    keys = {"home.present", "detail.when %@"}
    expect(
        missing_keys(source, keys) == ["detail.gone \\(…)", "home.absent", "scene.arm.missing"],
        f"missing_keys: {missing_keys(source, keys)}",
    )

    for failure in failures:
        print("selftest 失败：" + failure, file=sys.stderr)
    if not failures:
        print("strings.py selftest：全部通过")
    return 1 if failures else 0


def run_merge(base_path: str, ours_path: str, theirs_path: str, report=None) -> int:
    result = merge(load_or_empty(base_path), load(Path(ours_path)), load(Path(theirs_path)), report=report)
    save(Path(ours_path), result)
    return 0


# MARK: - 命令行


def main(argv: list[str]) -> int:
    parser = argparse.ArgumentParser(description="视图字串目录工具（语义键）")
    commands = parser.add_subparsers(dest="command", required=True)
    add_parser = commands.add_parser("add")
    add_parser.add_argument("key")
    add_parser.add_argument("--en", required=True)
    add_parser.add_argument("--zh", required=True)
    add_parser.add_argument("--comment")
    add_parser.add_argument("--replace", action="store_true")
    add_parser.add_argument("--sentence", action="store_true", help="App Intents 的英文句子键（不按语义键检查）")
    add_parser.add_argument("--catalog", default=str(DEFAULT_CATALOG))
    remove_parser = commands.add_parser("remove")
    remove_parser.add_argument("key")
    remove_parser.add_argument("--catalog", default=str(DEFAULT_CATALOG))
    format_parser = commands.add_parser("format")
    format_parser.add_argument("paths", nargs="*")
    check_parser = commands.add_parser("check")
    check_parser.add_argument("--root", default=str(ROOT))
    merge_parser = commands.add_parser("merge")
    merge_parser.add_argument("base")
    merge_parser.add_argument("ours")
    merge_parser.add_argument("theirs")
    commands.add_parser("selftest")
    arguments = parser.parse_args(argv)

    try:
        if arguments.command == "add":
            path = Path(arguments.catalog)
            catalog = load(path)
            add(catalog, arguments.key, arguments.en, arguments.zh, arguments.comment, arguments.replace, arguments.sentence)
            save(path, catalog)
        elif arguments.command == "remove":
            path = Path(arguments.catalog)
            catalog = load(path)
            remove(catalog, arguments.key)
            save(path, catalog)
        elif arguments.command == "format":
            for path in [Path(item) for item in arguments.paths] or ALL_CATALOGS:
                save(path, load(path))
        elif arguments.command == "check":
            problems = check(Path(arguments.root))
            for problem in problems:
                print(problem, file=sys.stderr)
            if problems:
                return 1
            print("strings.py check：目录与源码一致")
        elif arguments.command == "merge":
            return run_merge(arguments.base, arguments.ours, arguments.theirs)
        elif arguments.command == "selftest":
            return selftest()
    except ValueError as error:
        print(f"strings.py {arguments.command}：{error}", file=sys.stderr)
        return 1
    return 0


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))
