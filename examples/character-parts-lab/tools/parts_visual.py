#!/usr/bin/env python3
"""Picture guides for the illustrator's parts brief (step 2): one idea per image, every part name beside a picture.

    python3 examples/character-parts-lab/tools/parts_visual.py [out_dir] [--only 03,07]

Writes PNGs (about 1400 px wide, at most 450 KB each) to out_dir, by default docs/ui-artist/parts-v2/visual/. The brief they
illustrate is docs/ui-artist/step2-parts-v2.html (Chinese, for the illustrator) and docs/ui-artist/parts-v2-spec.md (the team's
version); the numbers here come from the same measures (tools/parts_audit.py).

    01a, 01b  the 20 parts on the figure (legs and arms; body and head), numbered, with their layer names and what to do
    02        a card per part          03  the torso split into chest and pelvis      04  the far limbs, straightened, to lengthen
    05        how to draw a joint      06  lines to erase on covered ends              07  the 15 pivot dots
    08        the hands to draw        09  the eyes and mouths to draw                 10  the near shoulder cap
    11        the layer order, as Procreate's layer panel shows it

Inputs: the illustrator's first PSD cut into 20 parts (art/*.png, cropped to each part's box), art/parts.json (the boxes, in PSD
pixels on a 2571 x 1668 canvas), art/landmarks.json (the joints) and the rig's draw order (lab/rig.js, PARTS; parts_audit.ORDER).

Only her art and plain diagram shapes (lines, circles, arrows, tints). Emoji appear only as small hand-gesture and face references,
labelled as references. Everything is drawn at twice the size and scaled down, so lines and circles are smooth.

Build-time tool: Pillow and NumPy (never shipped).
"""
import json
import math
import sys
from pathlib import Path

import numpy as np
from PIL import Image, ImageDraw, ImageFilter, ImageFont

sys.path.insert(0, str(Path(__file__).resolve().parent))
import parts_audit as audit  # noqa: E402  (ORDER, BONES, pivots_v2, erode, lum)

ROOT = Path(__file__).resolve().parents[1]
REPO = ROOT.parents[1]
ART = ROOT / "art"
OUT = REPO / "docs" / "ui-artist" / "parts-v2" / "visual"

K = 2                      # drawn at K x, saved at 1 x
MAX_BYTES = 450 * 1000     # bytes

PAPER = (247, 244, 238)
INK = (63, 71, 86)
MUTED = (115, 122, 140)
LINE = (217, 211, 199)
CARD = (239, 235, 227)
WHITE = (255, 255, 255)
BLUE = (47, 90, 168)       # pivots, diagram marks
RED = (214, 52, 44)        # problems
GREEN = (46, 140, 87)      # good / new
PIVOT = (20, 70, 230)      # "pure blue" pivot dots
OUTLINE = (72, 62, 52)     # the diagram's limb outlines

STATUS = {
    "keep": ("照旧", (138, 143, 153), "不用动"),
    "fix": ("小改", (47, 90, 168), "在原图上改一点"),
    "redraw": ("重画", (224, 122, 46), "这一块重新画"),
    "split": ("拆开", (214, 52, 44), "一块分成几块"),
    "new": ("新画", (46, 140, 87), "新加的一层"),
}
# The 20 parts in the brief's order (numbers ① to ⑳ in images 01 and 02): layer, Chinese name, status, note on the card
PARTS = [
    ("thigh_near", "近侧大腿", "fix", None),
    ("shin_near", "近侧小腿", "fix", None),
    ("shoe_near", "近侧鞋", "fix", None),
    ("thigh_far", "远侧大腿", "redraw", "加长：画到 272 像素"),
    ("shin_far", "远侧小腿", "redraw", "长度画到 216 像素"),
    ("shoe_far", "远侧鞋", "fix", None),
    ("uarm_near", "近侧上臂", "fix", None),
    ("farm_near", "近侧前臂", "fix", None),
    ("hand_near", "近侧手", "fix", "改名 hand_near.relaxed\n再加 5 种手"),
    ("uarm_far", "远侧上臂", "redraw", "加长：画到 201 像素"),
    ("farm_far", "远侧前臂", "redraw", "加长：画到 217 像素"),
    ("hand_far", "远侧手", "fix", "改名 hand_far.relaxed\n再加 2 种手"),
    ("torso", "毛衣（整个身体）", "split", "拆成 chest + pelvis"),
    ("neck", "脖子", "fix", None),
    ("face", "脸", "keep", "眉毛挪到这一层"),
    ("features", "五官（眼睛、嘴、眉毛）", "split", "拆成 eye.* + mouth.*"),
    ("eye_hi", "眼睛高光", "split", "并进 eye.open / eye.up"),
    ("hair", "头发", "keep", None),
    ("scarf_collar", "围巾领子", "keep", None),
    ("scarf_tail", "围巾尾巴", "keep", None),
]
NUM = {p[0]: i + 1 for i, p in enumerate(PARTS)}
ZH = {p[0]: p[1] for p in PARTS}
ST = {p[0]: p[2] for p in PARTS}
LIMBS = ["thigh_near", "shin_near", "shoe_near", "thigh_far", "shin_far", "shoe_far",
         "uarm_near", "farm_near", "hand_near", "uarm_far", "farm_far", "hand_far"]
BODY = ["torso", "neck", "face", "features", "eye_hi", "hair", "scarf_collar", "scarf_tail"]

FONTS = {
    "zh": ("/usr/share/fonts/truetype/wqy/wqy-zenhei.ttc", 0),
    "mono": ("/usr/share/fonts/truetype/jetbrains-mono/JetBrainsMono-Medium.ttf", 0),
    "monob": ("/usr/share/fonts/truetype/jetbrains-mono/JetBrainsMono-Bold.ttf", 0),
    "num": ("/usr/share/fonts/truetype/dejavu/DejaVuSans-Bold.ttf", 0),
    "emoji": ("/usr/share/fonts/truetype/noto/NotoColorEmoji.ttf", 0),
}
FALLBACK_MONO = "/usr/share/fonts/truetype/dejavu/DejaVuSansMono.ttf"
_fonts = {}


def font(kind, size):
    key = (kind, size)
    if key not in _fonts:
        path, index = FONTS[kind]
        try:
            _fonts[key] = ImageFont.truetype(path, size, index=index)
        except OSError:
            _fonts[key] = ImageFont.truetype(FALLBACK_MONO, size)
    return _fonts[key]


# ---------- The art ----------

def load_art():
    meta = json.loads((ART / "parts.json").read_text())
    lm = {k: np.array(v, float) for k, v in json.loads((ART / "landmarks.json").read_text()).items()}
    for s in ("N", "F"):
        d = lm["wrist" + s] - lm["elbow" + s]
        lm["hand" + s] = lm["wrist" + s] + d / np.linalg.norm(d) * 96.0
    lm["waist"] = lm["hip"] + 0.47 * (lm["neckBase"] - lm["hip"])   # where the rig splits the torso; about elbow height
    v2 = {name: to for _, name, _, to in audit.pivots_v2(lm)}
    lm["shoulderF_new"] = v2["shoulder_far"]
    parts = {}
    for n in audit.ORDER:
        x0, y0, x1, y1 = meta["parts"][n]["bbox"]
        parts[n] = {"bbox": (x0, y0, x1, y1), "im": Image.open(ART / f"{n}.png").convert("RGBA")}
    W, H = meta["canvas"]
    # Visible in the drawn pose: not under a part drawn later (bbox-local boolean masks)
    cover = np.zeros((H, W), bool)
    for n in reversed(audit.ORDER):
        x0, y0, x1, y1 = parts[n]["bbox"]
        a = np.array(parts[n]["im"])[..., 3] > 127
        parts[n]["vis"] = a & ~cover[y0:y1, x0:x1]
        cover[y0:y1, x0:x1] |= a
    return lm, parts, (W, H)


LM, PARTS_ART, CANVAS = None, None, None


def art():
    global LM, PARTS_ART, CANVAS
    if LM is None:
        LM, PARTS_ART, CANVAS = load_art()
    return LM, PARTS_ART, CANVAS


def lighten(im, keep):
    """The image faded towards the paper: keep = share of the original colour."""
    a = np.array(im).astype(np.float32)
    a[..., :3] = a[..., :3] * keep + np.array(PAPER, np.float32) * (1 - keep)
    return Image.fromarray(a.astype(np.uint8))


def composite(names=None, fade=(), keep=0.3, extra=None):
    """The figure in its drawn pose on a transparent PSD-sized canvas, in the rig's draw order; parts in `fade` faded."""
    lm, parts, (W, H) = art()
    out = Image.new("RGBA", (W, H), (0, 0, 0, 0))
    for n in audit.ORDER:
        if names is not None and n not in names:
            continue
        im = parts[n]["im"]
        if n in fade:
            im = lighten(im, keep)
        out.alpha_composite(im, parts[n]["bbox"][:2])
        if extra and n in extra:
            extra[n](out)
    return out


def mean_colour(n):
    a = np.array(art()[1][n]["im"]).astype(np.float32)
    m = a[..., 3] > 200
    return tuple(int(v) for v in a[m][:, :3].mean(0))


# ---------- Drawing at K x ----------

class Pic:
    """A picture drawn at K x; coordinates are in output (1 x) pixels."""

    def __init__(self, w, h, bg=PAPER):
        self.w, self.h = w, h
        self.im = Image.new("RGBA", (w * K, h * K), bg + (255,))
        self.d = ImageDraw.Draw(self.im)

    @staticmethod
    def p(xy):
        return (xy[0] * K, xy[1] * K)

    # Text
    def text(self, xy, s, size=30, color=INK, kind="zh", anchor="la", bold=False):
        f = font(kind, round(size * K))
        sw = K if bold else 0
        self.d.text(self.p(xy), s, font=f, fill=color + (255,), anchor=anchor, stroke_width=sw, stroke_fill=color + (255,))
        bb = self.d.textbbox(self.p(xy), s, font=f, anchor=anchor, stroke_width=sw)
        return tuple(v / K for v in bb)

    def tw(self, s, size=30, kind="zh", bold=False):
        f = font(kind, round(size * K))
        return self.d.textlength(s, font=f) / K + (2 if bold else 0)

    def lines(self, xy, rows, size=30, color=INK, gap=1.45, anchor="la", bold=False):
        """Several lines of text; returns the bottom y."""
        x, y = xy
        for r in rows:
            self.text((x, y), r, size, color, anchor=anchor, bold=bold)
            y += size * gap
        return y

    # Shapes
    def line(self, pts, color=INK, w=3, dash=None):
        pts = [self.p(q) for q in pts]
        if not dash:
            self.d.line(pts, fill=color + (255,), width=round(w * K), joint="curve")
            return
        on, off = dash[0] * K, dash[1] * K
        for a, b in zip(pts, pts[1:]):
            L = math.dist(a, b)
            if L == 0:
                continue
            ux, uy = (b[0] - a[0]) / L, (b[1] - a[1]) / L
            t = 0.0
            while t < L:
                t2 = min(L, t + on)
                self.d.line([(a[0] + ux * t, a[1] + uy * t), (a[0] + ux * t2, a[1] + uy * t2)], fill=color + (255,), width=round(w * K))
                t = t2 + off

    def circle(self, c, r, fill=None, outline=None, w=3, dash=None):
        x, y = c
        box = [(x - r) * K, (y - r) * K, (x + r) * K, (y + r) * K]
        if fill is not None:
            self.d.ellipse(box, fill=fill + (255,) if len(fill) == 3 else fill)
        if outline is not None:
            if dash:
                n = max(8, int(2 * math.pi * r / (dash[0] + dash[1])))
                seg = 360 / n
                on = seg * dash[0] / (dash[0] + dash[1])
                for k in range(n):
                    self.d.arc(box, k * seg, k * seg + on, fill=outline + (255,), width=round(w * K))
            else:
                self.d.ellipse(box, outline=outline + (255,), width=round(w * K))

    def ellipse(self, c, rx, ry, outline=RED, w=5):
        x, y = c
        self.d.ellipse([(x - rx) * K, (y - ry) * K, (x + rx) * K, (y + ry) * K], outline=outline + (255,), width=round(w * K))

    def rrect(self, box, r, fill=None, outline=None, w=2):
        x0, y0, x1, y1 = box
        self.d.rounded_rectangle([x0 * K, y0 * K, x1 * K, y1 * K], radius=r * K, fill=None if fill is None else fill + (255,),
                                 outline=None if outline is None else outline + (255,), width=round(w * K))

    def poly(self, pts, fill=None, outline=None, w=2):
        self.d.polygon([self.p(q) for q in pts], fill=None if fill is None else (fill + (255,) if len(fill) == 3 else fill),
                       outline=None if outline is None else outline + (255,), width=round(w * K))

    def arrow(self, a, b, color=INK, w=4, head=18, dash=None, both=False):
        ang = math.atan2(b[1] - a[1], b[0] - a[0])
        back = (b[0] - math.cos(ang) * head * 0.8, b[1] - math.sin(ang) * head * 0.8)
        a2 = a
        if both:
            a2 = (a[0] + math.cos(ang) * head * 0.8, a[1] + math.sin(ang) * head * 0.8)
        self.line([a2, back], color, w, dash)
        for tip, s in ((b, 1),) + (((a, -1),) if both else ()):
            t = ang if s > 0 else ang + math.pi
            p1 = (tip[0] - math.cos(t - 0.42) * head, tip[1] - math.sin(t - 0.42) * head)
            p2 = (tip[0] - math.cos(t + 0.42) * head, tip[1] - math.sin(t + 0.42) * head)
            self.poly([tip, p1, p2], fill=color)

    def dot(self, c, r=7, color=BLUE, ring=WHITE):
        if ring:
            self.circle(c, r + 2.5, fill=ring)
        self.circle(c, r, fill=color)

    # Images
    def paste(self, im, xy, scale=1.0):
        """Paste an RGBA image given at PSD (or any) resolution, scaled by `scale` in output px."""
        w, h = max(1, round(im.width * scale * K)), max(1, round(im.height * scale * K))
        self.im.alpha_composite(im.resize((w, h), Image.LANCZOS), (round(xy[0] * K), round(xy[1] * K)))
        return (xy[0], xy[1], xy[0] + w / K, xy[1] + h / K)

    def overlay(self, rgba_k, xy=(0, 0)):
        """Composite an RGBA image that is already at K x."""
        self.im.alpha_composite(rgba_k, (round(xy[0] * K), round(xy[1] * K)))

    # Label pieces
    def badge(self, c, n, color, r=19):
        self.circle(c, r + 2.5, fill=WHITE)
        self.circle(c, r, fill=color)
        self.text((c[0], c[1] + 1), str(n), round(r * 1.15), WHITE, kind="num", anchor="mm")

    def tag(self, xy, status, size=28, anchor="l", text=None):
        """A status pill; xy is its left (or right) middle. Returns its box."""
        word, col, _ = STATUS[status]
        word = text or word
        w = self.tw(word, size) + size * 0.9
        h = size * 1.45
        x = xy[0] if anchor == "l" else xy[0] - w
        y = xy[1] - h / 2
        self.rrect((x, y, x + w, y + h), h / 2, fill=col)
        self.text((x + w / 2, xy[1] + 1), word, size, WHITE, anchor="mm")
        return (x, y, x + w, y + h)

    def mono(self, xy, s, size=28, anchor="l", color=INK):
        """A layer name in a monospace box; xy is its left (or right) middle. Returns its box."""
        w = self.tw(s, size, "mono") + size * 0.7
        h = size * 1.45
        x = xy[0] if anchor == "l" else xy[0] - w
        y = xy[1] - h / 2
        self.rrect((x, y, x + w, y + h), 7, fill=CARD, outline=LINE, w=2)
        self.text((x + size * 0.35, xy[1]), s, size, color, kind="mono", anchor="lm")
        return (x, y, x + w, y + h)

    def row(self, xy, items, anchor="l", gap=12):
        """A row of label pieces, vertically centred on xy[1]: ("badge", n, colour) ("zh", text[, size, colour, bold])
        ("mono", text[, size]) ("tag", status[, text]). anchor "r" right-aligns the row at xy[0]. Returns its box."""
        widths = []
        for it in items:
            k = it[0]
            if k == "badge":
                widths.append(44)
            elif k == "zh":
                widths.append(self.tw(it[1], it[2] if len(it) > 2 else 30, bold=len(it) > 4 and it[4]))
            elif k == "mono":
                sz = it[2] if len(it) > 2 else 28
                widths.append(self.tw(it[1], sz, "mono") + sz * 0.7)
            elif k == "tag":
                widths.append(self.tw(it[2] if len(it) > 2 else STATUS[it[1]][0], 28) + 28 * 0.9)
        total = sum(widths) + gap * (len(items) - 1)
        x = xy[0] if anchor == "l" else xy[0] - total
        y = xy[1]
        top, bottom = y, y
        for it, w in zip(items, widths):
            k = it[0]
            if k == "badge":
                self.badge((x + 22, y), it[1], it[2])
                top, bottom = min(top, y - 22), max(bottom, y + 22)
            elif k == "zh":
                sz = it[2] if len(it) > 2 else 30
                col = it[3] if len(it) > 3 else INK
                self.text((x, y), it[1], sz, col, anchor="lm", bold=len(it) > 4 and it[4])
                top, bottom = min(top, y - sz * 0.7), max(bottom, y + sz * 0.7)
            elif k == "mono":
                b = self.mono((x, y), it[1], it[2] if len(it) > 2 else 28)
                top, bottom = min(top, b[1]), max(bottom, b[3])
            elif k == "tag":
                b = self.tag((x, y), it[1], text=it[2] if len(it) > 2 else None)
                top, bottom = min(top, b[1]), max(bottom, b[3])
            x += w + gap
        return (x - total - gap if anchor == "l" else xy[0] - total, top, (xy[0] + total) if anchor == "l" else xy[0], bottom)

    def title(self, s, sub=None, y=34):
        self.text((48, y), s, 46, INK, bold=True)
        if sub:
            self.text((48, y + 66), sub, 28, MUTED)

    def save(self, out, name):
        """Full colour if it fits in MAX_BYTES; otherwise a 256-colour palette that keeps the diagram colours exact."""
        im = self.im.resize((self.w, self.h), Image.LANCZOS).convert("RGB")
        path = out / name
        im.save(path, optimize=True)
        how = "rgb"
        if path.stat().st_size > MAX_BYTES:
            fixed = [PAPER, INK, MUTED, LINE, CARD, WHITE, BLUE, RED, GREEN, PIVOT, OUTLINE] + [v[1] for v in STATUS.values()]
            fixed = list(dict.fromkeys(fixed))
            for dither in (Image.Dither.NONE, Image.Dither.FLOYDSTEINBERG):
                base = im.quantize(256 - len(fixed), method=Image.Quantize.MEDIANCUT, kmeans=3)
                pal = base.getpalette()[: 3 * (256 - len(fixed))] + [c for col in fixed for c in col]
                pimg = Image.new("P", (1, 1))
                pimg.putpalette(pal)
                im.quantize(palette=pimg, dither=dither).save(path, optimize=True)
                how = "palette" + (" dithered" if dither == Image.Dither.FLOYDSTEINBERG else "")
                if path.stat().st_size <= MAX_BYTES:
                    break
        size = path.stat().st_size
        print(f"{path}  {self.w}x{self.h}  {size / 1000:.0f} KB  {how}")
        if size > MAX_BYTES:
            print(f"  warning: over {MAX_BYTES // 1000} KB")


def mask_layer(mask, scale, colour, alpha=255, ring=None, blur=0.6):
    """A boolean mask (PSD px) as an RGBA image at K x and `scale`: filled with colour, or only its inner ring `ring` px wide."""
    m = Image.fromarray((mask * 255).astype(np.uint8))
    w, h = max(1, round(m.width * scale * K)), max(1, round(m.height * scale * K))
    m = m.resize((w, h), Image.BILINEAR).point(lambda v: 255 if v > 127 else 0)
    if ring:
        pad = round(abs(ring) * K) + 2
        big = Image.new("L", (w + 2 * pad, h + 2 * pad), 0)
        big.paste(m, (pad, pad))
        if ring > 0:    # inside the mask
            er = big.filter(ImageFilter.MinFilter(2 * round(ring * K) + 1))
            m = Image.fromarray(np.clip(np.array(big).astype(int) - np.array(er).astype(int), 0, 255).astype(np.uint8)).crop((pad, pad, pad + w, pad + h))
        else:           # outside the mask (for tiny parts); the layer grows by pad on each side
            dl = big.filter(ImageFilter.MaxFilter(2 * round(-ring * K) + 1))
            m = Image.fromarray(np.clip(np.array(dl).astype(int) - np.array(big).astype(int), 0, 255).astype(np.uint8))
            w, h = m.size
    if blur:
        m = m.filter(ImageFilter.GaussianBlur(blur * K / 2))
    if alpha < 255:
        m = m.point(lambda v: v * alpha // 255)
    out = Image.new("RGBA", (w, h), colour + (0,))
    out.putalpha(m)
    return out


def pole(mask):
    """The point of a boolean mask farthest inside it (bbox-local x, y)."""
    m = Image.fromarray((mask * 255).astype(np.uint8))
    s = 1
    if max(m.size) > 200:
        s = 200 / max(m.size)
        m = m.resize((max(1, round(m.width * s)), max(1, round(m.height * s))), Image.BILINEAR).point(lambda v: 255 if v > 127 else 0)
    last = np.array(m) > 0
    cur = m
    while True:
        cur = cur.filter(ImageFilter.MinFilter(3))
        a = np.array(cur) > 0
        if not a.any():
            break
        last = a
    ys, xs = np.nonzero(last)
    cx, cy = xs.mean(), ys.mean()
    i = int(np.argmin((xs - cx) ** 2 + (ys - cy) ** 2))
    return (xs[i] / s, ys[i] / s)


def spread(items, top, bottom, gap=14):
    """Vertical places for labels: items have 'y' (wanted centre) and 'h'; sets 'ly' without overlaps, inside [top, bottom]."""
    items.sort(key=lambda it: it["y"])
    y = top
    for it in items:
        it["ly"] = max(it["y"], y + it["h"] / 2)
        y = it["ly"] + it["h"] / 2 + gap
    y = bottom
    for it in reversed(items):
        it["ly"] = min(it["ly"], y - it["h"] / 2)
        y = it["ly"] - it["h"] / 2 - gap
    return items


def legend(pic, y, x0=48, statuses=("keep", "fix", "redraw", "split", "new"), per_row=3):
    """The status colours, with what each means. Returns the bottom y."""
    x = x0
    n = 0
    for s in statuses:
        b = pic.tag((x, y), s)
        t = pic.text((b[2] + 10, y), STATUS[s][2], 28, INK, anchor="lm")
        x = t[2] + 44
        n += 1
        if n % per_row == 0 and s != statuses[-1]:
            x = x0
            y += 56
    return y + 30


def emoji(pic, c, s, size=96):
    """A colour emoji, centred on c, `size` px tall."""
    f = font("emoji", 109)
    tmp = Image.new("RGBA", (160, 160), (0, 0, 0, 0))
    ImageDraw.Draw(tmp).text((80, 80), s, font=f, embedded_color=True, anchor="mm")
    bb = tmp.getbbox()
    tmp = tmp.crop(bb)
    sc = size / max(tmp.width, tmp.height)
    pic.paste(tmp, (c[0] - tmp.width * sc / 2, c[1] - tmp.height * sc / 2), sc)


# ---------- 01: the parts map ----------

MAP_NAME = {"torso": "毛衣", "features": "五官"}   # short names on the map; the sheet (02) has the long ones
MAP_ANCHOR = {"features": (1030, 493), "eye_hi": (1018, 442), "face": (1042, 474), "hair": (975, 330), "neck": (938, 521),
              "scarf_collar": (842, 520)}
MAP_SIDE = {"limbs": {"L": ["uarm_near", "farm_near", "hand_near", "thigh_far", "shin_far", "shoe_far"]},
            "body": {"L": ["scarf_tail", "scarf_collar", "torso"]}}


def parts_map(out, which):
    """The figure, the chosen parts at full colour with a coloured outline of what shows of them, numbered labels on both
    sides with leader lines; the other parts faded."""
    lm, parts, _ = art()
    names = LIMBS if which == "limbs" else BODY
    if which == "limbs":
        x0, y0, x1, y1 = 548, 280, 1206, 1462
        S = 1.12
    else:
        x0, y0, x1, y1 = 548, 280, 1110, 1072
        S = 1.18
    colw = 300
    W = 1400
    fx = (W - (x1 - x0) * S) / 2
    fy = 150
    fh = (y1 - y0) * S
    H = round(fy + fh + 190)
    pic = Pic(W, H)
    sub = "（一）腿和手臂：12 块" if which == "limbs" else "（二）身体和头：8 块"
    pic.title("先认识这 20 块零件", sub)
    comp = composite(fade=[n for n in audit.ORDER if n not in names], keep=0.28).crop((x0, y0, x1, y1))
    pic.paste(comp, (fx, fy), S)
    P = lambda q: (fx + (q[0] - x0) * S, fy + (q[1] - y0) * S)
    # Outlines of what shows of each chosen part (outside the tiny ones, so the art stays visible)
    for n in names:
        bx0, by0, _, _ = parts[n]["bbox"]
        col = STATUS[ST[n]][1]
        tiny = parts[n]["vis"].sum() < 4000
        ring = mask_layer(parts[n]["vis"], S, col, ring=-2.5 if tiny else 3.2, blur=0.5)
        q = P((bx0, by0))
        if tiny:
            q = (q[0] - (round(2.5 * K) + 2) / K, q[1] - (round(2.5 * K) + 2) / K)
        pic.overlay(ring, q)
    items = []
    for n in names:
        bx0, by0, _, _ = parts[n]["bbox"]
        if n in MAP_ANCHOR:
            a = MAP_ANCHOR[n]
        else:
            px, py = pole(parts[n]["vis"])
            a = (bx0 + px, by0 + py)
        side = "L" if n in MAP_SIDE[which]["L"] else "R"
        items.append({"n": n, "a": P(a), "side": side, "y": P(a)[1], "h": 92})
    top, bottom = fy - 10, fy + fh
    for side in ("L", "R"):
        col_items = spread([it for it in items if it["side"] == side], top, bottom, gap=16)
        for it in col_items:
            n = it["n"]
            st = ST[n]
            colour = STATUS[st][1]
            ly = it["ly"]
            zh = MAP_NAME.get(n, ZH[n])
            if side == "L":
                xr = 48 + colw
                pic.row((xr, ly - 22), [("badge", NUM[n], colour), ("zh", zh, 30, INK), ("tag", st)], anchor="r", gap=10)
                pic.mono((xr, ly + 26), n, 28, anchor="r")
                start, elbow = (xr + 10, ly), (xr + 34, ly)
            else:
                xl = W - 48 - colw
                pic.row((xl, ly - 22), [("badge", NUM[n], colour), ("zh", zh, 30, INK), ("tag", st)], gap=10)
                pic.mono((xl + 54, ly + 26), n, 28)
                start, elbow = (xl - 10, ly), (xl - 34, ly)
            pic.line([start, elbow, it["a"]], colour, 3)
            pic.dot(it["a"], 4.5 if n in ("eye_hi", "features", "face") else 7, colour)
    legend(pic, H - 120, per_row=3)
    name = "01a-parts-map-legs-arms.png" if which == "limbs" else "01b-parts-map-body-head.png"
    pic.save(out, name)


# ---------- 02: the parts sheet ----------

def parts_sheet(out):
    lm, parts, _ = art()
    cols, cw, ch, gx, gy = 4, 318, 400, 12, 16
    W = 1400
    x0 = (W - cols * cw - (cols - 1) * gx) / 2
    top = 140
    rows = math.ceil(len(PARTS) / cols)
    H = top + rows * (ch + gy) + 150
    pic = Pic(W, H)
    pic.title("每一块零件和它的名字", "数字和图 01 一样；颜色 = 这次要做什么")
    for i, (n, zh, st, note) in enumerate(PARTS):
        r, c = divmod(i, cols)
        x, y = x0 + c * (cw + gx), top + r * (ch + gy)
        col = STATUS[st][1]
        pic.rrect((x, y, x + cw, y + ch), 16, fill=WHITE, outline=LINE, w=2)
        pic.rrect((x, y, x + cw, y + 8), 4, fill=col)
        # Name and status; a name's explanation in brackets goes to the note lines
        main, _, more = zh.partition("（")
        pic.badge((x + 30, y + 44), i + 1, col, r=18)
        pic.text((x + 56, y + 44), main, 30, INK, anchor="lm", bold=True)
        pic.tag((x + cw - 14, y + 44), st, anchor="r")
        # Image
        ia = (x + 14, y + 76, x + cw - 14, y + 276)
        im = parts[n]["im"]
        sc = min((ia[2] - ia[0] - 16) / im.width, (ia[3] - ia[1] - 16) / im.height, 2.4)
        pic.rrect(ia, 10, fill=(92, 98, 112) if n == "eye_hi" else CARD)   # the white highlight would not show on paper
        iw, ih = im.width * sc, im.height * sc
        pic.paste(im, ((ia[0] + ia[2]) / 2 - iw / 2, (ia[1] + ia[3]) / 2 - ih / 2), sc)
        # Layer name
        pic.mono((x + 14, y + 304), n, 28)
        rows_ = ([more.rstrip("）")] if more else []) + (note.split("\n") if note else [])
        for k, line in enumerate(rows_):
            arrow = note and k == (1 if more else 0)
            text = ("→ " if arrow else "") + line
            size = 26
            while pic.tw(text, size) > cw - 30 and size > 21:
                size -= 1
            pic.text((x + 16, y + 346 + k * 32), text, size, col if (arrow or (note and k > (1 if more else 0))) and st != "keep" else INK, anchor="lm")
    legend(pic, H - 120, x0=x0, per_row=3)
    pic.save(out, "02-parts-sheet.png")


# ---------- 03: the torso split ----------

def torso_split(out):
    lm, parts, _ = art()
    t = parts["torso"]
    bx0, by0, bx1, by1 = t["bbox"]
    im = t["im"]
    a = np.array(im)[..., 3] > 127
    S = 1.25
    W, H = 1400, 1060
    pic = Pic(W, H)
    pic.title("毛衣拆成上下两块")
    # Left: as it is
    lx, ly = 70, 230
    pic.row((lx, 172), [("zh", "现在：一整块", 32, INK, True), ("mono", "torso"), ("tag", "split")])
    pic.paste(im, (lx, ly), S)
    # Right: chest over pelvis
    rx = 560
    pic.row((rx, 172), [("zh", "要改成：两块", 32, INK, True), ("tag", "new", "新画")])
    W_ = lm["waist"]
    u = (lm["neckBase"] - lm["hip"]) / np.linalg.norm(lm["neckBase"] - lm["hip"])   # up the body
    v = np.array([-u[1], u[0]])   # across
    ys, xs = np.mgrid[by0:by1, bx0:bx1]
    tt = (xs - W_[0]) * u[0] + (ys - W_[1]) * u[1]     # along the body from the waist, + up
    ss = (xs - W_[0]) * v[0] + (ys - W_[1]) * v[1]     # across
    smin, smax = ss[a].min(), ss[a].max()
    sm = (ss - (smin + smax) / 2) / ((smax - smin) / 2)
    chest_bottom = -62 - 18 * (1 - np.clip(sm, -1, 1) ** 2)    # a round lower edge, about 70 px under the waist
    chest = a & (tt >= chest_bottom)
    pelvis = a & (tt <= 70)
    both = chest & pelvis
    P = lambda q: (rx + (q[0] - bx0) * S, ly + (q[1] - by0) * S)
    # Seat and waistband under the hem (trousers' colour), drawn first so the hem stays on top
    cols = np.where(a.any(0))[0]
    hem = []
    bottom = a.shape[0] - 1
    for cx in range(cols[0] + 6, cols[-1] - 4, 6):
        yb = np.nonzero(a[:, cx])[0].max()
        if yb > bottom - 70:     # the hem only, not the slanted front edge above it
            hem.append((bx0 + cx, by0 + yb))
    trousers = mean_colour("thigh_near")
    seat_top = [(x_, y_ - 14) for x_, y_ in hem]
    n = len(hem)
    seat_bottom = []
    for i, (x_, y_) in enumerate(reversed(hem)):
        f = i / (n - 1)          # 0 at the front (right), 1 at the back (left)
        seat_bottom.append((x_ - 10 * f ** 3, y_ + 22 + 30 * f ** 1.5))
    seat = [P(q) for q in seat_top + seat_bottom]
    pic.poly(seat, fill=tuple(round(c * 0.7 + p * 0.3) for c, p in zip(trousers, PAPER)))
    # The two halves in two colours (her painting's light and dark kept)
    rgba = np.array(im).astype(np.float32)
    L = audit.lum(rgba) / 255.0

    def duo(mask, dark, light):
        o = np.zeros_like(rgba)
        for k in range(3):
            o[..., k] = dark[k] + (light[k] - dark[k]) * L
        o[..., 3] = np.where(mask, rgba[..., 3], 0)
        return Image.fromarray(o.astype(np.uint8))
    pic.paste(duo(pelvis, (200, 110, 40), (255, 214, 170)), (rx, ly), S)
    pic.paste(duo(chest, (60, 110, 200), (200, 222, 252)), (rx, ly), S)
    # Hatching on the overlap
    hm = mask_layer(both, S, (0, 0, 0), alpha=255, blur=0)
    hatch = Image.new("RGBA", hm.size, (0, 0, 0, 0))
    hd = ImageDraw.Draw(hatch)
    for k in range(-hm.height, hm.width, 11 * K):
        hd.line([(k, hm.height), (k + hm.height, 0)], fill=(200, 100, 30, 230), width=round(2.5 * K))
    ha = np.minimum(np.array(hatch)[..., 3], np.array(hm)[..., 3])
    hatch.putalpha(Image.fromarray(ha.astype(np.uint8)))
    pic.overlay(hatch, (rx, ly))
    pic.line(seat + [seat[0]], INK, 3, dash=(10, 7))
    # The chest's round lower edge (soft, no line in the art)
    edge = []
    for s_ in np.linspace(smin + 4, smax - 4, 40):
        smn = (s_ - (smin + smax) / 2) / ((smax - smin) / 2)
        tb = -62 - 18 * (1 - smn ** 2)
        edge.append(P(W_ + u * tb + v * s_))
    pic.line(edge, (40, 80, 170), 3, dash=(10, 8))
    # Overlap bracket on the front side, and the waist line up to it
    f0 = W_ + v * (smax + 46)
    top_, bot_ = P(f0 + u * 70), P(f0 - u * 70)
    pic.line([P(W_ + v * (smin - 30)), P(f0)], INK, 3, dash=(14, 9))
    pic.line([top_, bot_], INK, 3)
    for q in (top_, P(f0), bot_):
        pic.line([(q[0] - 10, q[1]), (q[0] + 10, q[1])], INK, 3)
    pic.text(((top_[0] + P(f0)[0]) / 2 - 12, (top_[1] + P(f0)[1]) / 2), "70", 26, INK, anchor="rm", bold=True)
    pic.text(((bot_[0] + P(f0)[0]) / 2 - 12, (bot_[1] + P(f0)[1]) / 2), "70", 26, INK, anchor="rm", bold=True)
    pic.dot(P(W_), 9, GREEN)
    # Labels on the right
    lx2 = 1050

    def note(y, rows, at, colour=INK, items=None):
        if items:
            b = pic.row((lx2, y), items)
            yb = b[3] + 6
        else:
            yb = y - 20
        for k, r in enumerate(rows):
            pic.text((lx2, yb + k * 40), r, 28, colour)
        if at:
            pic.line([(lx2 - 12, y), (lx2 - 36, y), at], colour, 3)
            pic.dot(at, 6, colour)
    note(300, ["胸、背、肩膀，", "从颈底画到腰点下面"], P(W_ + u * 220), (40, 80, 170), [("zh", "胸背", 32, (40, 80, 170), True), ("mono", "chest")])
    note(470, ["两块重叠：", "腰点上、下各约 70 像素，", "胸背盖在上面"], P(W_ + v * (smax - 95) + u * 40), (170, 80, 20))
    note(655, ["胸背的下边画圆，", "不描线"], edge[30], (40, 80, 170))
    note(760, ["毛衣的下半截，", "从腰点上面画到下摆"], P(W_ - u * 170), (200, 100, 30), [("zh", "腰胯", 32, (200, 100, 30), True), ("mono", "pelvis")])
    note(905, ["下摆下面补画裤腰和", "屁股（裤子颜色）"], seat[len(seat_top) + n - 8], INK)
    # Waist label, left of the right figure
    wq = P(W_ + v * (smin - 30))
    pic.text((wq[0] - 8, wq[1] - 40), "腰点", 30, GREEN, anchor="rm", bold=True)
    pic.text((wq[0] - 8, wq[1] + 2), "约在手肘高度", 26, GREEN, anchor="rm")
    pic.save(out, "03-torso-split.png")


# ---------- 04: the far limbs, straightened ----------

def straight_part(n, a, b, scale):
    """The part turned so its bone a -> b points straight down. Returns (RGBA image at K x, start joint, end joint) in that
    image's 1 x pixels."""
    lm, parts, _ = art()
    A, B = lm[a], lm[b]
    L = float(np.linalg.norm(B - A))
    im = parts[n]["im"]
    bx0, by0, _, _ = parts[n]["bbox"]
    ang = math.degrees(math.atan2(B[1] - A[1], B[0] - A[0])) - 90   # turn so the bone points down (+y)
    big = im.resize((round(im.width * scale * K), round(im.height * scale * K)), Image.LANCZOS)
    c = ((A[0] - bx0) * scale * K, (A[1] - by0) * scale * K)
    pad = round(max(im.size) * scale * K)
    canvas = Image.new("RGBA", (big.width + 2 * pad, big.height + 2 * pad), (0, 0, 0, 0))
    canvas.alpha_composite(big, (pad, pad))
    c = (c[0] + pad, c[1] + pad)
    rot = canvas.rotate(ang, resample=Image.BICUBIC, center=c)
    bb = rot.getbbox()
    rot = rot.crop(bb)
    s = ((c[0] - bb[0]) / K, (c[1] - bb[1]) / K)
    return rot, s, (s[0], s[1] + L * scale), L


def far_limbs(out):
    lm, parts, _ = art()
    S = 0.92
    W, H = 1400, 1340
    pic = Pic(W, H)
    pic.title("远侧的腿和手臂画短了，要加长", "左边近侧、右边远侧，都拉直了比；数字是关节到关节的长度（像素）")
    cells = [("大腿", "thigh", ("thigh_near", "hip", "kneeN"), ("thigh_far", "hip", "kneeF"), 40, 190),
             ("小腿", "shin", ("shin_near", "kneeN", "ankleN"), ("shin_far", "kneeF", "ankleF"), 720, 190),
             ("上臂", "upper arm", ("uarm_near", "shoulderN", "elbowN"), ("uarm_far", "shoulderF", "elbowF"), 40, 690),
             ("前臂", "forearm", ("farm_near", "elbowN", "wristN"), ("farm_far", "elbowF", "wristF"), 720, 690)]
    for zh, _, near, far, cx, cy in cells:
        pic.rrect((cx, cy, cx + 640, cy + 480), 18, fill=WHITE, outline=LINE)
        pic.text((cx + 24, cy + 34), zh, 36, INK, anchor="lm", bold=True)
        top = cy + 120
        rn, sn, en, Ln = straight_part(near[0], near[1], near[2], S)
        rf, sf, ef, Lf = straight_part(far[0], far[1], far[2], S)
        xn, xf = cx + 130, cx + 385
        # Both start joints at `top`
        pic.overlay(rn, (xn - sn[0], top - sn[1]))
        pic.overlay(rf, (xf - sf[0], top - sf[1]))
        yN = top + Ln * S
        yF = top + Lf * S
        # Guides at the joints
        pic.line([(cx + 30, top), (cx + 610, top)], BLUE, 2, dash=(8, 7))
        pic.line([(cx + 30, yN), (cx + 610, yN)], BLUE, 2, dash=(8, 7))
        for x_, y_ in ((xn, top), (xn, yN), (xf, top), (xf, yF)):
            pic.dot((x_, y_), 7, BLUE)
        # Rulers, just right of each part
        rxn = xn - sn[0] + rn.width / K + 18
        pic.line([(rxn, top), (rxn, yN)], INK, 5)
        for y_ in (top, yN):
            pic.line([(rxn - 12, y_), (rxn + 12, y_)], INK, 4)
        pic.text((rxn + 16, (top + yN) / 2), f"{Ln:.0f}", 32, INK, anchor="lm", bold=True)
        rxf = xf - sf[0] + rf.width / K + 18
        pic.line([(rxf, top), (rxf, yF)], INK, 5)
        for y_ in (top, yF):
            pic.line([(rxf - 12, y_), (rxf + 12, y_)], INK, 4)
        # Target, dashed, to the near length
        orange = STATUS["redraw"][1]
        tx = rxf + 26
        pic.line([(tx, top), (tx, yN)], orange, 5, dash=(12, 8))
        pic.line([(tx - 12, yN), (tx + 12, yN)], orange, 5)
        pic.line([(tx - 12, top), (tx + 12, top)], orange, 5)
        mid = (top + max(yN, yF)) / 2
        pic.text((tx + 18, mid - 22), f"现在 {Lf:.0f}", 28, INK, anchor="lm")
        pic.text((tx + 18, mid + 22), f"画到 {Ln:.0f}", 30, orange, anchor="lm", bold=True)
        # Names under
        pic.row((xn - 100, cy + 446), [("zh", "近侧", 28, INK), ("mono", near[0], 26)], gap=6)
        pic.row((xf - 70, cy + 446), [("zh", "远侧", 28, INK), ("mono", far[0], 26)], gap=6)
    pic.rrect((40, 1206, 1360, 1300), 16, fill=CARD)
    pic.text((700, 1253), "姿势不变，只把长度画到和近侧一样；可以细一点、颜色深一点", 32, INK, anchor="mm", bold=True)
    pic.save(out, "04-far-limbs-longer.png")


# ---------- 05: the joint rule ----------

YEL_UNDER = (226, 186, 104)
YEL_TOP = (246, 214, 142)


def bar_pts(cx, y0, y1, r, top, bottom, rc=10, n=16):
    """A vertical limb piece of half width r between y0 and y1: "round" ends are half discs round (cx, y0) / (cx, y1),
    "flat" ends stop at y0 / y1 with small round corners. Returns the outline as a polygon, clockwise from the top left."""
    arc = lambda c, a0, a1, rr: [(c[0] + rr * math.cos(math.radians(a0 + (a1 - a0) * k / n)),
                                  c[1] + rr * math.sin(math.radians(a0 + (a1 - a0) * k / n))) for k in range(n + 1)]
    pts = []
    if top == "round":
        pts += arc((cx, y0), 180, 360, r)
    else:
        pts += arc((cx - r + rc, y0 + rc), 180, 270, rc) + arc((cx + r - rc, y0 + rc), 270, 360, rc)
    if bottom == "round":
        pts += arc((cx, y1), 0, 180, r)
    else:
        pts += arc((cx + r - rc, y1 - rc), 0, 90, rc) + arc((cx - r + rc, y1 - rc), 90, 180, rc)
    return pts


def rot(p, c, deg):
    t = math.radians(deg)
    x, y = p[0] - c[0], p[1] - c[1]
    return (c[0] + x * math.cos(t) - y * math.sin(t), c[1] + x * math.sin(t) + y * math.cos(t))


JR, JL = 44, 138     # the diagram's limb half width and piece length


def joint_drawing(pic, P, good, bend):
    """One joint at P: the upper piece is covered, the lower piece lies on top and swings forward by `bend` degrees."""
    r, L = JR, JL
    turn = lambda q: rot(q, P, -bend)
    if good:
        # Covered piece: fills the whole circle round the joint point; outline only along its sides and top
        under = bar_pts(P[0], P[1] - L, P[1], r, "round", "round")
        pic.poly(under, fill=YEL_UNDER)
        k = len(under) // 2
        side = [q for q in under[:k + 1] if q[1] < P[1] - 0.5 * r]
        pic.line([(P[0] - r, P[1] - 0.5 * r)] + side + [(P[0] + r, P[1] - 0.5 * r)], OUTLINE, 2.5)
        top = [turn(q) for q in bar_pts(P[0], P[1], P[1] + L, r - 1, "round", "round")]
        pic.poly(top, fill=YEL_TOP, outline=OUTLINE, w=2.5)
    else:
        # Covered piece: stops at the joint point, a dark line across its end
        under = bar_pts(P[0], P[1] - L, P[1], r, "round", "flat", rc=8)
        pic.poly(under, fill=YEL_UNDER, outline=OUTLINE, w=2.5)
        pic.line([(P[0] - r + 6, P[1] - 1.5), (P[0] + r - 6, P[1] - 1.5)], (40, 34, 30), 4.5)
        # Top piece: a flat end, not round the joint point
        top = [turn(q) for q in bar_pts(P[0], P[1] - 8, P[1] + L, r - 1, "flat", "round", rc=16)]
        pic.poly(top, fill=YEL_TOP, outline=OUTLINE, w=2.5)
    return turn


def cross_icon(pic, c, col=RED, s=14):
    pic.line([(c[0] - s, c[1] - s), (c[0] + s, c[1] + s)], col, 5)
    pic.line([(c[0] - s, c[1] + s), (c[0] + s, c[1] - s)], col, 5)


def check_icon(pic, c, col=GREEN, s=15):
    pic.line([(c[0] - s, c[1]), (c[0] - s * 0.3, c[1] + s * 0.75), (c[0] + s, c[1] - s * 0.9)], col, 5)


def joint_rule(out):
    W, H = 1400, 1480
    pic = Pic(W, H)
    pic.title("关节处怎么画才不会露缝")
    rows = [(False, 120, "现在这样，一弯就露缝", RED), (True, 630, "要这样", GREEN)]
    for good, y, head, col in rows:
        pic.rrect((40, y, 1360, y + 490), 18, fill=WHITE, outline=LINE)
        (check_icon if good else cross_icon)(pic, (72, y + 42), col)
        pic.text((96, y + 42), head, 34, col, anchor="lm", bold=True)
        Ps, Pb = (250, y + 268), (820, y + 230)
        joint_drawing(pic, Ps, good, 0)
        joint_drawing(pic, Pb, good, 60)
        pic.text((Ps[0], y + 476), "直的", 28, MUTED, anchor="ms")
        pic.text((Pb[0] + 60, y + 476), "弯 60°", 28, MUTED, anchor="ms")
        if not good:
            # Straight: the dark line on the covered end
            pic.arrow((400, y + 150), (Ps[0] + 30, Ps[1] - 4), RED, 3, 16)
            pic.lines((410, y + 110), ["被盖住的一头：", "没包住关节点，", "还描了一道线"], 28, RED)
            # Bent: the gap on the outer side and the line in it
            g = (Pb[0] - 30, Pb[1] + 22)
            pic.ellipse(g, 46, 40, RED, 4)
            pic.arrow((690, y + 330), (g[0] - 40, g[1] + 18), RED, 3, 16)
            pic.lines((560, y + 340), ["露缝，", "还露出那道线"], 28, RED, bold=True)
        else:
            pic.circle(Ps, JR, outline=BLUE, w=3, dash=(9, 7))
            pic.dot(Ps, 7, BLUE)
            pic.text((Ps[0] - JR - 14, Ps[1]), "关节点", 30, BLUE, anchor="rm", bold=True)
            # How far the covered piece goes past the joint point (under the top piece)
            mx = Ps[0] + JR + 26
            pic.line([(Ps[0] + 8, Ps[1]), (mx + 10, Ps[1])], BLUE, 2)
            pic.line([(Ps[0] + JR - 8, Ps[1] + JR), (mx + 10, Ps[1] + JR)], BLUE, 2)
            pic.arrow((mx, Ps[1]), (mx, Ps[1] + JR), BLUE, 3, 12, both=True)
            pic.lines((mx + 24, Ps[1] + 4), ["越过关节点多画一截", "（被盖住也要画满）"], 28, BLUE, bold=False)
            pic.arrow((410, y + 128), (Ps[0] + JR - 4, Ps[1] - 70), INK, 3, 14)
            pic.lines((420, y + 90), ["被盖住的那块：整个圆涂满，", "这一头不描线"], 28, INK)
            pic.arrow((410, y + 380), (Ps[0] + 30, Ps[1] + 70), INK, 3, 14)
            pic.lines((420, y + 370), ["上面那块：圆头沿着这个圆"], 28, INK)
            pic.circle(Pb, JR, outline=BLUE, w=3, dash=(9, 7))
            pic.dot(Pb, 7, BLUE)
            pic.lines((1030, y + 300), ["弯了也", "不露缝、不露线"], 30, GREEN, bold=True)
    # The table
    ty = 1150
    pic.text((40, ty + 16), "每个关节，越过关节点至少多画多少（像素）：", 32, INK, anchor="lm", bold=True)
    joints = [("髋", 80), ("腰", 70), ("肩", 60), ("肘", 55), ("膝", 45), ("腕", 35), ("颈", 30), ("踝", 25)]
    cw = 1320 / len(joints)
    ty += 46
    pic.rrect((40, ty, 1360, ty + 190), 16, fill=WHITE, outline=LINE)
    pic.line([(40, ty + 84), (1360, ty + 84)], LINE, 2)
    for i, (j, v) in enumerate(joints):
        cx = 40 + cw * (i + 0.5)
        if i:
            pic.line([(40 + cw * i, ty + 10), (40 + cw * i, ty + 180)], LINE, 2)
        pic.text((cx, ty + 44), j, 36, INK, anchor="mm", bold=True)
        pic.text((cx, ty + 138), str(v), 44, BLUE, anchor="mm", kind="num")
    pic.text((40, ty + 236), "大约是那里手脚宽度的一半，再加 10 像素", 28, MUTED, anchor="lm")
    pic.save(out, "05-joint-rule.png")


# ---------- 06: lines on covered ends ----------

# (part, pivot, what covers that end, Chinese for the end)
ERASE = [("thigh_near", "hip", "毛衣", "大腿上头"), ("shin_near", "kneeN", "大腿", "小腿上头"),
         ("farm_far", "elbowF", "上臂", "前臂手肘那头"), ("hand_near", "wristN", "袖口", "手腕那头")]


def covered_rim(n, piv, radius):
    """The part's outermost pixel ring near the pivot that lies under later parts in the drawn pose, and how dark it is
    against the paint 4-8 px inside (parts_audit's contour test: < 0.8 is a drawn line)."""
    lm, parts, _ = art()
    bx0, by0, bx1, by1 = parts[n]["bbox"]
    rgba = np.array(parts[n]["im"])
    m = rgba[..., 3] > 127
    hidden = m & ~parts[n]["vis"]
    yy, xx = np.mgrid[by0:by1, bx0:bx1]
    near = (xx - lm[piv][0]) ** 2 + (yy - lm[piv][1]) ** 2 <= radius ** 2
    rim = m & ~audit.erode(m, 1) & near
    inner = audit.erode(m, 4) & ~audit.erode(m, 8) & near
    L = audit.lum(rgba.astype(np.float32))
    ratio = float(np.median(L[rim & hidden]) / max(1.0, np.median(L[inner])))
    ys, xs = np.nonzero(rim & hidden)
    return ratio, (xs + bx0, ys + by0)


def fit_circle(xs, ys):
    """Least-squares circle through points: centre and radius."""
    A = np.c_[xs, ys, np.ones(len(xs))]
    b = -(xs ** 2 + ys ** 2)
    D, E, F = np.linalg.lstsq(A, b, rcond=None)[0]
    cx, cy = -D / 2, -E / 2
    return cx, cy, math.sqrt(max(1.0, cx * cx + cy * cy - F))


def erase_lines(out):
    lm, parts, _ = art()
    W, H = 1400, 1370
    pic = Pic(W, H)
    pic.title("被盖住的那一头，把描线擦掉", "这些线在原图里被别的零件盖着；一弯关节就会露出来")
    cw, chh = 640, 545
    for i, (n, piv, by, end_zh) in enumerate(ERASE):
        ratio, (xs, ys) = covered_rim(n, piv, 110)
        assert ratio < 0.8, (n, ratio)     # a drawn line (parts_audit's contour test)
        r, c = divmod(i, 2)
        x, y = 40 + c * (cw + 40), 150 + r * (chh + 30)
        pic.rrect((x, y, x + cw, y + chh), 18, fill=WHITE, outline=LINE)
        # The round end: a circle fitted to the covered rim; crop round it
        fcx, fcy, fr = fit_circle(xs.astype(float), ys.astype(float))
        fr = min(fr, 120)
        R = fr + 16
        bx0, by0, bx1, by1 = parts[n]["bbox"]
        half_w, half_h = R * 1.55, R * 1.12
        box = (round(fcx - half_w), round(fcy - half_h), round(fcx + half_w), round(fcy + half_h))
        Z = min((cw - 40) / (box[2] - box[0]), (chh - 150) / (box[3] - box[1]))
        crop = Image.new("RGBA", (box[2] - box[0], box[3] - box[1]), (0, 0, 0, 0))
        crop.alpha_composite(parts[n]["im"], (bx0 - box[0], by0 - box[1]))
        ox = x + (cw - crop.width * Z) / 2
        oy = y + 20
        pic.rrect((ox, oy, ox + crop.width * Z, oy + crop.height * Z), 10, fill=CARD)
        pic.paste(crop, (ox, oy), Z)
        Q = lambda q: (ox + (q[0] - box[0]) * Z, oy + (q[1] - box[1]) * Z)
        cc = Q((fcx, fcy))
        # A soft red band just outside the line to erase (the covered rim), then the ring
        m = np.zeros((crop.height, crop.width), bool)
        ok = (xs - box[0] >= 0) & (xs - box[0] < crop.width) & (ys - box[1] >= 0) & (ys - box[1] < crop.height)
        m[ys[ok] - box[1], xs[ok] - box[0]] = True
        band = Image.fromarray((m * 255).astype(np.uint8)).filter(ImageFilter.MaxFilter(9))
        inside = np.array(crop)[..., 3] > 127
        band = np.array(band) > 0
        band &= ~inside
        pic.overlay(mask_layer(band, Z, RED, alpha=110, blur=1.0), (ox, oy))
        pic.circle(cc, R * Z, outline=RED, w=5)
        # Label in the corner with more room, arrow to the ring
        right = cc[0] < x + cw / 2
        lx = x + cw - 30 if right else x + 30
        b = pic.text((lx, oy + 16), "擦掉这条线", 32, RED, anchor="ra" if right else "la", bold=True)
        start = ((b[0] + b[2]) / 2, b[3] + 6)
        ang = math.atan2(start[1] - cc[1], start[0] - cc[0])
        pic.arrow(start, (cc[0] + R * Z * math.cos(ang), cc[1] + R * Z * math.sin(ang)), RED, 4, 18)
        # Name under
        pic.row((x + 24, y + chh - 82), [("zh", ZH[n], 30, INK, True), ("mono", n), ("tag", ST[n])], gap=10)
        pic.text((x + 24, y + chh - 22), f"{end_zh}（被{by}盖住）", 26, MUTED, anchor="ls")
        print(f"  {n} at {piv}: rim darkness {ratio:.2f}")
    pic.text((40, H - 34), "其他被盖住的头也一样（现在 12 个里有 11 个描了线）：用橡皮擦掉就好。", 30, INK, anchor="ls")
    pic.save(out, "06-erase-lines.png")


# ---------- 07: the pivot dots ----------

PIVOTS = [(1, "头底", "headBase"), (2, "颈底", "neckBase"), (3, "近肩", "shoulderN"), (4, "近肘", "elbowN"), (5, "近腕", "wristN"),
          (6, "远肩", "shoulderF_new"), (7, "远肘", "elbowF"), (8, "远腕", "wristF"), (9, "腰", "waist"), (10, "髋", "hip"),
          (11, "近膝", "kneeN"), (12, "近踝", "ankleN"), (13, "远膝", "kneeF"), (14, "远踝", "ankleF"), (15, "围巾结", "scarfKnot")]


def pivot_dots(out):
    lm, parts, _ = art()
    x0, y0, x1, y1 = 548, 280, 1206, 1462
    S = 1.0
    W = 1400
    fx = (W - (x1 - x0) * S) / 2
    fy = 140
    H = round(fy + (y1 - y0) * S + 220)
    pic = Pic(W, H)
    pic.title("在 pivots 层点 15 个关节点")
    comp = composite(fade=audit.ORDER, keep=0.55).crop((x0, y0, x1, y1))
    pic.paste(comp, (fx, fy), S)
    P = lambda q: (fx + (q[0] - x0) * S, fy + (q[1] - y0) * S)
    # Far shoulder: from where it is to next to the near shoulder
    old, new = P(lm["shoulderF"]), P(lm["shoulderF_new"])
    pic.circle(old, 11, outline=PIVOT, w=3.5)
    pic.arrow(old, (new[0] + 9, new[1] + 12), RED, 4, 16)
    left = {3, 4, 5, 9, 10, 13, 14, 15}
    items = []
    for n, zh, key in PIVOTS:
        a = P(lm[key])
        items.append({"n": n, "zh": zh, "a": a, "side": "L" if n in left else "R", "y": a[1], "h": 46})
    colw = 250
    for side in ("L", "R"):
        col = spread([it for it in items if it["side"] == side], fy, H - 200, gap=14)
        for it in col:
            ly = it["ly"]
            pieces = [("badge", it["n"], PIVOT), ("zh", it["zh"], 30, INK, True)]
            if it["n"] == 9:
                pieces.append(("tag", "new", "新"))
            if side == "L":
                xr = 48 + colw
                pic.row((xr, ly), pieces, anchor="r", gap=10)
                start, elbow = (xr + 10, ly), (xr + 30, ly)
            else:
                xl = W - 48 - colw
                pic.row((xl, ly), pieces, gap=10)
                start, elbow = (xl - 10, ly), (xl - 30, ly)
            pic.line([start, elbow, it["a"]], PIVOT, 2)
    for it in items:
        pic.dot(it["a"], 8, PIVOT)
    # The move label
    pic.text((old[0] + 22, old[1] + 18), "挪到近肩旁边", 28, RED, anchor="la", bold=True)
    pic.text((old[0] + 22, old[1] + 54), "（空心圈 = 现在的位置）", 26, RED, anchor="la")
    # Inset: the two shoulders, enlarged
    ib = (835, 565, 965, 695)
    Z = 2.0
    ix, iy = 60, 120
    inset = composite(fade=audit.ORDER, keep=0.55).crop(ib)
    pic.rrect((ix - 6, iy - 6, ix + (ib[2] - ib[0]) * Z + 6, iy + (ib[3] - ib[1]) * Z + 6), 12, fill=WHITE, outline=LINE)
    pic.paste(inset, (ix, iy), Z)
    I = lambda q: (ix + (q[0] - ib[0]) * Z, iy + (q[1] - ib[1]) * Z)
    o2, n2, s3 = I(lm["shoulderF"]), I(lm["shoulderF_new"]), I(lm["shoulderN"])
    pic.circle(o2, 13, outline=PIVOT, w=3.5)
    pic.arrow(o2, (n2[0] + 10, n2[1] + 12), RED, 4, 16)
    pic.dot(s3, 9, PIVOT)
    pic.dot(n2, 9, PIVOT)
    pic.badge((s3[0] - 30, s3[1] + 30), 3, PIVOT, r=15)
    pic.badge((n2[0] + 30, n2[1] - 4), 6, PIVOT, r=15)
    pic.text((ix + (ib[2] - ib[0]) * Z + 18, iy + 20), "两个肩放大看：", 28, INK, anchor="la", bold=True)
    pic.lines((ix + (ib[2] - ib[0]) * Z + 18, iy + 62), ["⑥ 远肩挪到 ③ 近肩旁边，", "两个点几乎挨着"], 26, INK)
    # Notes
    ny = H - 196
    pic.rrect((40, ny, W - 40, H - 30), 16, fill=CARD)
    pic.text((64, ny + 40), "新建一层叫 pivots，每个点画一个直径约 12 像素的实心圆，颜色用纯蓝", 30, INK, anchor="lm", bold=True)
    pic.text((64, ny + 96), "· ⑦⑧⑬⑭：远侧手脚加长以后，点在新画的关节上", 28, INK, anchor="lm")
    pic.text((64, ny + 138), "· ⑨ 腰是新的：大约在手肘高度，你来定。点上不用写字，程序按位置认。", 28, INK, anchor="lm")
    pic.save(out, "07-pivot-dots.png")


# ---------- 08: hands ----------

def claw_icon(pic, c, s=1.0, col=INK):
    """A simple claw in lines: the back of a hand with four fingers bent into hooks."""
    x, y = c
    pic.rrect((x - 40 * s, y - 4 * s, x + 30 * s, y + 50 * s), 20 * s, outline=col, w=4)
    for k in range(4):
        fx = x - 30 * s + k * 18 * s
        pic.line([(fx, y - 2 * s), (fx, y - 30 * s)], col, 4)
        r = 8 * s
        box = [(fx) * K, (y - 30 * s - r) * K, (fx + 2 * r) * K, (y - 30 * s + r) * K]
        pic.d.arc(box, 180, 360, fill=col + (255,), width=4 * K)
        pic.line([(fx + 2 * r, y - 30 * s), (fx + 2 * r, y - 18 * s)], col, 4)
    pic.line([(x + 30 * s, y + 20 * s), (x + 48 * s, y + 4 * s), (x + 52 * s, y - 10 * s)], col, 4)


def boxed(pic, xy, s, size, colour, anchor="lm", bold=False):
    """Text on a white rounded backing, readable over art."""
    f = font("zh", round(size * K))
    bb = [v / K for v in pic.d.textbbox(Pic.p(xy), s, font=f, anchor=anchor)]
    pic.rrect((bb[0] - 8, bb[1] - 6, bb[2] + 8, bb[3] + 6), 8, fill=WHITE)
    return pic.text(xy, s, size, colour, anchor=anchor, bold=bold)


def gesture_card(pic, box, zh, layer, refs, far_too, ref_note="参考手势，用你的画风画",
                 note=("画在原来手的位置，", "手腕伸进袖口 35 像素")):
    x0, y0, x1, y1 = box
    pic.rrect(box, 18, fill=WHITE, outline=LINE)
    cx = (x0 + x1) / 2
    refs(cx, y0 + 78)
    pic.text((cx, y0 + 152), ref_note, 26, MUTED, anchor="mm")
    pic.text((x0 + 22, y0 + 204), zh, 32, INK, anchor="lm", bold=True)
    pic.mono((x0 + 22, y0 + 256), layer, 26)
    pic.tag((x1 - 18, y0 + 256), "new", anchor="r", text="新画")
    if far_too:
        pic.tag((x1 - 18, y0 + 34), "new", anchor="r", text="远侧也要")
    if note:
        pic.lines((x0 + 22, y0 + 296), list(note), 26, INK)


def hands(out):
    lm, parts, _ = art()
    W, H = 1400, 1560
    pic = Pic(W, H)
    pic.title("近侧手要 6 种样子（远侧手要前 3 种）")
    # The near hand with its forearm's cuff, enlarged; the wrist point and how far the hand goes into the cuff
    pic.rrect((40, 125, 880, 595), 18, fill=WHITE, outline=LINE)
    box = (560, 840, 760, 1072)
    farm = parts["farm_near"]
    fa = np.array(lighten(farm["im"], 0.45))
    fy_, fx_ = np.mgrid[farm["bbox"][1]:farm["bbox"][3], farm["bbox"][0]:farm["bbox"][2]]
    dist = np.hypot(fx_ - lm["wristN"][0], fy_ - lm["wristN"][1])
    fa[..., 3] = (fa[..., 3] * np.clip(1 - (dist - 105) / 50, 0, 1)).astype(np.uint8)   # the cuff only, fading out
    comp = Image.new("RGBA", CANVAS, (0, 0, 0, 0))
    comp.alpha_composite(parts["hand_near"]["im"], parts["hand_near"]["bbox"][:2])   # the hand is under the cuff
    comp.alpha_composite(Image.fromarray(fa), farm["bbox"][:2])
    comp = comp.crop(box)
    Z = 1.85
    ox, oy = 70, 150
    pic.paste(comp, (ox, oy), Z)
    Q = lambda q: (ox + (q[0] - box[0]) * Z, oy + (q[1] - box[1]) * Z)
    w = Q(lm["wristN"])
    d = (lm["wristN"] - lm["elbowN"]) / np.linalg.norm(lm["wristN"] - lm["elbowN"])
    into = Q(lm["wristN"] - d * 35)
    pic.arrow(w, into, GREEN, 4, 14)
    pic.dot(w, 7, BLUE)
    boxed(pic, (w[0] - 18, w[1] + 4), "手腕点", 26, BLUE, anchor="rm")
    boxed(pic, (into[0] + 16, into[1] - 10), "伸进袖口 35 像素", 26, GREEN, anchor="lm", bold=True)
    tx = 520
    pic.text((tx, 196), "现在这只 =", 32, INK, anchor="lm", bold=True)
    pic.row((tx, 248), [("zh", "自然", 32, INK, True), ("tag", "fix", "改名")])
    pic.mono((tx, 300), "hand_near.relaxed", 28)
    pic.lines((tx, 350), ["原来的手直接改名；", "手腕那头补长到 35、", "擦掉那头的描线"], 28, INK)
    # The far hand
    pic.rrect((900, 125, 1360, 595), 18, fill=WHITE, outline=LINE)
    fh = parts["hand_far"]["im"]
    pic.paste(fh, (925, 165), 1.9)
    pic.text((1135, 196), "远侧这只 =", 30, INK, anchor="lm", bold=True)
    pic.mono((1135, 248), "hand_far", 26)
    pic.mono((1135, 294), ".relaxed", 26)
    pic.lines((925, 410), ["远侧手要 3 种：", "relaxed、open、fist", "颜色比近侧深一档"], 28, INK)
    # Five new hands
    cards = [
        ("张开", "hand_near.open", lambda cx, cy: emoji(pic, (cx, cy), "\U0001F590\uFE0F", 96), True),
        ("握拳", "hand_near.fist", lambda cx, cy: emoji(pic, (cx, cy), "\u270A", 96), True),
        ("挠头：手指弯成爪", "hand_near.scratch", lambda cx, cy: claw_icon(pic, (cx, cy + 4), 1.05), False),
        ("拿东西：像握杯子把手", "hand_near.hold",
         lambda cx, cy: (emoji(pic, (cx - 48, cy), "\u270A", 88), emoji(pic, (cx + 50, cy + 6), "\u2615", 80)), False),
        ("手心向上", "hand_near.palm_up", lambda cx, cy: emoji(pic, (cx, cy + 8), "\U0001FAF4", 110), False),
    ]
    cw, chh = 426, 380
    for i, (zh, layer, ref, far) in enumerate(cards):
        r, c = divmod(i, 3)
        x = 40 + c * (cw + 21)
        y = 620 + r * (chh + 20)
        if r == 1:
            x += (cw + 21) / 2
        gesture_card(pic, (x, y, x + cw, y + chh), zh, layer, ref, far)
    pic.rrect((40, H - 86, W - 40, H - 26), 14, fill=CARD)
    pic.text((W / 2, H - 56), "表情符号只是参考手势，用你的画风画", 30, INK, anchor="mm", bold=True)
    pic.save(out, "08-hands.png")


# ---------- 09: eyes and mouths ----------

def face_card(pic, box, zh, layer, e):
    x, y, x1, y1 = box
    pic.rrect(box, 18, fill=WHITE, outline=LINE)
    emoji(pic, (x + 72, y + 92), e, 96)
    pic.text((x + 140, y + 56), zh, 32, INK, anchor="lm", bold=True)
    pic.mono((x + 140, y + 108), layer, 26)
    pic.tag((x + 140, y + 158), "new", text="新画")
    pic.text((x + 20, y + 222), "参考表情，用你的画风画", 26, MUTED, anchor="lm")


def eyes_mouth(out):
    lm, parts, _ = art()
    W, H = 1400, 1500
    pic = Pic(W, H)
    pic.title("眼睛 5 种、嘴 3 种")
    # The face today, enlarged
    box = (812, 282, 1072, 542)
    head = composite(names={"face", "features", "eye_hi", "hair", "neck"}).crop(box)
    Z = 1.92
    ox, oy = 60, 130
    pic.rrect((40, 115, 1360, 115 + 530), 18, fill=WHITE, outline=LINE)
    pic.paste(head, (ox, oy), Z)
    Q = lambda q: (ox + (q[0] - box[0]) * Z, oy + (q[1] - box[1]) * Z)
    eye, mouth = Q((1001, 440)), Q((1013, 495))
    pic.ellipse(eye, 27 * Z, 33 * Z, BLUE, 4)
    pic.ellipse(mouth, 25 * Z, 14 * Z, BLUE, 4)
    lx = 640
    pic.line([(eye[0] + 27 * Z, eye[1] - 10), (lx - 14, 214)], BLUE, 3)
    pic.text((lx, 200), "现在的眼睛 = 睁眼", 32, INK, anchor="lm", bold=True)
    pic.mono((lx, 250), "eye.open", 28)
    pic.text((lx + 172, 250), "（高光画在这一层里）", 28, INK, anchor="lm")
    pic.line([(mouth[0] + 25 * Z, mouth[1]), (lx - 14, 404)], BLUE, 3)
    pic.text((lx, 390), "现在的嘴 = 微笑", 32, INK, anchor="lm", bold=True)
    pic.mono((lx, 440), "mouth.smile", 28)
    pic.lines((lx, 516), ["原来的五官层拆开：眼睛和高光 → eye.open，", "嘴 → mouth.smile；眉毛挪到 face 层"], 28, MUTED)
    # Four more eyes
    pic.text((40, 690), "眼睛：再画 4 种，都画在 eye.open 的位置", 32, INK, anchor="lm", bold=True)
    eyes = [("半闭", "eye.half", "\U0001F611"), ("闭眼", "eye.closed", "\U0001F60C"), ("往上看", "eye.up", "\U0001F644"),
            ("眯眼笑", "eye.smile", "\U0001F60A")]
    cw = (1320 - 3 * 14) / 4
    for i, (zh, layer, e) in enumerate(eyes):
        x = 40 + i * (cw + 14)
        face_card(pic, (x, 720, x + cw, 970), zh, layer, e)
    # Two more mouths
    pic.text((40, 1020), "嘴：再画 2 种，都画在 mouth.smile 的位置", 32, INK, anchor="lm", bold=True)
    mouths = [("打哈欠", "mouth.yawn", "\U0001F971", ["嘴张得大大的，", "可以到 40×45；", "配闭眼 eye.closed"]),
              ("满足", "mouth.content", "\u263A\uFE0F", ["闭着嘴笑，", "嘴角比现在的", "微笑更松"])]
    cw2 = (1320 - 14) / 2
    for i, (zh, layer, e, desc) in enumerate(mouths):
        x = 40 + i * (cw2 + 14)
        face_card(pic, (x, 1050, x + cw2, 1300), zh, layer, e)
        pic.lines((x + 420, 1050 + 46), desc, 28, INK)
    pic.rrect((40, H - 170, W - 40, H - 26), 14, fill=CARD)
    pic.text((W / 2, H - 126), "都画在原位，大小和现在差不多", 32, INK, anchor="mm", bold=True)
    pic.text((W / 2, H - 72), "（眼睛约 30×50，打哈欠的嘴可到 40×45）　表情符号只是参考，用你的画风画", 28, INK, anchor="mm")
    pic.save(out, "09-eyes-mouth.png")


# ---------- 10: the shoulder cap ----------

def raised(angle):
    """Torso and near upper arm, the arm turned about the near shoulder by `angle` degrees forward (rigid)."""
    lm, parts, (W, H) = art()
    out = Image.new("RGBA", (W, H), (0, 0, 0, 0))
    out.alpha_composite(parts["torso"]["im"], parts["torso"]["bbox"][:2])
    arm = Image.new("RGBA", (W, H), (0, 0, 0, 0))
    arm.alpha_composite(parts["uarm_near"]["im"], parts["uarm_near"]["bbox"][:2])
    s = lm["shoulderN"]
    arm = arm.rotate(angle, resample=Image.BICUBIC, center=(s[0], s[1]))
    out.alpha_composite(arm)
    return out


def shoulder_cap(out):
    lm, parts, _ = art()
    W, H = 1400, 1110
    pic = Pic(W, H)
    pic.title("新画一个肩头 shoulder_near")
    turn = 160 + 26    # drawn at -26 degrees (behind the body); 160 degrees forward and up
    box = (690, 360, 1070, 1060)
    Z = 0.9
    comp = raised(turn).crop(box)
    sh = lm["shoulderN"]
    cap_col = mean_colour("uarm_near")
    for k, (x, head) in enumerate(((40, "现在：手举起来，胸口露出 U 形印子"), (720, "要这样：加一个圆圆的肩头"))):
        pic.rrect((x, 125, x + 640, 125 + 900), 18, fill=WHITE, outline=LINE)
        pic.text((x + 24, 166), head, 30, RED if k == 0 else GREEN, anchor="lm", bold=True)
        ox, oy = x + 70, 200
        pic.paste(comp, (ox, oy), Z)
        Q = lambda q: (ox + (q[0] - box[0]) * Z, oy + (q[1] - box[1]) * Z)
        c = Q(sh)
        if k == 0:
            # The upper arm's round top, swung onto the chest
            t = math.radians(-turn)
            # the arm's top end: 55 px past the shoulder against the bone, turned
            d0 = (lm["shoulderN"] - lm["elbowN"]) / np.linalg.norm(lm["shoulderN"] - lm["elbowN"])
            tip = lm["shoulderN"] + d0 * 30
            tip = (sh[0] + (tip[0] - sh[0]) * math.cos(t) - (tip[1] - sh[1]) * math.sin(t),
                   sh[1] + (tip[0] - sh[0]) * math.sin(t) + (tip[1] - sh[1]) * math.cos(t))
            u = Q(tip)
            pic.ellipse(u, 70, 62, RED, 5)
            pic.text((u[0] + 80, u[1] + 70), "U 形印子", 30, RED, anchor="la", bold=True)
            pic.lines((x + 24, 125 + 900 - 120), ["上臂顶端的圆头转到了胸口；", "现在的上臂只能举到 154°，伸懒腰要 180°"], 26, INK)
        else:
            # The cap: a flat round piece of sweater, soft lower edge
            r = 60 * Z
            layer = Image.new("RGBA", pic.im.size, (0, 0, 0, 0))
            ld = ImageDraw.Draw(layer)
            ld.ellipse([(c[0] - r) * K, (c[1] - r) * K, (c[0] + r) * K, (c[1] + r) * K], fill=cap_col + (255,))
            # soften the lower edge: fade the bottom part of the disc
            yy, xx = np.mgrid[0:layer.height, 0:layer.width]
            al = np.array(layer)[..., 3].astype(np.float32)
            dist = np.sqrt((xx - c[0] * K) ** 2 + (yy - c[1] * K) ** 2) / (r * K)
            below = (yy - c[1] * K) / (r * K)
            soft = np.clip((1 - dist) / 0.25, 0, 1)
            al = np.where(below > 0.1, np.minimum(al, soft * 255), al)
            layer.putalpha(Image.fromarray(al.astype(np.uint8)))
            pic.overlay(layer)
            pic.d.arc([(c[0] - r) * K, (c[1] - r) * K, (c[0] + r) * K, (c[1] + r) * K], 165, 375, fill=OUTLINE + (255,), width=2 * K)
            pic.circle(c, r + 5, outline=GREEN, w=3, dash=(10, 7))
            pic.dot(c, 7, BLUE)
            pic.line([c, (c[0] + r, c[1])], BLUE, 2)
            pic.text((c[0] + r / 2, c[1] - 14), "60", 24, BLUE, anchor="mm", kind="num")
            pic.line([(c[0] - 6, c[1]), (c[0] - r - 30, c[1] + 40)], BLUE, 2)
            boxed(pic, (c[0] - r - 34, c[1] + 44), "近肩点 ③", 26, BLUE, anchor="rm", bold=True)
            lx = x + 380
            pic.line([(c[0] + r + 8, c[1] + 20), (lx - 10, 640)], GREEN, 3)
            pic.lines((lx, 620), ["肩头：圆形，", "盖住上臂根部，", "下边柔和不描线"], 28, INK, bold=False)
            pic.lines((x + 24, 125 + 900 - 120), ["半径约 60 像素，圆心就是近肩点 ③；", "手举起来时它只转一半，挡住上臂的根"], 26, INK)
            pic.row((x + 24, 125 + 900 - 160), [("mono", "shoulder_near"), ("tag", "new")])
    pic.text((40, H - 46), "图层：画在 uarm_near 上面、farm_near 下面（见图 11）", 28, MUTED, anchor="lm")
    pic.save(out, "10-shoulder-cap.png")


# ---------- 11: the layer order in Procreate ----------

LAYERS = [  # bottom to top: (layer names, Chinese, status, thumbnail parts or None for a new layer, count)
    (["hand_far.relaxed", ".open .fist"], "远侧手（3 种）", "new2", ["hand_far"], 3),
    (["farm_far"], "远侧前臂", "redraw", ["farm_far"], 1),
    (["uarm_far"], "远侧上臂", "redraw", ["uarm_far"], 1),
    (["shin_far"], "远侧小腿", "redraw", ["shin_far"], 1),
    (["thigh_far"], "远侧大腿", "redraw", ["thigh_far"], 1),
    (["shoe_far"], "远侧鞋", "fix", ["shoe_far"], 1),
    (["shin_near"], "近侧小腿", "fix", ["shin_near"], 1),
    (["thigh_near"], "近侧大腿", "fix", ["thigh_near"], 1),
    (["shoe_near"], "近侧鞋", "fix", ["shoe_near"], 1),
    (["neck"], "脖子", "fix", ["neck"], 1),
    (["pelvis"], "腰胯", "new", None, 1),
    (["chest"], "胸背", "new", None, 1),
    (["hand_near.relaxed", ".open .fist .scratch .hold .palm_up"], "近侧手（6 种）", "new5", ["hand_near"], 6),
    (["uarm_near"], "近侧上臂", "fix", ["uarm_near"], 1),
    (["shoulder_near"], "近侧肩头", "new", None, 1),
    (["farm_near"], "近侧前臂", "fix", ["farm_near"], 1),
    (["face"], "脸（加上眉毛）", "keep", ["face"], 1),
    (["eye.open", ".half .closed .up .smile"], "眼睛（5 种）", "new", None, 5),
    (["mouth.smile", ".yawn .content"], "嘴（3 种）", "new", None, 3),
    (["hair"], "头发", "keep", ["hair"], 1),
    (["scarf_tail"], "围巾尾巴", "keep", ["scarf_tail"], 1),
    (["scarf_collar"], "围巾领子", "keep", ["scarf_collar"], 1),
    (["pivots"], "关节点（15 个蓝点）", "new", "pivots", 1),
]


def checker(pic, box, s=10):
    x0, y0, x1, y1 = box
    pic.rrect(box, 8, fill=WHITE)
    y = y0
    i = 0
    while y < y1:
        x = x0 + (s if i % 2 else 0)
        while x < x1:
            pic.d.rectangle([x * K, y * K, min(x + s, x1) * K - 1, min(y + s, y1) * K - 1], fill=(228, 228, 228, 255))
            x += 2 * s
        y += s
        i += 1


def layer_order(out):
    lm, parts, _ = art()
    W = 1400
    rh = 86
    top = 220
    H = top + rh * len(LAYERS) + 260
    pic = Pic(W, H)
    pic.title("Procreate 里的图层顺序（从下往上）", "像 Procreate 的图层面板：最上面一行 = 最上面一层；编号从最下面数起")
    px0, px1 = 120, 1360
    pic.rrect((px0, top - 70, px1, top + rh * len(LAYERS) + 14), 22, fill=(250, 250, 252), outline=LINE, w=2)
    pic.text((px0 + 30, top - 36), "图层", 32, INK, anchor="lm", bold=True)
    pic.text((px1 - 40, top - 36), "+", 44, INK, anchor="mm", kind="num")
    for i, (names, zh, st, thumb, count) in enumerate(reversed(LAYERS)):
        idx = len(LAYERS) - i
        y = top + i * rh
        if i:
            pic.line([(px0 + 20, y), (px1 - 20, y)], (226, 226, 230), 2)
        cy = y + rh / 2
        pic.text((92, cy), str(idx), 26, MUTED, anchor="mm", kind="num")
        # Thumbnail
        tb = (px0 + 24, y + 8, px0 + 24 + 92, y + rh - 8)
        checker(pic, tb)
        if count > 1:
            for k in range(min(count, 3) - 1, 0, -1):
                pic.rrect((tb[0] + 6 * k, tb[1] - 4 * k + 4, tb[2] + 6 * k, tb[3] - 4 * k + 4), 8, outline=(190, 190, 196), w=2)
        if isinstance(thumb, list):
            im = parts[thumb[0]]["im"]
            sc = min((tb[2] - tb[0] - 8) / im.width, (tb[3] - tb[1] - 8) / im.height)
            pic.paste(im, ((tb[0] + tb[2]) / 2 - im.width * sc / 2, (tb[1] + tb[3]) / 2 - im.height * sc / 2), sc)
        elif thumb == "pivots":
            for q in ((0.3, 0.25), (0.55, 0.35), (0.4, 0.55), (0.7, 0.6), (0.35, 0.8), (0.62, 0.82)):
                pic.circle((tb[0] + (tb[2] - tb[0]) * q[0], tb[1] + (tb[3] - tb[1]) * q[1]), 4.5, fill=PIVOT)
        else:
            pic.rrect(tb, 8, outline=GREEN, w=3)
            pic.text(((tb[0] + tb[2]) / 2, (tb[1] + tb[3]) / 2), "+", 36, GREEN, anchor="mm", kind="num")
        # Names
        nx = px0 + 150
        if len(names) == 1:
            pic.mono((nx, cy), names[0], 28)
        else:
            pic.mono((nx, cy - 18), names[0], 26)
            pic.text((nx + 6, cy + 22), names[1], 22, MUTED, kind="mono", anchor="lm")
        pic.text((nx + 560, cy), zh, 30, INK, anchor="lm")
        # Tag
        tx = px1 - 160
        if st == "new2":
            pic.tag((tx, cy), "new", text="+2 新", anchor="r")
        elif st == "new5":
            pic.tag((tx, cy), "new", text="+5 新", anchor="r")
        elif st == "new":
            pic.tag((tx, cy), "new", text="新", anchor="r")
        else:
            pic.tag((tx, cy), st, anchor="r")
        # Procreate's visibility box
        pic.rrect((px1 - 74, cy - 17, px1 - 40, cy + 17), 7, fill=(52, 120, 246))
        pic.line([(px1 - 66, cy), (px1 - 59, cy + 8), (px1 - 47, cy - 8)], WHITE, 3)
    # Up / down markers
    pic.arrow((44, top + rh * len(LAYERS) - 30), (44, top + 26), MUTED, 3, 16)
    pic.text((44, top - 4), "上", 28, MUTED, anchor="mm", bold=True)
    pic.text((44, top + rh * len(LAYERS) - 4), "下", 28, MUTED, anchor="mm", bold=True)
    yb = top + rh * len(LAYERS) + 40
    pic.lines((120, yb + 4), ["名字照抄：英文小写，「.」后面是样子（比如 hand_near.open）。",
                             "同一个零件的几种样子各占一层，叠在原位，交的时候隐藏也可以。",
                             "不要了：torso（拆成 chest + pelvis），features 和 eye_hi（改成 eye.* 和 mouth.*）。"], 28, INK, gap=1.5)
    pic.save(out, "11-layer-order.png")


FIGURES = {
    "01": lambda o: (parts_map(o, "limbs"), parts_map(o, "body")),
    "02": parts_sheet, "03": torso_split, "04": far_limbs, "05": joint_rule, "06": erase_lines, "07": pivot_dots,
    "08": hands, "09": eyes_mouth, "10": shoulder_cap, "11": layer_order,
}


def main(argv):
    out = OUT
    only = None
    args = list(argv)
    if "--only" in args:
        i = args.index("--only")
        only = args[i + 1].split(",")
        del args[i:i + 2]
    if args:
        out = Path(args[0])
    out.mkdir(parents=True, exist_ok=True)
    for k, f in FIGURES.items():
        if only is None or k in only:
            f(out)


if __name__ == "__main__":
    main(sys.argv[1:])
