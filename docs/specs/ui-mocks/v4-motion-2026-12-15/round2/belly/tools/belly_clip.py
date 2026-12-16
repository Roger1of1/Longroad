"""The in-place review clip and the join scan for one seated rest.
    belly_clip.py ROUND2_DIR SIT_DIR RISE_DIR SEAT_REST.png SEAT_BLINK_DIR OUT.mp4 [LABEL FONT]
Timeline at 30 fps, every picture with its build.json origin on one stage point, pack scale, plain paper, no road:
stand (rest-middle-stand) 15 frames, sit down (all its frames), seated 40 frames with one blink at frame 12, stand up (all
its frames), stand 15. Scan: the figure's change from the frame before (mean abs grey, premultiplied on paper, over the
figure's box), spikes above 3 x the local median (+-7) and 0.5; and whether the sit's last frame and the rise's first
frame equal the seated rest exactly on the stage. The clip is every second frame (15 fps), H.264 with one keyframe only
(keyint infinite, scenecut 0); OUT.mp4.scan.json holds the scan."""
import sys, os, json, subprocess, numpy as np
from PIL import Image, ImageDraw, ImageFont
R2, SIT, RISE, SEAT, BLINK, OUT = sys.argv[1:7]
label = sys.argv[7] if len(sys.argv) > 7 else None; font = sys.argv[8] if len(sys.argv) > 8 else None
STW, STH, SOX, SOY = 560, 800, 260, 770; PAPER = (244, 240, 230)
def frames(d): return [os.path.join(d, f) for f in sorted(os.listdir(d)) if f.startswith('frame-')]
def org(d): return json.load(open(os.path.join(d, 'build.json')))['originPx']
stand = os.path.join(R2, 'rest-middle-stand'); so = org(stand); seat_o = org(os.path.join(R2, 'rest-middle-seat'))
seq = [(os.path.join(stand, 'rest.png'), so, 'stand')] * 15
seq += [(p, org(SIT), 'sit') for p in frames(SIT)]
bl = frames(BLINK); seat = [(SEAT, seat_o, 'seat')] * 40
for j, p in enumerate(bl): seat[12 + j] = (p, seat_o, 'seat/blink')
seq += seat + [(p, org(RISE), 'rise') for p in frames(RISE)] + [(os.path.join(stand, 'rest.png'), so, 'stand')] * 15
def stage(p, o):
    im = Image.open(p).convert('RGBA'); st = Image.new('RGBA', (STW, STH), (0, 0, 0, 0))
    st.paste(im, (SOX - int(round(o[0])), SOY - int(round(o[1])))); return st
def grey(st):
    a = np.asarray(st).astype(np.float32); return a[..., :3].mean(2) * a[..., 3] / 255 + 240 * (1 - a[..., 3] / 255)
G = []; imgs = []
for p, o, lab in seq:
    st = stage(p, o); imgs.append(st); G.append(grey(st))
d = [0.0] + [float(np.abs(G[k] - G[k - 1]).mean()) for k in range(1, len(G))]
sp = []
for k in range(1, len(d)):
    med = float(np.median(d[max(1, k - 7):k] + d[k + 1:k + 8]))
    if d[k] > 3 * med and d[k] > 0.5: sp.append(dict(frame=k, part=seq[k][2], value=round(d[k], 3), localMedian=round(med, 3)))
seatst = np.asarray(stage(SEAT, seat_o))
i_sit_last = 15 + len(frames(SIT)) - 1; i_rise_first = 15 + len(frames(SIT)) + 40
exact = dict(sitLastEqualsRest=bool((np.asarray(imgs[i_sit_last]) == seatst).all()),
             riseFirstEqualsRest=bool((np.asarray(imgs[i_rise_first]) == seatst).all()))
fd = OUT + '.frames'; os.makedirs(fd, exist_ok=True)
for f in os.listdir(fd): os.remove(os.path.join(fd, f))
fnt = ImageFont.truetype(font, 34) if label and font else None
for n, k in enumerate(range(0, len(imgs), 2)):
    c = Image.new('RGB', (STW, STH), PAPER); c.paste(imgs[k], (0, 0), imgs[k])
    if fnt: ImageDraw.Draw(c).text((20, 16), label, fill=(90, 70, 60), font=fnt)
    c.save(os.path.join(fd, f'{n:04d}.png'))
subprocess.run(['ffmpeg', '-y', '-loglevel', 'error', '-framerate', '15', '-i', os.path.join(fd, '%04d.png'), '-c:v', 'libx264',
                '-preset', 'slow', '-crf', '16', '-x264-params', 'keyint=infinite:scenecut=0', '-pix_fmt', 'yuv420p',
                '-movflags', '+faststart', OUT], check=True)
it = subprocess.run(['ffprobe', '-v', 'error', '-select_streams', 'v:0', '-show_entries', 'frame=pict_type', '-of', 'csv=p=0', OUT],
                    capture_output=True, text=True).stdout.split()
ki = [i for i, t in enumerate(it) if t.strip(',') == 'I']
rep = dict(frames30=len(seq), frames15=len(it), seconds=round(len(it) / 15, 2), iFrames=ki, spikes=sp, maxStep=round(max(d), 3), **exact,
           steps=[round(x, 3) for x in d], parts=[s[2] for s in seq])
json.dump(rep, open(OUT + '.scan.json', 'w'))
print(os.path.basename(OUT), {k: v for k, v in rep.items() if k not in ('steps', 'parts')})
