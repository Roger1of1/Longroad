"""Field Notebook 的颜色令牌 → Xcode 的 colorset（D-UI-9；D-UI-10 第 20 条）。由 build.py 调用，只用标准库。

令牌表是 tokens.json（唯一来源）。每个令牌一个 `<name>.colorset`：任意外观（浅色）+ 深色两条；表里给了 `lightHigh` / `darkHigh`
的，再加「增强对比度」的两条。另把 `accent` 指向的令牌复制成目录根上的 `AccentColor.colorset`（app 的全局强调色）。
颜色写法与样稿 CSS 一致：`#RRGGBB` 或 `rgba(r,g,b,a)`（0–255 的整数通道、0–1 的不透明度，最多三位小数）。
"""
import json
import re

HEX = re.compile(r'^#([0-9A-F]{2})([0-9A-F]{2})([0-9A-F]{2})$')
RGBA = re.compile(r'^rgba\((\d{1,3}),(\d{1,3}),(\d{1,3}),(0(?:\.\d{1,3})?|1(?:\.0{1,3})?)\)$')
NAME = re.compile(r'^[a-z]+(-[a-z0-9]+)*$')
KEYS = {'name', 'light', 'dark', 'lightHigh', 'darkHigh', 'css', 'role', 'why'}
REQUIRED = ('name', 'light', 'dark', 'css', 'role')


class ColorError(Exception):
    pass


def parse(value):
    """颜色字串 → (r, g, b, alpha)：通道是 0–255 的整数，alpha 是 0–1 的小数（写出时按三位小数）。"""
    m = HEX.match(value)
    if m:
        return tuple(int(g, 16) for g in m.groups()) + (1.0,)
    m = RGBA.match(value)
    if m:
        r, g, b = (int(x) for x in m.groups()[:3])
        if max(r, g, b) > 255:
            raise ColorError('通道超出 0–255：%s' % value)
        return (r, g, b, float(m.group(4)))
    raise ColorError('颜色写法只许 #RRGGBB（大写）或 rgba(r,g,b,a)：%s' % value)


def load(path):
    with open(path, encoding='utf-8') as f:
        table = json.load(f)
    tokens = table.get('tokens')
    if not isinstance(tokens, list) or not tokens:
        raise ColorError('tokens.json 没有 tokens')
    names = []
    for token in tokens:
        unknown = set(token) - KEYS
        missing = [k for k in REQUIRED if not token.get(k)]
        if unknown or missing:
            raise ColorError('令牌 %s：多出的键 %s、缺的键 %s' % (token.get('name'), sorted(unknown), missing))
        if not NAME.match(token['name']):
            raise ColorError('令牌名只许小写字母、数字与连字符：%s' % token['name'])
        if ('lightHigh' in token) != ('darkHigh' in token):
            raise ColorError('令牌 %s：增强对比度要浅、深两条一起给' % token['name'])
        for key in ('light', 'dark', 'lightHigh', 'darkHigh'):
            if key in token:
                parse(token[key])
        names.append(token['name'])
    duplicates = sorted(set(n for n in names if names.count(n) > 1))
    if duplicates:
        raise ColorError('令牌重名：%s' % ', '.join(duplicates))
    if table.get('accent') not in names:
        raise ColorError('accent 要指向一个令牌：%s' % table.get('accent'))
    return table


def components(value):
    r, g, b, a = parse(value)
    return {'alpha': '%.3f' % a, 'blue': '0x%02X' % b, 'green': '0x%02X' % g, 'red': '0x%02X' % r}


DARK = {'appearance': 'luminosity', 'value': 'dark'}
HIGH = {'appearance': 'contrast', 'value': 'high'}


def entry(value, appearances):
    item = {'color': {'color-space': 'srgb', 'components': components(value)}, 'idiom': 'universal'}
    if appearances:
        item['appearances'] = appearances
    return item


def colorset(token, xcode_json, info):
    """Xcode 写 colorset 的样子：任意（浅色）、深色，再按需要加增强对比度的浅、深两条。"""
    colors = [entry(token['light'], []), entry(token['dark'], [DARK])]
    if 'lightHigh' in token:
        colors += [entry(token['lightHigh'], [HIGH]), entry(token['darkHigh'], [DARK, HIGH])]
    return xcode_json({'colors': colors, 'info': info})
