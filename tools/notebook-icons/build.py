#!/usr/bin/env python3
"""Field Notebook 图标、小人与颜色令牌的生成器（D-UI-9；计划 2026-10-10 第 5 节第 1a、1b 步）。

  python3 tools/notebook-icons/build.py                    写出 Shared/Notebook.xcassets/Notebook/<name>.imageset（SVG + Contents.json）、
                                                           tools/notebook-icons/registry.json、按 tokens.json 写出
                                                           NotebookColor/<name>.colorset 与 AccentColor.colorset；删掉目录里不再登记的东西；
                                                           and App/Notebook/CardEdgeProfiles.swift, the cards' edge tables
                                                           (D-UI-15 v3), from the yellow-pad mock's card-edge-profiles.json
  python3 tools/notebook-icons/build.py --check            在内存里重新生成、与仓库里的逐字节比较（记号、颜色与 card-edge tables）；有出入（手改、漏生成）就非零退出
  python3 tools/notebook-icons/build.py --verify-mocks     每个记号的路径与样稿 docs/specs/ui-mocks/src 的 JSON 逐字比较，
                                                           只许已裁定的不同（check、walk、run 的另几版）
  python3 tools/notebook-icons/build.py --preview out.html 对照表（96 与 24 像素，叠格线），写到 scratch，不进仓库

只用标准库，兼容 Python 3.9（macOS Command Line Tools）。以云端 Linux 的输出为准（数学库末位可能与 macOS 不同，见 README）。
"""
import argparse
import html
import json
import os
import re
import shutil
import sys

sys.dont_write_bytecode = True
HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)

import colors  # noqa: E402
import cardedge  # noqa: E402
import pen  # noqa: E402
import marks_figures  # noqa: E402
import marks_home  # noqa: E402
import marks_notes  # noqa: E402
import marks_session  # noqa: E402
import marks_settings  # noqa: E402
import marks_setup  # noqa: E402

ROOT = os.path.dirname(os.path.dirname(HERE))
CATALOG = 'Shared/Notebook.xcassets'
FOLDER = CATALOG + '/Notebook'
REGISTRY = 'tools/notebook-icons/registry.json'
TOKENS = 'tools/notebook-icons/tokens.json'
COLOR_FOLDER = CATALOG + '/NotebookColor'
ACCENT = CATALOG + '/AccentColor.colorset/Contents.json'
MOCKS = 'docs/specs/ui-mocks/src'

GROUPS = ('icon', 'figure', 'mark')
TARGETS = ('app', 'widget')
# `notes`: the hand-drawn marks of the notebook layer (D-UI-14), from the Home clarity mock-ups, which have no paths JSON.
ORIGINS = ('home', 'onboarding', 'night', 'focus', 'store', 'notes')
# Origins whose mock-ups keep no paths JSON: `--verify-mocks` does not look for these marks in `docs/specs/ui-mocks/src`.
ORIGINS_WITHOUT_MOCK_JSON = ('notes',)


# ---------------------------------------------------------------- 登记

def registered_marks():
    marks = (marks_home.MARKS + marks_setup.MARKS + marks_session.MARKS + marks_settings.MARKS + marks_figures.MARKS
             + marks_notes.MARKS)
    names = [m.name for m in marks]
    duplicates = sorted(set(n for n in names if names.count(n) > 1))
    if duplicates:
        sys.exit('记号重名：%s' % ', '.join(duplicates))
    for m in marks:
        if not re.match(r'^[a-z]+(-[a-z]+)*$', m.name):
            sys.exit('记号名只许小写字母与连字符：%s' % m.name)
        if m.group not in GROUPS or m.origin not in ORIGINS or not m.targets or any(t not in TARGETS for t in m.targets):
            sys.exit('登记不合规则：%s' % (m,))
    return sorted(marks, key=lambda m: m.name)


def render(mark):
    """笔压模型的原始路径（实心点仍是两段相对圆弧）与这个记号用到的种子。"""
    with pen.drawing(mark.scale) as seeds:
        paths = mark.build()
        used = list(seeds)
    return paths, used


# ---------------------------------------------------------------- 导出

DOT = re.compile(r'^M(-?[\d.]+) (-?[\d.]+)a(-?[\d.]+) (-?[\d.]+) 0 1 0 (-?[\d.]+) 0a(-?[\d.]+) (-?[\d.]+) 0 1 0 (-?[\d.]+) 0Z$')
PROFILE = re.compile(r'^M[-\d. ]+(?:[QC][-\d. ]+)+Z$')


def fmt2(v):
    return ('%.2f' % v).rstrip('0').rstrip('.')


def export_path(d):
    """实心点（两段相对圆弧）换成四段三次贝塞尔（k = 0.5523·r），从左端起、先向下，与圆弧同向；其余路径原样。
    导出的 SVG 因此只有 M、Q、C、Z 四种命令（不用圆弧与 <use>，actool 对它们的支持没有权威说明）。"""
    m = DOT.match(d)
    if m:
        x0, y, r = float(m.group(1)), float(m.group(2)), float(m.group(3))
        cx = x0 + r
        k = 0.5522847498 * r
        pts = [(cx - r, y), (cx, y + r), (cx + r, y), (cx, y - r), (cx - r, y)]
        ctl = [((cx - r, y + k), (cx - k, y + r)), ((cx + k, y + r), (cx + r, y + k)),
               ((cx + r, y - k), (cx + k, y - r)), ((cx - k, y - r), (cx - r, y - k))]
        d = 'M%s %s' % (fmt2(pts[0][0]), fmt2(pts[0][1]))
        for i in range(4):
            (a, b), (c, e) = ctl[i]
            d += 'C%s %s %s %s %s %s' % (fmt2(a), fmt2(b), fmt2(c), fmt2(e), fmt2(pts[i + 1][0]), fmt2(pts[i + 1][1]))
        d += 'Z'
    if not PROFILE.match(d):
        sys.exit('导出路径超出 M/Q/C/Z 的轮廓：%s…' % d[:60])
    return d


def svg_text(mark, paths):
    w, h = mark.grid
    body = ''.join('<path d="%s"/>' % export_path(p) for p in paths)
    return ('<svg xmlns="http://www.w3.org/2000/svg" width="%d" height="%d" viewBox="0 0 %d %d">'
            '<g fill="#000000">%s</g></svg>\n') % (w, h, w, h, body)


def xcode_json(obj):
    """Xcode 写 Contents.json 的样子（键排序、两格缩进、「 : 」），在 Xcode 里打开也不会改写出一份差异。"""
    return json.dumps(obj, indent=2, separators=(',', ' : '), sort_keys=True) + '\n'


XCODE_INFO = {'author': 'xcode', 'version': 1}


def imageset_contents(mark):
    return xcode_json({
        'images': [{'filename': mark.name + '.svg', 'idiom': 'universal'}],
        'info': XCODE_INFO,
        'properties': {'preserves-vector-representation': True, 'template-rendering-intent': 'template'},
    })


def registry_text(entries):
    lines = ['    ' + json.dumps(e, sort_keys=True) for e in entries]
    return ('{\n  "generator": "tools/notebook-icons/build.py",\n'
            '  "note": "生成物，不要手改；改记号改 marks_*.py 再运行 build.py",\n'
            '  "marks": [\n' + ',\n'.join(lines) + '\n  ]\n}\n')


def color_files():
    """颜色令牌的生成物（D-UI-10 第 20 条）：`NotebookColor/` 文件夹（带 provides-namespace，资产名 `NotebookColor/<name>`）里
    每个令牌一个 colorset，外加目录根上的 `AccentColor.colorset`（= tokens.json 的 accent 令牌，app 的全局强调色）。"""
    try:
        table = colors.load(os.path.join(ROOT, TOKENS))
    except colors.ColorError as error:
        sys.exit('tokens.json：%s' % error)
    files = {COLOR_FOLDER + '/Contents.json': xcode_json({'info': XCODE_INFO, 'properties': {'provides-namespace': True}})}
    for token in table['tokens']:
        files['%s/%s.colorset/Contents.json' % (COLOR_FOLDER, token['name'])] = colors.colorset(token, xcode_json, XCODE_INFO)
    accent = next(t for t in table['tokens'] if t['name'] == table['accent'])
    files[ACCENT] = colors.colorset(accent, xcode_json, XCODE_INFO)
    return files


def expected_files(marks):
    """仓库里应有的全部生成物：相对仓库根的路径 → 内容（UTF-8 文本）。资产目录 `Shared/Notebook.xcassets` 整个归生成器。"""
    files = {
        CATALOG + '/Contents.json': xcode_json({'info': XCODE_INFO}),
        FOLDER + '/Contents.json': xcode_json({'info': XCODE_INFO, 'properties': {'provides-namespace': True}}),
    }
    files.update(color_files())
    try:
        files.update(cardedge.files(ROOT))
    except cardedge.EdgeError as error:
        sys.exit('card-edge tables: %s' % error)
    entries = []
    for mark in marks:
        paths, seeds = render(mark)
        base = '%s/%s.imageset/' % (FOLDER, mark.name)
        files[base + mark.name + '.svg'] = svg_text(mark, paths)
        files[base + 'Contents.json'] = imageset_contents(mark)
        entries.append({'name': mark.name, 'group': mark.group, 'grid': list(mark.grid), 'scale': mark.scale,
                        'targets': list(mark.targets), 'origin': mark.origin, 'strokes': len(paths), 'seeds': seeds})
    files[REGISTRY] = registry_text(entries)
    return files


def files_on_disk_under(folder):
    found = {}
    base = os.path.join(ROOT, folder)
    for dirpath, dirnames, filenames in os.walk(base):
        for name in filenames:
            if name.startswith('.'):
                continue  # Mac 的 Finder 留下的 .DS_Store 之类（.gitignore 挡在仓库外）
            full = os.path.join(dirpath, name)
            found[os.path.relpath(full, ROOT).replace(os.sep, '/')] = full
    return found


def read(path):
    with open(os.path.join(ROOT, path), 'rb') as f:
        return f.read()


def write_catalog(marks):
    expected = expected_files(marks)
    changed = 0
    for path, text in sorted(expected.items()):
        data = text.encode('utf-8')
        full = os.path.join(ROOT, path)
        if os.path.exists(full) and read(path) == data:
            continue
        os.makedirs(os.path.dirname(full), exist_ok=True)
        with open(full, 'wb') as f:
            f.write(data)
        changed += 1
    # 资产目录整个归生成器：不在登记里的 imageset、colorset 与零散文件一律删掉（不留死资产）。
    removed = 0
    for path, full in sorted(files_on_disk_under(CATALOG).items()):
        if path not in expected:
            os.remove(full)
            removed += 1
    # 自底向上删掉删空了的文件夹（只剩 Finder 的隐藏文件也算空）。
    for dirpath, _, _ in os.walk(os.path.join(ROOT, CATALOG), topdown=False):
        if not any(not n.startswith('.') for n in os.listdir(dirpath)):
            shutil.rmtree(dirpath)
            removed += 1
    colorsets = sum(1 for p in expected if p.endswith('.colorset/Contents.json'))
    print('%d 个记号、%d 个 colorset；写了 %d 个文件，删了 %d 项（%s、%s）' % (len(marks), colorsets, changed, removed, CATALOG, REGISTRY))


def check_catalog(marks):
    expected = expected_files(marks)
    problems = []
    for path, text in sorted(expected.items()):
        full = os.path.join(ROOT, path)
        if not os.path.exists(full):
            problems.append('缺：' + path)
        elif read(path) != text.encode('utf-8'):
            problems.append('不同：' + path)
    for path in sorted(files_on_disk_under(CATALOG)):
        if path not in expected:
            problems.append('多出：' + path)
    if problems:
        print('notebook-icons --check：生成物与仓库不一致（%d 处）。导出物不手改；改 marks_*.py 或 tokens.json 后运行 python3 tools/notebook-icons/build.py' % len(problems))
        for p in problems[:40]:
            print('  ' + p)
        return 1
    colorsets = sum(1 for p in expected if p.endswith('.colorset/Contents.json'))
    print('notebook-icons --check：%d 个记号、%d 个 colorset、the card-edge tables，生成物与仓库逐字节相同' % (len(marks), colorsets))
    return 0


# ---------------------------------------------------------------- 与样稿对照

# 样稿 JSON：文件 → 画法出处的名字。onboarding/nb-paths.json 是 home 那份的拷贝（逐字节相同），也一并核对。
MOCK_FILES = (
    ('home/nb-paths.json', 'home'),
    ('onboarding/nb-paths.json', 'onboarding'),
    ('onboarding/onb-paths.json', 'onboarding'),
    ('dark/paths.json', 'night'),
    ('focus/paths.json', 'focus'),
    ('store/paths.json', 'store'),
)
# 记号所在的节 → 资产名。
SECTIONS = {'icons': lambda k: k, 'figs': lambda k: 'figure-' + k, 'extra': lambda k: k}
# 不是记号的节：专注样稿的山脊中心线、深色样稿的折线采样、store 样稿的新记号名单。
DATA_SECTIONS = ('hill', 'lines', 'new')
# 样稿里有、但不导出的记号（场景占位归画师；铅笔箭头在场景或图表的绝对坐标里；arrow-tap 因 A1 作废）。
NOT_EXPORTED = {
    'hill': '场景占位（画面归画师）', 'walker': '场景占位', 'rock': '场景占位', 'sitter': '场景占位', 'runner': '场景占位',
    'hill-dash': '场景占位', 'hill-steep': '场景占位', 'hill-ground': '场景占位', 'head-ring': '场景占位',
    'arrow': '图表绝对坐标里的铅笔箭头（图表笔记若留下再按归一化记号重画）', 'arrow-low': '同 arrow',
    'arrow-slope': '巡览页场景坐标里的铅笔箭头', 'arrow-sky': '同 arrow-slope',
    'arrow-tap': 'A1 删掉了单击画面开始专注，这个标注作废',
    'body-age': 'the backpack: body age wears the heart since 25 December 2026 (D-UI-25)',
}
# 已裁定的不同（D-UI-10 第 19 条；地图 C1、C2）：样稿里的另一版画法不导出。
FACES = 'the five answers are plain faces since 25 December 2026 (marks_figures.py), not the mock-up\'s five hikers'
DECIDED = {
    ('focus/paths.json', 'icons', 'check'): 'C1：check 取引导 / 设置那一版（seed 331），不取专注样稿的 seed 551',
    ('dark/paths.json', 'icons', 'check'): 'C1：check 取 seed 331，不取深色样稿的 seed 181',
    ('onboarding/onb-paths.json', 'icons', 'walk'): 'C2：walk 取专注样稿的主角，不取引导样稿的火柴人',
    ('onboarding/onb-paths.json', 'icons', 'run'): 'C2：run 取专注样稿的主角（头带），不取引导样稿的火柴人',
    ('focus/paths.json', 'icons', 'end'): 'the stop square is filled since 25 December 2026 (marks_session.py): the outline read as a tick box',
    ('focus/paths.json', 'figs', 'rate-drag'): FACES,
    ('focus/paths.json', 'figs', 'rate-tired'): FACES,
    ('focus/paths.json', 'figs', 'rate-okay'): FACES,
    ('focus/paths.json', 'figs', 'rate-good'): FACES,
    ('focus/paths.json', 'figs', 'rate-full'): FACES,
}


def verify_mocks(marks):
    rendered = {m.name: render(m)[0] for m in marks}
    seen = set()
    errors = []
    decided_hits = set()
    for rel, origin in MOCK_FILES:
        with open(os.path.join(ROOT, MOCKS, rel), encoding='utf-8') as f:
            mock = json.load(f)
        same = 0
        for section, table in sorted(mock.items()):
            if section in DATA_SECTIONS:
                continue
            if section not in SECTIONS:
                errors.append('%s：不认识的节 %s' % (rel, section))
                continue
            for key, paths in sorted(table.items()):
                name = SECTIONS[section](key)
                if key in NOT_EXPORTED and section != 'figs':
                    if name in rendered:
                        errors.append('%s：%s 列为不导出，却又登记了' % (rel, key))
                    continue
                if name not in rendered:
                    errors.append('%s：%s/%s 既没登记、也没列为不导出' % (rel, section, key))
                    continue
                seen.add(name)
                decision = DECIDED.get((rel, section, key))
                if rendered[name] == paths:
                    if decision:
                        errors.append('%s：%s/%s 已经相同，DECIDED 里那条过时了' % (rel, section, key))
                    same += 1
                elif decision:
                    decided_hits.add((rel, section, key))
                    print('  已裁定的不同  %-28s %-12s %s' % (rel, key, decision))
                else:
                    errors.append('%s：%s/%s 与生成器不同（%d 笔 vs %d 笔）' % (rel, section, key, len(paths), len(rendered[name])))
        print('  %-28s %3d 个记号逐字相同' % (rel, same))
    for key in sorted(set(DECIDED) - decided_hits):
        errors.append('DECIDED 里的 %s 在样稿里找不到' % (key,))
    without_json = set(m.name for m in marks if m.origin in ORIGINS_WITHOUT_MOCK_JSON)
    for name in sorted(set(rendered) - seen - without_json):
        errors.append('%s 没出现在任何样稿里' % name)
    for name in sorted(without_json & seen):
        errors.append('%s 的出处没有样稿 JSON，却在样稿 JSON 里找到了' % name)
    if errors:
        print('notebook-icons --verify-mocks：%d 处问题' % len(errors))
        for e in errors:
            print('  ' + e)
        return 1
    print('notebook-icons --verify-mocks：%d 个记号与样稿逐字相同（除上面已裁定的 %d 处；另有 %d 个出自没有 JSON 的样稿：%s）'
          % (len(rendered) - len(without_json), len(decided_hits), len(without_json), ', '.join(sorted(without_json))))
    return 0


# ---------------------------------------------------------------- 对照表

def write_preview(marks, out):
    cells = []
    for mark in marks:
        paths, _ = render(mark)
        w, h = mark.grid
        svg = svg_text(mark, paths).replace('fill="#000000"', 'fill="currentColor"').strip()
        big = svg.replace('width="%d" height="%d"' % (w, h), 'width="%d" height="%d"' % (96, round(96 * h / w)), 1)
        small = svg.replace('width="%d" height="%d"' % (w, h), 'width="%d" height="%d"' % (24, round(24 * h / w)), 1)
        cells.append('<figure><div class="big">%s</div><div class="small">%s</div><figcaption>%s<br><small>%s · %d×%d · %s</small>'
                     '</figcaption></figure>' % (big, small, html.escape(mark.name), mark.group, w, h, '+'.join(mark.targets)))
    page = ('<!doctype html><meta charset="utf-8"><title>notebook-icons</title><style>'
            'body{background:#F4F5F1;color:#262C38;font:14px system-ui;margin:24px}'
            'main{display:grid;grid-template-columns:repeat(auto-fill,minmax(150px,1fr));gap:16px}'
            'figure{margin:0;padding:10px;background:#FAFAF7;border:1px solid #CDD3DD}'
            '.big{background-image:linear-gradient(rgba(111,127,166,.15) 1px,transparent 1px),'
            'linear-gradient(90deg,rgba(111,127,166,.15) 1px,transparent 1px);background-size:12px 12px;display:inline-block}'
            '.small{display:inline-block;margin-left:10px;vertical-align:bottom}'
            'figcaption{margin-top:6px}small{color:#646C7E}</style>'
            '<h1>notebook-icons · %d</h1><main>%s</main>\n') % (len(marks), ''.join(cells))
    with open(out, 'w', encoding='utf-8') as f:
        f.write(page)
    print('对照表：%s（%d 个记号）' % (out, len(marks)))


def main():
    parser = argparse.ArgumentParser(description='Field Notebook 图标与小人的生成器')
    mode = parser.add_mutually_exclusive_group()
    mode.add_argument('--check', action='store_true', help='与仓库里的生成物逐字节比较，不写文件')
    mode.add_argument('--verify-mocks', action='store_true', help='与样稿 JSON 逐字比较路径')
    mode.add_argument('--preview', metavar='OUT', help='写一份对照表 HTML（放 scratch，不进仓库）')
    args = parser.parse_args()
    marks = registered_marks()
    if args.check:
        return check_catalog(marks)
    if args.verify_mocks:
        return verify_mocks(marks)
    if args.preview:
        write_preview(marks, args.preview)
        return 0
    write_catalog(marks)
    return 0


if __name__ == '__main__':
    sys.exit(main())
