#!/usr/bin/env python3
"""把 macOS 正式回放的生成段拼回 docs/replay-results.md。

artifact 下载被云端代理挡（403），所以正式回放的节是从 job 日志里 `git diff -- docs/replay-results.md` 的输出抽出来的
（去掉 diff 的 `+` 前缀，从 `<!-- replay-results-…:begin` 一行到同名 `:end -->` 一行，含两行标记），每节存成一个文件。

用法：tools/replay-fold.py <文档> <节文件>...

与 `ReplayReport.embed` 同一规则：文档里有这一节的标记就替换两个标记之间（含标记）的内容；没有就追加在末尾
（文档以换行结尾时空一行再接），别的节不动。抽出来的节要逐字等于 CLI 的输出——拼回之后与 Linux 预览逐数比一遍（`docs/replay-previews-linux.md`）。
"""
import re
import sys


def fold(document: str, section: str) -> tuple[str, str, bool]:
    section = section.strip('\n')
    first = section.split('\n', 1)[0]
    match = re.match(r'<!-- (replay-results[^:]*):begin', first)
    if not match:
        raise ValueError('第一行不是 begin 标记')
    name = match.group(1)
    end_marker = f'<!-- {name}:end -->'
    if not section.endswith(end_marker):
        raise ValueError(f'{name}：最后一行不是 end 标记')
    begin = document.find(f'<!-- {name}:begin')
    end = document.find(end_marker, begin) if begin >= 0 else -1
    if begin >= 0 and end >= 0:
        return document[:begin] + section + document[end + len(end_marker):], name, True
    separator = '\n' if document.endswith('\n') else '\n\n'
    return document + separator + section + '\n', name, False


def main() -> None:
    if len(sys.argv) < 3:
        sys.exit(__doc__)
    path = sys.argv[1]
    document = open(path, encoding='utf-8').read()
    for section_path in sys.argv[2:]:
        section = open(section_path, encoding='utf-8').read()
        try:
            document, name, replaced = fold(document, section)
        except ValueError as error:
            sys.exit(f'{section_path}：{error}')
        lines = section.strip('\n').count('\n') + 1
        print(f'{name}：{"已替换" if replaced else "已追加"}（{lines} 行）')
    open(path, 'w', encoding='utf-8').write(document)


if __name__ == '__main__':
    main()
