"""Per source frame of a matted clip: frame-to-frame change, change from the first frame and from the last (mean abs of
premultiplied grey over the figure's union box, 0-255), at quarter size.  r2_motion.py MATTE_DIR"""
import sys, os, numpy as np, cv2
from PIL import Image
d = sys.argv[1]; fs = sorted(os.listdir(d))
def g(f):
    a = np.asarray(Image.open(os.path.join(d, f)).convert('RGBA')).astype(np.float32)
    a = cv2.resize(a, None, fx=0.25, fy=0.25, interpolation=cv2.INTER_AREA)
    return a[..., :3].mean(2) * a[..., 3] / 255 + (255 - a[..., 3])
G = [g(f) for f in fs]
box = np.any([x < 250 for x in G], 0)
step = [0] + [float(np.abs(G[i] - G[i - 1])[box].mean()) for i in range(1, len(G))]
f0 = [float(np.abs(x - G[0])[box].mean()) for x in G]; fl = [float(np.abs(x - G[-1])[box].mean()) for x in G]
for i in range(len(G)):
    print(i, round(step[i], 2), round(f0[i], 2), round(fl[i], 2))
