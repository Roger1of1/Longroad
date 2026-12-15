"""Round 2: one continuous scene per figure in the coastal layout (examples/coastal-walk/App/CoastalWalk.swift), for review.

    coast2.py TIMELINE.json OUT.mp4 OUT.gif JOURNEY_DIR

Layout as round 1's coast.py: the frame is 1000 scene units tall (1280 x 720 px), bay.jpg (0.061 x the road), dunes.png
(0.29 x), path.png (1 x), the ground at y 723, a soft shadow at the feet, bank.png (1.18 x) over the figure; every picture is
drawn with its build.json originPx at x = 0.435 w on the ground, 1,458 pack units = 281 scene units. No cross-fades: each
frame shows exactly one picture of one element of the timeline, in order:
  {"walk": DIR, "from": K, "frames": N}   loop frames K, K+1, ... (wrapping); the road moves by the loop's roadPxPerFrameList
  {"trans": DIR}                           every frame of a transition; the road moves by its roadPxPerFrameList if it has
                                           one (stop and start: the planted foot's travel), else it stays still
  {"rest": DIR, "frames": N, "blinks": [F, ...]}  rest.png held N frames; at each frame offset F the blink plays once
The road at frame k moves by element k's own travel (pack px -> scene units), so a planted foot never slides.
Also writes OUT.mp4.scan.json: per frame the figure layer's change from the frame before (mean abs, 0-255, over the figure's
box; the road excluded) and the frames above 3 x their local median (+-7 frames, floor 0.5)."""
import json, os, subprocess, sys
import numpy as np
from PIL import Image, ImageDraw, ImageFilter
TL, out_mp4, out_gif, J = sys.argv[1:5]
tl = json.load(open(TL))
base_dir = os.path.dirname(os.path.abspath(TL))
FPS, VW, VH = 30, 1280, 720
U = VH / 1000.0; WU = VW / U; K = 281.0 / 1458.0; GROUND = 723.0; X = 0.435 * WU
# every picture is put on one pack-space stage with its origin at the stage's origin (whole px), and the stage is scaled
# as a whole: two pictures with the same pixels give the same video pixels, whatever their canvases
STW, STH, SOX, SOY = 820, 900, 410, 860
SC = K / 0.48 * U
SW, SH = round(STW * SC), round(STH * SC)
SPOS = (int(round(X * U - SOX * SC)), int(round(GROUND * U - SOY * SC)))
cache = {}
def pic(path, origin):
    key = (path, tuple(origin))
    if key not in cache:
        im = Image.open(path).convert('RGBA'); st = Image.new('RGBA', (STW, STH), (0, 0, 0, 0))
        assert abs(origin[0] - round(origin[0])) < 0.02 and abs(origin[1] - round(origin[1])) < 0.02, (path, origin)
        st.paste(im, (SOX - int(round(origin[0])), SOY - int(round(origin[1]))))
        cache.clear() if len(cache) > 400 else None
        cache[key] = st.resize((SW, SH), Image.LANCZOS)
    return cache[key], SPOS
seq = []          # (picture path, origin, road pack px, label)
for e in tl['timeline']:
    if 'walk' in e:
        d = os.path.join(base_dir, e['walk']); b = json.load(open(os.path.join(d, 'build.json')))
        fs = sorted(f for f in os.listdir(d) if f.startswith('frame-')); road = b['roadPxPerFrameList']
        for i in range(e['frames']):
            k = (e['from'] + i) % len(fs); seq.append((os.path.join(d, fs[k]), b['originPx'], road[k], 'walk'))
    elif 'trans' in e:
        d = os.path.join(base_dir, e['trans']); b = json.load(open(os.path.join(d, 'build.json')))
        fs = sorted(f for f in os.listdir(d) if f.startswith('frame-')); road = b.get('roadPxPerFrameList') or [0.0] * len(fs)
        for k, f in enumerate(fs): seq.append((os.path.join(d, f), b['originPx'], road[k], os.path.basename(d)))
    else:
        d = os.path.join(base_dir, e['rest']); b = json.load(open(os.path.join(d, 'build.json')))
        bl = sorted(os.listdir(os.path.join(d, 'blink'))); bl = [f for f in bl if f.startswith('frame-')]
        frames = [os.path.join(d, 'rest.png')] * e['frames']
        for f0 in e.get('blinks', []):
            for j, f in enumerate(bl): frames[f0 + j] = os.path.join(d, 'blink', f)
        for p in frames: seq.append((p, b['originPx'], 0.0, os.path.basename(d) + ('/blink' if '/blink/' in p else '')))
# the road during stop and start: a centred 5-frame average (over the whole timeline, walk neighbours included), each
# transition's total kept; the walk's own measured speeds are left as they are
road_raw = np.array([q[2] for q in seq]); road_sm = road_raw.copy(); slip = {}
labs = [q[3] for q in seq]
k = 0
while k < len(seq):
    j = k
    while j < len(seq) and labs[j] == labs[k]: j += 1
    if labs[k] not in ('walk',) and road_raw[k:j].sum() > 0:
        best = None
        for hw in (2, 1):                                   # a 5-frame average, else 3 if the foot would drift more than 1 px
            avg = np.array([road_raw[max(0, i - hw):i + hw + 1].mean() for i in range(k, j)])
            if avg.sum() > 0: avg *= road_raw[k:j].sum() / avg.sum()
            dev = float(np.abs(np.cumsum(avg) - np.cumsum(road_raw[k:j])).max() / 0.48 * K * U)
            if best is None or dev < best[1]: best = (avg, dev, 2 * hw + 1)
            if dev <= 1.0: best = (avg, dev, 2 * hw + 1); break
        road_sm[k:j] = best[0]
        slip[labs[k]] = dict(windowFrames=best[2], footDriftVideoPx=round(best[1], 2))
    k = j
seq = [(q[0], q[1], float(road_sm[i]), q[3]) for i, q in enumerate(seq)]
def layer(name, w, h): return Image.open(os.path.join(J, name)).convert('RGBA').resize((round(w * U), round(h * U)), Image.LANCZOS)
bay, dunes, path_, bank = layer('bay.jpg', 2571, 857), layer('dunes.png', 967, 148), layer('path.png', 1380, 132), layer('bank.png', 1547, 300)
shadow = Image.new('RGBA', (VW, VH), (0, 0, 0, 0))
ImageDraw.Draw(shadow).ellipse([(X - 50) * U, (GROUND - 4) * U, (X + 62) * U, (GROUND + 7) * U], fill=(120, 80, 40, 56))
shadow = shadow.filter(ImageFilter.GaussianBlur(1.5))
import cv2
def place(canvas, img, xs, top):
    """img drawn at each x of xs (video px, sub-pixel) at row top*U: whole px first, then the shared fraction by a linear
    resample of the layer, so a slow layer glides instead of stepping a pixel at a time"""
    fr = xs[0] - np.floor(xs[0]); x0 = int(np.floor(xs[0]))
    lay = Image.new('RGBA', (VW + 4, VH), (0, 0, 0, 0))
    for n in range(len(xs)):                       # every tile at a whole-pixel step from the first: one shared fraction
        xi = x0 + n * img.width + 2
        if -img.width < xi < VW + 4: lay.alpha_composite(img, (xi, int(round(top * U))))
    a = np.asarray(lay).astype(np.float32); a[..., :3] *= a[..., 3:] / 255
    a = cv2.warpAffine(a, np.float32([[1, 0, fr - 2], [0, 1, 0]]), (VW, VH), flags=cv2.INTER_CUBIC, borderValue=0)
    a = np.clip(a, 0, 255); al = a[..., 3:]; a[..., :3] = np.where(al > 0, a[..., :3] * 255 / np.maximum(al, 1e-3), 0)
    canvas.alpha_composite(Image.fromarray(np.clip(a + 0.5, 0, 255).astype(np.uint8), 'RGBA'))
def strip(canvas, img, unit_w, top, shift):
    start = -((shift * U) % img.width); xs = []           # tiles img.width px apart (the strip's own width)
    while start < VW: xs.append(start); start += img.width
    place(canvas, img, xs, top)
fd = out_mp4 + '.frames'; os.makedirs(fd, exist_ok=True)
for f in os.listdir(fd): os.remove(os.path.join(fd, f))
cam = 0.0; prev = None; diffs = []; box = (int(X * U - 140), int((GROUND - 300) * U), int(X * U + 160), int((GROUND + 8) * U))
for k, (p, o, road, lab) in enumerate(seq):
    cam += road / 0.48 * K
    frame = Image.new('RGBA', (VW, VH), (255, 255, 255, 255))
    lighthouse = WU * 0.86 - cam * 0.061
    place(frame, bay, [(lighthouse - 1522.0 / 724.0 * 857.0) * U], 0)
    strip(frame, dunes, 967, 555, 236 + 0.29 * cam); strip(frame, path_, 1380, GROUND - 61, cam + 14)
    frame.alpha_composite(shadow)
    im, pos = pic(p, o)
    fig = Image.new('RGBA', (VW, VH), (0, 0, 0, 0)); fig.alpha_composite(im, pos)
    frame.alpha_composite(fig)
    strip(frame, bank, 1547, GROUND - 18, 25 + 1.18 * cam)
    frame.convert('RGB').save(os.path.join(fd, f'{k:04d}.png'))
    fa = np.asarray(fig.crop(box)).astype(np.float32); g = fa[..., :3].mean(2) * fa[..., 3] / 255 + (255 - fa[..., 3])
    diffs.append(0.0 if prev is None else float(np.abs(g - prev).mean())); prev = g
d = np.array(diffs); flags = []
for k in range(1, len(d)):
    med = float(np.median(d[max(1, k - 7):k + 8]))
    if d[k] > 3 * max(med, 0.5 / 3) and d[k] > 0.5: flags.append(dict(frame=k, t=round(k / FPS, 2), diff=round(d[k], 2), localMedian=round(med, 2), element=seq[k][3], prev=seq[k - 1][3]))
json.dump(dict(frames=len(seq), seconds=round(len(seq) / FPS, 2), diff=[round(x, 3) for x in d], labels=[s[3] for s in seq],
               road=[round(s[2], 3) for s in seq], roadSmoothing='centred 5-frame average in stop and start (3 where 5 would let the planted foot drift over 1 px), totals kept', footSlipVideoPx=slip, flagged=flags), open(out_mp4 + '.scan.json', 'w'), indent=0)
subprocess.run(['ffmpeg', '-y', '-loglevel', 'error', '-framerate', str(FPS), '-i', os.path.join(fd, '%04d.png'), '-c:v', 'libx264',
                '-preset', 'slow', '-crf', '16', '-g', '9999', '-keyint_min', '9999', '-sc_threshold', '0',
                '-pix_fmt', 'yuv420p', '-movflags', '+faststart', out_mp4], check=True)
subprocess.run(['ffmpeg', '-y', '-loglevel', 'error', '-i', out_mp4, '-vf',
                'fps=15,scale=640:-1:flags=lanczos,split[a][b];[a]palettegen=max_colors=160[p];[b][p]paletteuse=dither=none', out_gif], check=True)
print(out_mp4, len(seq), 'frames', round(len(seq) / FPS, 2), 's; flagged', len(flags))
for f in flags: print(' ', f)
