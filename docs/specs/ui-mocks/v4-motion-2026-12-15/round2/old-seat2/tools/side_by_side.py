"""Two review clips side by side, each under its own label, played from the same start; the shorter one holds its last
frame until the longer ends. Written at the clips' own rate, H.264 with one keyframe.
    side_by_side.py LEFT.mp4 RIGHT.mp4 OUT.mp4 LEFT_LABEL RIGHT_LABEL FONT"""
import sys, subprocess, numpy as np, cv2
from PIL import Image, ImageDraw, ImageFont
L, R, OUT, ll, rl, font = sys.argv[1:7]
PAPER = (244, 240, 230); INK = (90, 80, 70)

def frames(p):
    cap = cv2.VideoCapture(p); fps = cap.get(cv2.CAP_PROP_FPS); out = []
    while True:
        ok, f = cap.read()
        if not ok: break
        out.append(cv2.cvtColor(f, cv2.COLOR_BGR2RGB))
    return out, fps

a, fa = frames(L); b, fb = frames(R)
assert abs(fa - fb) < 0.01, (fa, fb)
h = max(a[0].shape[0], b[0].shape[0]); w = a[0].shape[1] + b[0].shape[1] + 24; top = 64
W, H = w + (w % 2), h + top + (h + top) % 2
fnt = ImageFont.truetype(font, 34); small = ImageFont.truetype(font, 20)
n = max(len(a), len(b))
cmd = ['ffmpeg', '-y', '-loglevel', 'error', '-f', 'rawvideo', '-pix_fmt', 'rgb24', '-s', f'{W}x{H}', '-r', str(fa), '-i', '-',
       '-c:v', 'libx264', '-pix_fmt', 'yuv420p', '-crf', '20', '-x264-params', 'keyint=infinite:scenecut=0', OUT]
p = subprocess.Popen(cmd, stdin=subprocess.PIPE)
for i in range(n):
    c = Image.new('RGB', (W, H), PAPER); d = ImageDraw.Draw(c)
    fl = a[min(i, len(a) - 1)]; fr = b[min(i, len(b) - 1)]
    c.paste(Image.fromarray(fl), (0, top)); c.paste(Image.fromarray(fr), (fl.shape[1] + 24, top))
    for x0, lab, seq in ((0, ll, a), (fl.shape[1] + 24, rl, b)):
        cw = seq[0].shape[1]
        d.text((x0 + cw // 2, 30), lab, font=fnt, fill=INK, anchor='mm')
        t = min(i, len(seq) - 1) / fa
        d.text((x0 + cw - 12, 30), f'{t:4.1f} s', font=small, fill=INK, anchor='rm')
    d.line([(fl.shape[1] + 12, top), (fl.shape[1] + 12, H - 8)], fill=(210, 204, 192), width=2)
    p.stdin.write(np.asarray(c).tobytes())
p.stdin.close(); p.wait()
print(OUT, n, 'frames', round(n / fa, 2), 's', len(a), len(b))
