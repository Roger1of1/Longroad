"""Compose the Home picture for the mock from the app's own watercolor art.

Mirrors the geometry of `WatercolorRenderer` (Sources/SceneRendering): `PlaceholderLayout` with the app-screen metrics,
the sky and hill washes scaled to fill, the hill masked under the ground line, the pencil line, the projection dashes,
the sun at the weather place and the illustrator's figure standing on the line at u. Drawn at 4x and reduced to 2x so
the PNG renders stay sharp. Example state: gentle slope (5 degrees), steady spirit, clear sky, u = 0.62, projected 0.86.
"""
import math
import os
import sys
from PIL import Image, ImageDraw

RES = os.path.join(os.path.dirname(os.path.abspath(__file__)), '..', '..', '..', '..', '..', 'Sources', 'SceneRendering', 'Resources')
# The figure's five pieces are composed from its parts since 28 October 2026 (tools/watercolor-art/figure_parts.py).
sys.path.insert(0, os.path.join(os.path.dirname(os.path.abspath(__file__)), '..', '..', '..', '..', '..', 'tools', 'watercolor-art'))
import figure_parts  # noqa: E402

# App-screen canvas metrics (SceneTheme+Placeholder.swift, case .appScreen).
M = dict(slopeStartX=0.1, slopeEndX=0.84, baselineY=0.7, topMarginY=0.12, figureSize=0.26,
         weatherCenterX=0.82, weatherCenterY=0.12, weatherSize=0.2)
GENTLE_DEG = 5.0           # SceneConstants.Scene.Slope.gentleDegrees
FIG_SHARE = 1.2            # WatercolorArt.figureHeightShare
FIG_PX = (321, 584)        # figure_parts.LEGACY_SIZE: the five pieces' frame (the app's until 28 October 2026)
FEET = (151.75, 578.5)
HIP = (150, 345)
NECK = (186, 114)
SUN_W = 1.9                # WatercolorArt.Weather.sunWidth


def art(name, dark=False):
    p = os.path.join(RES, 'watercolor-%s%s.png' % (name, '-dark' if dark else ''))
    if dark and not os.path.exists(p):
        p = os.path.join(RES, 'watercolor-%s.png' % name)
    return Image.open(p).convert('RGBA')


def fill(img, w, h):
    """scaledToFill + clipped, centred (SwiftUI)."""
    s = max(w / img.width, h / img.height)
    r = img.resize((max(1, round(img.width * s)), max(1, round(img.height * s))), Image.LANCZOS)
    x = (r.width - w) // 2
    y = (r.height - h) // 2
    return r.crop((x, y, x + w, y + h))


def rotate_about(img, deg_clockwise, pivot):
    # SwiftUI's rotationEffect turns clockwise for positive degrees; PIL turns counter-clockwise.
    return img.rotate(-deg_clockwise, resample=Image.BICUBIC, center=pivot)


def figure(spine_deg, head_deg):
    legs, torso, head, tail, collar = (figure_parts.legacy_piece(n) for n in ('legs', 'torso', 'head', 'scarf-tail', 'scarf-collar'))
    upper = Image.new('RGBA', FIG_PX, (0, 0, 0, 0))
    upper.alpha_composite(torso)
    upper.alpha_composite(rotate_about(head, head_deg, NECK))
    upper.alpha_composite(tail)
    upper.alpha_composite(collar)
    upper = rotate_about(upper, spine_deg, HIP)
    out = Image.new('RGBA', FIG_PX, (0, 0, 0, 0))
    out.alpha_composite(legs)
    out.alpha_composite(upper)
    return out


def compose(w_pt, h_pt, dark=False, u=0.62, u_proj=0.86, spine_deg=4.0, head_deg=-3.0, out_scale=2, work_scale=4,
            layout=None):
    """A w x h picture. The scene is laid out in `layout` = (x, y, w, h) inside it (default: the whole frame); the sky,
    the hill and the ground line always fill the whole frame. P1 insets the layout so the sun and the figure stay clear
    of the wash edge; P2 lays it out below the status bar while the sky runs up under it."""
    K = work_scale
    W, H = round(w_pt * K), round(h_pt * K)
    lx, ly, lw, lh = layout or (0.0, 0.0, w_pt, h_pt)
    short = min(lw, lh)
    fig_box = short * M['figureSize']
    start_x = lx + max(lw * M['slopeStartX'], fig_box / 2)
    end_x = lx + min(lw * M['slopeEndX'], lw - fig_box / 2)
    base = ly + lh * M['baselineY']
    rad = math.radians(GENTLE_DEG)
    avail = max(base - ly - lh * M['topMarginY'] - fig_box, 0)
    span = min(end_x - start_x, avail / math.tan(rad)) if rad > 0 else end_x - start_x
    g0 = (start_x, base)
    g1 = (start_x + span, base - span * math.tan(rad))
    gp = lambda t: (g0[0] + (g1[0] - g0[0]) * t, g0[1] + (g1[1] - g0[1]) * t)
    poly = [(0, base), g0, g1, (w_pt, g1[1])]

    pic = fill(art('sky-clear', dark), W, H)
    hill = fill(art('hill', dark), W, H)
    mask = Image.new('L', (W, H), 0)
    ImageDraw.Draw(mask).polygon([(x * K, y * K) for x, y in poly] + [(W, H), (0, H)], fill=255)
    pic.paste(hill, (0, 0), mask)

    sun = art('sun', dark)
    sw = short * M['weatherSize'] * SUN_W
    sun = sun.resize((round(sw * K), round(sw * K * sun.height / sun.width)), Image.LANCZOS)
    cx, cy = lx + lw * M['weatherCenterX'], ly + lh * M['weatherCenterY']
    pic.alpha_composite(sun, (round(cx * K - sun.width / 2), round(cy * K - sun.height / 2)))

    lines = Image.new('RGBA', (W, H), (0, 0, 0, 0))
    d = ImageDraw.Draw(lines)
    pencil = (0xE2, 0xD6, 0xC4) if dark else (0x3A, 0x2C, 0x26)
    pw = round(1.6 * K)
    pts = [(x * K, y * K) for x, y in poly]
    d.line(pts, fill=pencil + (round(255 * 0.9),), width=pw, joint='curve')
    ochre = (0xB0, 0x8A, 0x55) if dark else (0xB9, 0x8A, 0x4E)
    up = (-math.sin(rad), -math.cos(rad))
    a = gp(u)
    b = gp(u_proj)
    a = (a[0] + up[0] * 4, a[1] + up[1] * 4)
    b = (b[0] + up[0] * 4, b[1] + up[1] * 4)
    L = math.hypot(b[0] - a[0], b[1] - a[1])
    ux, uy = (b[0] - a[0]) / L, (b[1] - a[1]) / L
    s = 0.0
    while s < L:
        e = min(s + 3, L)
        d.line([((a[0] + ux * s) * K, (a[1] + uy * s) * K), ((a[0] + ux * e) * K, (a[1] + uy * e) * K)],
               fill=ochre + (round(255 * 0.85),), width=round(1.5 * K))
        s += 7
    r = 2.5 * K
    d.ellipse((b[0] * K - r, b[1] * K - r, b[0] * K + r, b[1] * K + r), fill=ochre + (round(255 * 0.85),))
    pic.alpha_composite(lines)

    fh = fig_box * FIG_SHARE
    fw = fh * FIG_PX[0] / FIG_PX[1]
    fig = figure(spine_deg, head_deg).resize((round(fw * K), round(fh * K)), Image.LANCZOS)
    sc = fh / FIG_PX[1]
    foot = gp(u)
    pic.alpha_composite(fig, (round((foot[0] - FEET[0] * sc) * K), round((foot[1] - FEET[1] * sc) * K)))

    return pic.convert('RGB').resize((round(w_pt * out_scale), round(h_pt * out_scale)), Image.LANCZOS)
