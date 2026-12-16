"""Composite a nano-banana belly edit back onto the seated rest: only the coat front changes.
    belly_comp.py REST.png KEY.png EDIT.png CROP_X,CROP_Y,CROP_W OUT_DIR NAME
KEY.png: the rest's source frame on blue (720 x 1280, round2/keys/middle-seat.png). EDIT.png: nano-banana's output for the
square crop of KEY at CROP_X,CROP_Y (CROP_W px wide). Steps:
1. the edit is scaled to the crop's size, put back into the key's frame and registered to it (sub-pixel translation by
   phase correlation over the head, scarf and legs, the belly masked out);
2. it is matted with the same matte as every frame (tools/figure-frames/ingest/matte.py, the outfit's key background);
3. it is taken to the pack exactly as the rest was: the rest's own transform from its source frame (scale 0.7742 and
   the offset found by matching the original key's matte to rest.png);
4. inside a soft band round the coat front (5 px either side of the edit's new silhouette edge, and everything the edit
   made transparent, limited to a box round the belly: pack x 175-262, y 160-292) the rest takes the edit's pixels, premultiplied;
   everywhere else rest.png is unchanged, pixel for pixel.
Writes OUT_DIR/NAME.png (the new rest, RGBA) and OUT_DIR/NAME.mask.png, and prints what changed."""
import sys, os, json, numpy as np, cv2
from PIL import Image
REPO = os.environ.get('LONGROAD_REPO') or os.path.abspath(os.path.join(os.path.dirname(os.path.abspath(__file__)), *['..'] * 7))   # round2/belly/tools -> the repository
sys.path.insert(0, os.path.join(REPO, 'tools/figure-frames/ingest')); sys.path.insert(0, os.path.join(REPO, 'tools/widget-bake/generation/lib'))
import matte as MT, outfit  # noqa
rest_p, key_p, edit_p, crop, out, name = sys.argv[1:7]
cx, cy, cw = [int(v) for v in crop.split(',')]
key = np.asarray(Image.open(key_p).convert('RGB')).astype(np.float32)
ed = Image.open(edit_p).convert('RGB').resize((cw, cw), Image.LANCZOS)
full = key.copy(); full[cy:cy + cw, cx:cx + cw] = np.asarray(ed).astype(np.float32)
# 1. register the edit to the key, the belly box (video px) left out
g = lambda a: cv2.cvtColor(a.astype(np.uint8), cv2.COLOR_RGB2GRAY).astype(np.float32)
win = np.zeros(key.shape[:2], np.float32); win[cy + 10:cy + cw - 10, cx + 10:cx + cw - 10] = 1
win[700:900, 300:430] = 0                                    # the belly, in video px
(sx, sy), resp = cv2.phaseCorrelate(g(key) * win, g(full) * win)
full = cv2.warpAffine(full, np.float32([[1, 0, -sx], [0, 1, -sy]]), (720, 1280), flags=cv2.INTER_LINEAR, borderMode=cv2.BORDER_REPLICATE)
full[:cy] = key[:cy]; full[cy + cw:] = key[cy + cw:]; full[:, :cx] = key[:, :cx]; full[:, cx + cw:] = key[:, cx + cw:]
# 2. matte both the same way
bgk = outfit.key_background()
mk, _ = MT.matte(key.astype(np.uint8), background=bgk); me, _ = MT.matte(full.astype(np.uint8), background=bgk)
mk = mk.astype(np.float32); me = me.astype(np.float32)
if mk.max() > 1.5: mk /= 255; me /= 255
# 3. to the pack: the rest's transform, found from the original key's matte
rest = np.asarray(Image.open(rest_p).convert('RGBA')).astype(np.float32) / 255
s = 0.48 / 0.62
dk = cv2.resize(mk, None, fx=s, fy=s, interpolation=cv2.INTER_AREA)
pad = 30; A = cv2.copyMakeBorder(dk[..., 3], pad, pad, pad, pad, cv2.BORDER_CONSTANT, 0)
r = cv2.matchTemplate(A, rest[..., 3], cv2.TM_SQDIFF); _, _, (ox, oy), _ = cv2.minMaxLoc(r); ox -= pad; oy -= pad
pm = lambda m: np.dstack([m[..., :3] * m[..., 3:], m[..., 3]])
def topack(m):
    d = cv2.resize(pm(m), None, fx=s, fy=s, interpolation=cv2.INTER_AREA)
    return d[oy:oy + rest.shape[0], ox:ox + rest.shape[1]]
K, E = topack(mk), topack(me); R = pm(rest)
fit = float(np.abs(K - R).mean())                             # how well the key, so taken, reproduces the rest
# 4. the band: where the edit differs from the key, inside the belly box, softened
box = np.zeros(K.shape[:2], np.float32); box[160:292, 175:262] = 1
ea = (E[..., 3] > 0.5).astype(np.uint8)
edge = (ea - cv2.erode(ea, np.ones((3, 3), np.uint8))) * box.astype(np.uint8)          # the edit's new silhouette edge
gone = ((K[..., 3] - E[..., 3]) > 0.02) * box                                           # what the edit made transparent
zone = (cv2.dilate(edge, cv2.getStructuringElement(cv2.MORPH_ELLIPSE, (11, 11))) > 0) | (gone > 0)
zone = cv2.morphologyEx(zone.astype(np.uint8), cv2.MORPH_CLOSE, np.ones((5, 5), np.uint8))
m = cv2.GaussianBlur(zone.astype(np.float32), (0, 0), 1.2) * box
m = m[..., None]
NEW = R * (1 - m) + (R + (E - K)) * m                          # the edit's change, added to the rest's own pixels
NEW = np.clip(NEW, 0, 1); NEW[..., :3] = np.minimum(NEW[..., :3], NEW[..., 3:])
# specks: inside the band, paint not joined to the figure (the old outline's dots, re-drawn by the edit) is removed
fig = (NEW[..., 3] > 0.05).astype(np.uint8); n, lab, st, _ = cv2.connectedComponentsWithStats(fig, connectivity=8)
main = lab == (1 + np.argmax(st[1:, 4]))
solid = cv2.morphologyEx((NEW[..., 3] > 0.5).astype(np.uint8), cv2.MORPH_OPEN, np.ones((3, 3), np.uint8))
near = cv2.dilate(solid, cv2.getStructuringElement(cv2.MORPH_ELLIPSE, (5, 5))) > 0
speck = (((~main) & (fig > 0)) | (~near & (NEW[..., 3] > 0))) & (m[..., 0] > 0.01)   # loose dots and thin trails off the body
NEW[speck] = 0
specks = int(speck.sum())
al = NEW[..., 3:]; rgb = np.where(al > 1e-4, NEW[..., :3] / np.maximum(al, 1e-4), 0)
outp = np.clip(np.dstack([rgb, al]) * 255 + 0.5, 0, 255).astype(np.uint8)
outp[m[..., 0] < 1e-3] = (rest * 255 + 0.5).astype(np.uint8)[m[..., 0] < 1e-3]      # outside the band: the rest itself
os.makedirs(out, exist_ok=True)
Image.fromarray(outp, 'RGBA').save(os.path.join(out, name + '.png'))
Image.fromarray((m[..., 0] * 255).astype(np.uint8)).save(os.path.join(out, name + '.mask.png'))
info = dict(name=name, edit=os.path.basename(edit_p), registerVideoPx=[round(-sx, 2), round(-sy, 2)], registerResponse=round(float(resp), 3),
            packOffset=[int(ox), int(oy)], keyToRestFit=round(fit, 4), bandPx=int((m[..., 0] > 0.5).sum()),
            alphaRemovedPx=round(float(np.clip(R[..., 3] - NEW[..., 3], 0, 1).sum()), 1),
            specksRemovedPx=specks, unchangedOutsideBand=bool((outp[m[..., 0] < 1e-3] == (rest * 255 + 0.5).astype(np.uint8)[m[..., 0] < 1e-3]).all()))
print(json.dumps(info)); json.dump(info, open(os.path.join(out, name + '.json'), 'w'), indent=1)
