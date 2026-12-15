"""A figure in the coastal scene, laid out as examples/coastal-walk/App/CoastalWalk.swift, for review.

    coast.py OUT.mp4 OUT.gif JOURNEY_DIR WALK_DIR STAND_DIR SEAT_DIR

The frame is 1000 scene units tall (1280 x 720 px: 0.72 px a unit, w = 1777.8 units wide). Layers, as in CoastalWalk.swift:
bay.jpg 2571 x 857 at top 0, its lighthouse at 0.86 w, moving at 0.061 x the road; dunes.png strip 967 x 148 at y 555,
0.29 x; path.png strip 1380 x 132 at y 662, 1 x; ground at y 723; a soft brown shadow ellipse 112 x 11 at the feet;
bank.png strip 1547 x 300 at y 705, 1.18 x, drawn over the figure. The figure's origin (build.json originPx) stands at
x = 0.435 w on the ground; 1,458 pack units (the grown-up's standing height) are 281 scene units, one scale for every figure.
Timeline, 15 s at 30 fps: 0-6 s walking, the road moving by the walk loop's measured foot travel (build.json
roadPxPerFrameList), 6-10 s standing, 10-15 s seated; 0.3 s cross-fades between states (no sit-down drawing exists)."""
import json, os, subprocess, sys
import numpy as np
from PIL import Image, ImageDraw, ImageFilter

out_mp4, out_gif, J, WALK, STAND, SEAT = sys.argv[1:7]
FPS, SECS = 30, 15
VW, VH = 1280, 720
U = VH / 1000.0                      # video px a scene unit
WU = VW / U                          # frame width in scene units
K = 281.0 / 1458.0                   # scene units a pack unit
GROUND = 723.0
X = 0.435 * WU                       # the figure's origin in scene units


def load(d):
    b = json.load(open(os.path.join(d, 'build.json')))
    fs = sorted(f for f in os.listdir(d) if f.startswith('frame-'))
    s = K / b['pxPerUnit'] * U          # video px a pack canvas px
    fr = []
    for f in fs:
        im = Image.open(os.path.join(d, f)).convert('RGBA')
        fr.append(im.resize((max(1, round(im.width * s)), max(1, round(im.height * s))), Image.LANCZOS))
    return fr, b, s


walk, wb, ws = load(WALK)
stand, sb, ss = load(STAND)
seat, eb, es = load(SEAT)
road = wb.get('roadPxPerFrameList') or [wb.get('roadPxPerFrame', 0.0)] * len(walk)
road_units = [r / wb['pxPerUnit'] * K for r in road]     # scene units a frame


def layer(name, w, h):
    return Image.open(os.path.join(J, name)).convert('RGBA').resize((round(w * U), round(h * U)), Image.LANCZOS)


bay = layer('bay.jpg', 2571, 857)
dunes = layer('dunes.png', 967, 148)
path = layer('path.png', 1380, 132)
bank = layer('bank.png', 1547, 300)
shadow = Image.new('RGBA', (VW, VH), (0, 0, 0, 0))
ImageDraw.Draw(shadow).ellipse([(X - 50) * U, (GROUND - 4) * U, (X + 62) * U, (GROUND + 7) * U], fill=(120, 80, 40, 56))
shadow = shadow.filter(ImageFilter.GaussianBlur(1.5))


def strip(canvas, img, unit_w, top, shift):
    start = -(shift % unit_w)
    while start < WU:
        canvas.alpha_composite(img, (int(round(start * U)), int(round(top * U))))
        start += unit_w


def figure_at(img, b, s):
    ox, oy = b['originPx']
    return img, (int(round(X * U - ox * s)), int(round(GROUND * U - oy * s)))


n = FPS * SECS
cam = 0.0
frames_dir = out_mp4 + '.frames'
os.makedirs(frames_dir, exist_ok=True)
fade = int(0.3 * FPS)
for k in range(n):
    t = k / FPS
    if t < 6:
        cam += road_units[k % len(road_units)]
    base = Image.new('RGBA', (VW, VH), (255, 255, 255, 255))
    lighthouse = WU * 0.86 - cam * 0.061
    base.alpha_composite(bay, (int(round((lighthouse - 1522.0 / 724.0 * 857.0) * U)), 0))
    strip(base, dunes, 967, 555, 236 + 0.29 * cam)
    strip(base, path, 1380, GROUND - 61, cam + 14)
    base.alpha_composite(shadow)
    # which state, and the cross-fades at 6 s and 10 s
    def fig(state, j):
        if state == 'walk': return figure_at(walk[j % len(walk)], wb, ws)
        if state == 'stand': return figure_at(stand[j % len(stand)], sb, ss)
        return figure_at(seat[j % len(seat)], eb, es)
    k6, k10 = 6 * FPS, 10 * FPS
    layers = []
    if k < k6:
        layers = [('walk', k, 1.0)]
    elif k < k6 + fade:
        a = (k - k6 + 1) / (fade + 1); layers = [('walk', k, 1 - a), ('stand', k - k6, a)]
    elif k < k10:
        layers = [('stand', k - k6, 1.0)]
    elif k < k10 + fade:
        a = (k - k10 + 1) / (fade + 1); layers = [('stand', k - k6, 1 - a), ('seat', k - k10, a)]
    else:
        layers = [('seat', k - k10, 1.0)]
    for state, j, a in layers:
        img, pos = fig(state, j)
        if a < 1:
            img = img.copy(); img.putalpha(img.getchannel('A').point(lambda v: int(v * a)))
        base.alpha_composite(img, pos)
    strip(base, bank, 1547, GROUND - 18, 25 + 1.18 * cam)
    base.convert('RGB').save(os.path.join(frames_dir, f'{k:04d}.png'))
subprocess.run(['ffmpeg', '-y', '-loglevel', 'error', '-framerate', str(FPS), '-i', os.path.join(frames_dir, '%04d.png'),
                '-c:v', 'libx264', '-pix_fmt', 'yuv420p', '-crf', '20', '-movflags', '+faststart', out_mp4], check=True)
subprocess.run(['ffmpeg', '-y', '-loglevel', 'error', '-i', out_mp4, '-vf',
                'fps=15,scale=640:-1:flags=lanczos,split[a][b];[a]palettegen=max_colors=160[p];[b][p]paletteuse=dither=none',
                out_gif], check=True)
print(out_mp4, n, 'frames; camera travelled', round(cam, 1), 'scene units in 6 s')
