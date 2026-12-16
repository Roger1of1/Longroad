"""The in-place review clip with a ground line and a soft shadow, and its scan.
    ground_clip.py STAND_REST_DIR SIT_DIR RISE_DIR SEAT_REST.png SEAT_BLINK_DIR SEAT_ORIGIN_X,Y OUT.mp4 LABEL FONT
Timeline at 30 fps, every picture with its origin on one stage point (pack scale, plain paper, no road): stand 15
frames, sit down, seated 40 frames with one blink at 12, stand up, stand 15. A thin ground line at the origin row, and a
soft shadow under the ink that touches it (its width from the figure's lowest 6 rows). Scan: the figure's change from
the frame before (spikes above 3 x the local median and 0.5), the sit's last and the rise's first frame against the seat
rest. Written at 15 fps (every second frame), H.264 with one keyframe (keyint infinite, scenecut 0)."""
import sys, os, json, subprocess, numpy as np, cv2
from PIL import Image, ImageDraw, ImageFont, ImageFilter
STAND, SIT, RISE, SEAT, BLINK, so_, OUT, label, font = sys.argv[1:10]
seat_o = [float(v) for v in so_.split(',')]
STW, STH, SOX, SOY = 600, 820, 280, 780; PAPER = (244, 240, 230)
def frames(d): return [os.path.join(d, f) for f in sorted(os.listdir(d)) if f.startswith('frame-')]
def org(d): return json.load(open(os.path.join(d, 'build.json')))['originPx']
seq = [(os.path.join(STAND, 'rest.png'), org(STAND), 'stand')] * 15 + [(p, org(SIT), 'sit') for p in frames(SIT)]
seat = [(SEAT, seat_o, 'seat')] * 40
for j, p in enumerate(frames(BLINK)): seat[12 + j] = (p, seat_o, 'seat/blink')
seq += seat + [(p, org(RISE), 'rise') for p in frames(RISE)] + [(os.path.join(STAND, 'rest.png'), org(STAND), 'stand')] * 15
def stage(p, o):
    im = Image.open(p).convert('RGBA'); st = Image.new('RGBA', (STW, STH), (0, 0, 0, 0))
    st.paste(im, (SOX - int(round(o[0])), SOY - int(round(o[1])))); return st
imgs = [stage(p, o) for p, o, _ in seq]
def grey(st):
    a = np.asarray(st).astype(np.float32); return a[..., :3].mean(2) * a[..., 3] / 255 + 240 * (1 - a[..., 3] / 255)
G = [grey(i) for i in imgs]
d = [0.0] + [float(np.abs(G[k] - G[k - 1]).mean()) for k in range(1, len(G))]
sp = []
for k in range(1, len(d)):
    med = float(np.median(d[max(1, k - 7):k] + d[k + 1:k + 8]))
    if d[k] > 3 * med and d[k] > 0.5: sp.append(dict(frame=k, part=seq[k][2], value=round(d[k], 3), localMedian=round(med, 3)))
seatst = np.asarray(stage(SEAT, seat_o)); i1 = 15 + len(frames(SIT)) - 1; i2 = i1 + 1 + 40
exact = dict(sitLastEqualsRest=bool((np.asarray(imgs[i1]) == seatst).all()), riseFirstEqualsRest=bool((np.asarray(imgs[i2]) == seatst).all()))
fd = OUT + '.frames'; os.makedirs(fd, exist_ok=True)
fnt = ImageFont.truetype(font, 34)
gyl = SOY - 1
for n, k in enumerate(range(0, len(imgs), 2)):
    c = Image.new('RGBA', (STW, STH), PAPER + (255,))
    a = np.asarray(imgs[k])[..., 3] >= 128; low = np.where(a[gyl - 6:gyl + 2].any(0))[0]
    if len(low):
        sh = Image.new('RGBA', (STW, STH), (0, 0, 0, 0)); x0, x1 = low.min(), low.max()
        ImageDraw.Draw(sh).ellipse([x0 - 8, gyl - 5, x1 + 8, gyl + 6], fill=(110, 85, 60, 70)); c.alpha_composite(sh.filter(ImageFilter.GaussianBlur(3)))
    ImageDraw.Draw(c).line([(0, gyl + 1), (STW, gyl + 1)], fill=(150, 135, 120, 255), width=1)
    c.alpha_composite(imgs[k]); ImageDraw.Draw(c).text((20, 16), label, fill=(90, 70, 60), font=fnt)
    c.convert('RGB').save(os.path.join(fd, f'{n:04d}.png'))
subprocess.run(['ffmpeg', '-y', '-loglevel', 'error', '-framerate', '15', '-i', os.path.join(fd, '%04d.png'), '-c:v', 'libx264',
                '-preset', 'slow', '-crf', '16', '-x264-params', 'keyint=infinite:scenecut=0', '-pix_fmt', 'yuv420p',
                '-movflags', '+faststart', OUT], check=True)
it = subprocess.run(['ffprobe', '-v', 'error', '-select_streams', 'v:0', '-show_entries', 'frame=pict_type', '-of', 'csv=p=0', OUT],
                    capture_output=True, text=True).stdout.split()
rep = dict(frames30=len(seq), frames15=len(it), seconds=round(len(it) / 15, 2), iFrames=[i for i, t in enumerate(it) if t.strip(',') == 'I'],
           spikes=sp, maxStep=round(max(d), 3), **exact, steps=[round(x, 3) for x in d], parts=[s[2] for s in seq])
json.dump(rep, open(OUT + '.scan.json', 'w')); print(os.path.basename(OUT), {k: v for k, v in rep.items() if k not in ('steps', 'parts')})
