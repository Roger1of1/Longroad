"""Make a transition's frames that were the old rest exactly the new rest: for each frame of SRC_DIR that is OLD (placed by
origin; within 2 levels of visible colour and alpha: round 2 saved its end frames through a premultiplied round trip), the same frame of OUT_DIR becomes NEW placed by origin (everything outside the rest's box clear).
    place_rest.py SRC_DIR OUT_DIR OLD.png NEW.png REST_ORIGIN_X,REST_ORIGIN_Y [NEW_ORIGIN_X,NEW_ORIGIN_Y]"""
import sys, os, json, numpy as np
from PIL import Image
src, out, old_p, new_p, ro = sys.argv[1:6]
rox, roy = [float(v) for v in ro.split(',')]
nox, noy = [float(v) for v in sys.argv[6].split(',')] if len(sys.argv) > 6 else (rox, roy)
old = np.asarray(Image.open(old_p).convert('RGBA')); new = np.asarray(Image.open(new_p).convert('RGBA'))
ox, oy = json.load(open(os.path.join(src, 'build.json')))['originPx']
done = []
for f in sorted(x for x in os.listdir(src) if x.startswith('frame-')):
    a = np.asarray(Image.open(os.path.join(src, f)).convert('RGBA')); H, W = a.shape[:2]
    dx, dy = int(round(ox - rox)), int(round(oy - roy))
    pad = np.zeros((H + 1200, W + 1200, 4), np.uint8); pad[600:600 + H, 600:600 + W] = a
    seg = pad[600 + dy:600 + dy + old.shape[0], 600 + dx:600 + dx + old.shape[1]]
    inside = pad[600 + dy:600 + dy + old.shape[0], 600 + dx:600 + dx + old.shape[1], 3].astype(int).sum()
    vis = lambda x: x[..., :3].astype(int) * x[..., 3:].astype(int) // 255
    same = seg.shape == old.shape and np.abs(vis(seg) - vis(old)).max() <= 2 and np.abs(seg[..., 3].astype(int) - old[..., 3].astype(int)).max() <= 2
    if same and inside == a[..., 3].astype(int).sum():
        o = np.zeros((H + 1200, W + 1200, 4), np.uint8); ndx, ndy = int(round(ox - nox)), int(round(oy - noy))
        o[600 + ndy:600 + ndy + new.shape[0], 600 + ndx:600 + ndx + new.shape[1]] = new
        Image.fromarray(o[600:600 + H, 600:600 + W], 'RGBA').save(os.path.join(out, f)); done.append(f)
print(os.path.basename(out.rstrip('/')), 'frames set to the new rest exactly:', done)
