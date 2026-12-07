"""movemap.py --work DIR LOOP [K]: frame 0 | frame K | |difference| x4 (where it moves), side by side at 2x, and the vertical
shift of the lowest 8 % of the paint (the feet or the seat) between frame 0 and frame K (ECC on alpha), output px.
Writes W/preview/LOOP-moveKK.png. Exit codes: 0 measured; 1 the alignment (ECC) did not converge, so there is no shift to
report (the picture is still written), or an input is missing; 2 usage."""
import sys, os
import numpy as np, cv2
from PIL import Image
sys.path.insert(0, os.path.join(os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__)))), 'lib'))
import workdir  # noqa: E402
W = workdir.init('loops2')
args = workdir.positional(__doc__, 1, 2)
loop = args[0]; K = int(args[1]) if len(args) > 1 else 15
workdir.need(f'{W}/{loop}/frame-{K:02d}.png', f'frame {K} of {loop}')
f0 = np.asarray(Image.open(f'{W}/{loop}/frame-00.png').convert('RGBA')).astype(np.float32) / 255
fk = np.asarray(Image.open(f'{W}/{loop}/frame-{K:02d}.png').convert('RGBA')).astype(np.float32) / 255
pm = lambda a: np.concatenate([a[..., :3] * a[..., 3:], a[..., 3:]], -1)
d = np.abs(pm(fk) - pm(f0)).max(-1)
ys = np.where(f0[..., 3].max(1) > 0.5)[0]; top, bot = ys[0], ys[-1]
band = slice(int(bot - 0.08 * (bot - top)), bot + 4)
a, b = f0[band, :, 3].copy(), fk[band, :, 3].copy()
w = np.eye(2, 3, dtype=np.float32)
aligned = True
try:
    _, w = cv2.findTransformECC(a, b, w, cv2.MOTION_TRANSLATION, (3, 200, 1e-6), None, 3)
except cv2.error as e:
    aligned = False
    print(loop, 'frame', K, 'bottom band shift: FAILED (ECC did not converge:', str(e).strip().splitlines()[-1][:120] + ')',
          'max diff in bottom band:', round(float(d[band].max()), 3), file=sys.stderr)
if aligned:
    print(loop, 'frame', K, 'bottom band shift (x, y) px:', round(float(w[0, 2]), 3), round(float(w[1, 2]), 3),
          'max diff in bottom band:', round(float(d[band].max()), 3))
bg = np.array([200, 215, 235], np.float32) / 255
comp = lambda a: (a[..., :3] * a[..., 3:] + bg * (1 - a[..., 3:]))
heat = np.clip(d * 4, 0, 1)[..., None] * np.array([1, 0, 0]) + (1 - np.clip(d * 4, 0, 1)[..., None]) * comp(f0) * 0.5 + 0.25
out = np.concatenate([comp(f0), comp(fk), heat], 1)
im = Image.fromarray((np.clip(out, 0, 1) * 255).astype(np.uint8))
im = im.resize((im.width * 2, im.height * 2), Image.LANCZOS) if im.height < 500 else im
os.makedirs(f'{W}/preview', exist_ok=True)
im.save(f'{W}/preview/{loop}-move{K:02d}.png')
if not aligned:
    raise SystemExit(workdir.EXIT_FAILED)
