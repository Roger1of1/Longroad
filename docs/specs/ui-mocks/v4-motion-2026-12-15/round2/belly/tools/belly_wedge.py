"""Per frame of a candidate's sit and rise: partly transparent pixels (8% < alpha < 92%) in the wedge, all of them and
those more than 1.5 px from the outline (the 50 % alpha line: a smear, not antialiasing), the belly leaves
(old rest alpha > 200 and new rest alpha < 20, placed by origin, not widened).
    belly_wedge.py OLD_REST NEW_REST SIT_DIR RISE_DIR OUT.json"""
import sys, os, json, numpy as np, cv2
from PIL import Image
old = np.asarray(Image.open(sys.argv[1]).convert('RGBA')).astype(int); new = np.asarray(Image.open(sys.argv[2]).convert('RGBA')).astype(int)
wedge = (old[..., 3] > 200) & (new[..., 3] < 20)
res = dict(wedgePx=int(((old[..., 3] > 200) & (new[..., 3] < 20)).sum()))
for d in sys.argv[3:5]:
    b = json.load(open(os.path.join(d, 'build.json'))); ox, oy = b['originPx']; dx, dy = int(ox - 221), int(oy - 498)
    fs = sorted(f for f in os.listdir(d) if f.startswith('frame-')); cnt = []; far = []
    for f in fs:
        a = np.asarray(Image.open(os.path.join(d, f)).convert('RGBA'))[..., 3].astype(int)
        a = np.pad(a, ((0, 600), (0, 600))); seg = a[dy:dy + old.shape[0], dx:dx + old.shape[1]]
        part = wedge & (seg > 20) & (seg < 235)
        solid = (seg >= 128).astype(np.uint8); line = solid - cv2.erode(solid, np.ones((3, 3), np.uint8))   # the 50 % outline
        dist = cv2.distanceTransform((1 - line).astype(np.uint8), cv2.DIST_L2, 3)
        cnt.append(int(part.sum())); far.append(int((part & (dist > 1.5)).sum()))
    res[os.path.basename(d.rstrip('/'))] = cnt; res[os.path.basename(d.rstrip('/')) + 'BeyondOutline'] = far
json.dump(res, open(sys.argv[5], 'w')); print(res['wedgePx'], 'partial sit 70-95', res['middle-sit'][70:], 'rise 0-10', res['middle-rise'][:11]); print('   beyond 1.5 px of the outline: sit', res['middle-sitBeyondOutline'][70:], 'rise', res['middle-riseBeyondOutline'][:11])
