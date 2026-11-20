"""Builds index.html, one self-contained file, from src/template.html and the app's own assets.

    python3 docs/specs/ui-mocks/paywall-v2/build.py

Inlines, as data URIs: the app's fonts (Shared/Fonts, App/Fonts via product-v3/a, subset to Latin as WOFF2 when fontTools is
installed, else whole), the stand-in washes and the figure from product-v3/a, the app's notebook marks
(Shared/Notebook.xcassets/Notebook/*.svg) as an SVG sprite, the paper grain and the app icon. Nothing is generated or drawn
here; the template holds every word and layout.
"""
import base64
import io
import re
import subprocess
import sys
from pathlib import Path

from PIL import Image

HERE = Path(__file__).resolve().parent
ROOT = HERE.parents[3]
V3 = ROOT / "docs/specs/ui-mocks/product-v3/a"
MARKS = ROOT / "Shared/Notebook.xcassets/Notebook"

FONTS = [  # (family, weight, file)
    ("Alegreya Sans", 400, "AlegreyaSans-Regular.ttf"),
    ("Alegreya Sans", 500, "AlegreyaSans-Medium.ttf"),
    ("Alegreya Sans SC", 500, "AlegreyaSansSC-Medium.ttf"),
    ("Reddit Mono", 300, "RedditMono-Light.ttf"),
    ("Reddit Mono", 400, "RedditMono-Regular.ttf"),
]
# Latin, Latin-1, general punctuation, currency, arrows and a few symbols: every Latin glyph the template prints.
UNICODES = "U+0020-007E,U+00A0-00FF,U+0131,U+0152-0153,U+02C6,U+02DA,U+02DC,U+2000-206F,U+20AC,U+2122,U+2190-2193,U+2212,U+2215,U+2713"
MARK_NAMES = ["tag", "calendar", "pause", "card", "moon", "slope", "weather-clear", "bell", "focus", "phone", "check", "close",
              "chevron", "back", "globe", "link", "info", "person", "page", "check-in", "lock", "settings"]


def b64(data: bytes, mime: str) -> str:
    return f"data:{mime};base64,{base64.b64encode(data).decode()}"


def font_face(family: str, weight: int, name: str) -> str:
    src = V3 / name
    try:
        from fontTools import subset  # noqa: F401
        from fontTools.subset import Options, Subsetter, parse_unicodes
        from fontTools.ttLib import TTFont

        opts = Options()
        opts.flavor = "woff2"
        opts.layout_features = ["kern", "liga", "smcp", "c2sc", "tnum", "lnum", "pnum", "case"]
        font = TTFont(src)
        sub = Subsetter(opts)
        sub.populate(unicodes=parse_unicodes(UNICODES))
        sub.subset(font)
        buf = io.BytesIO()
        font.flavor = "woff2"
        font.save(buf)
        url, fmt = b64(buf.getvalue(), "font/woff2"), "woff2"
    except ImportError:
        url, fmt = b64(src.read_bytes(), "font/ttf"), "truetype"
    return f'@font-face {{ font-family: "{family}"; src: url({url}) format("{fmt}"); font-weight: {weight}; font-display: block; }}'


def jpeg(path: Path, quality: int = 84, size=None) -> str:
    im = Image.open(path).convert("RGB")
    if size:
        im = im.resize(size, Image.LANCZOS)
    buf = io.BytesIO()
    im.save(buf, "JPEG", quality=quality, optimize=True, progressive=True)
    return b64(buf.getvalue(), "image/jpeg")


def png(path: Path, size=None) -> str:
    im = Image.open(path)
    if size:
        im = im.resize(size, Image.LANCZOS)
    buf = io.BytesIO()
    im.save(buf, "PNG", optimize=True)
    data = buf.getvalue()
    try:  # smaller when pngquant is installed; the look is unchanged at these sizes
        out = subprocess.run(["pngquant", "--quality=70-95", "--speed=1", "-"], input=data, capture_output=True, check=True).stdout
        if out and len(out) < len(data):
            data = out
    except (OSError, subprocess.CalledProcessError):
        pass
    return b64(data, "image/png")


def mark_symbol(name: str) -> str:
    svg = (MARKS / f"{name}.imageset" / f"{name}.svg").read_text()
    view = re.search(r'viewBox="([^"]+)"', svg).group(1)
    inner = re.search(r"<svg[^>]*>(.*)</svg>", svg, re.S).group(1)
    inner = inner.replace('fill="#000000"', 'fill="currentColor"')
    return f'<symbol id="m-{name}" viewBox="{view}">{inner}</symbol>'


def main() -> None:
    images = {
        "sky": jpeg(V3 / "watercolor-sky-clear.png"),
        "hill": jpeg(V3 / "watercolor-hill.png"),
        "sun": png(V3 / "watercolor-sun.png", (240, 240)),
        "fig-stand": png(V3 / "fig-middle-stand.png"),
        "fig-walk": png(V3 / "fig-middle-walk.png"),
        "icon": jpeg(ROOT / "App/Assets.xcassets/AppIcon.appiconset/AppIcon-1024.png", 86, (192, 192)),
        "grain": png(ROOT / "App/Assets.xcassets/paper-grain.imageset/paper-grain-light@2x.png"),
    }
    page = (HERE / "src/template.html").read_text()
    page = page.replace("/*@FONTS@*/", "\n".join(font_face(*f) for f in FONTS))
    page = page.replace("<!--@MARKS@-->", "".join(mark_symbol(n) for n in MARK_NAMES))
    for key, url in images.items():
        page = page.replace(f"@IMG:{key}@", url)
    left = re.findall(r"@IMG:[a-z-]+@", page)
    if left:
        sys.exit(f"unknown images in the template: {left}")
    (HERE / "index.html").write_text(page)
    print(f"index.html: {len(page.encode()) / 1024:.0f} KB")


if __name__ == "__main__":
    main()
