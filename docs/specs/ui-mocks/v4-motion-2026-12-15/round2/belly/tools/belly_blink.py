"""The seated blink on a new rest: the old blink's eye only (an ellipse round the eye, where the figure is opaque), so each
blink frame equals the new rest everywhere else, pixel for pixel.
    belly_blink.py OLD_BLINK_DIR NEW_REST.png OUT_DIR CX,CY,RX,RY"""
import sys, os, numpy as np, cv2
from PIL import Image
src, new_p, out, e = sys.argv[1], sys.argv[2], sys.argv[3], [float(v) for v in sys.argv[4].split(',')]
new = np.asarray(Image.open(new_p).convert('RGBA')); os.makedirs(out, exist_ok=True)
m = np.zeros(new.shape[:2], np.uint8); cv2.ellipse(m, (int(e[0]), int(e[1])), (int(e[2]), int(e[3])), 0, 0, 360, 1, -1)
m = (m > 0) & (new[..., 3] == 255)
for f in sorted(x for x in os.listdir(src) if x.startswith('frame-')):
    bl = np.asarray(Image.open(os.path.join(src, f)).convert('RGBA'))
    o = new.copy(); o[m, :3] = bl[m, :3]
    Image.fromarray(o, 'RGBA').save(os.path.join(out, f))
    print(f, 'eye px changed', int((o != new).any(2).sum()), 'outside the ellipse', int(((o != new).any(2) & ~m).sum()))
