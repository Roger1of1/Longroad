"""Round 2 Veo keys: each rest picture's and walk frame's source frame (raw, on blue), moved so that its pack origin lands
where the stand's pack origin is in the stand's own source frame (the coastal layout draws every pack at one origin).
    r2_keys.py PACKS_DIR WORK_DIR OUT_DIR"""
import json, os, sys
import numpy as np, cv2
from PIL import Image
P, W, O = sys.argv[1:4]
def vorigin(pack, k=0):
    b = json.load(open(f'{P}/{pack}/build.json'))
    s = b['scale']; src = b['start'] if 'keys' not in b else b['keys'][0]
    files = sorted(os.listdir(f'{W}/work/{b["clip"]}/matte'))
    m = np.asarray(Image.open(f'{W}/work/{b["clip"]}/matte/{files[src]}'))[..., 3].astype(np.float32) / 255
    a = np.asarray(Image.open(f'{P}/{pack}/frame-{k:02d}.png'))[..., 3].astype(np.float32) / 255
    md = cv2.resize(m, None, fx=s, fy=s, interpolation=cv2.INTER_AREA)
    pad = 20
    md = cv2.copyMakeBorder(md, pad, pad, pad, pad, cv2.BORDER_CONSTANT, 0)
    r = cv2.matchTemplate(md, a, cv2.TM_SQDIFF)
    _, _, (ox, oy), _ = cv2.minMaxLoc(r); ox -= pad; oy -= pad
    Ox, Oy = b['originPx']
    raw = f'{W}/work/{b["clip"]}/raw/{files[src]}'
    return np.array([(Ox + ox) / s, (Oy + oy) / s]), raw, b['clip'], src
out = {}
for fig, stand, others in (('mid', 'middle-stand-v4', ('middle-seat-v4', 'middle-walk-v4')),
                           ('old', 'old-stand-v4', ('old-seat-v4a', 'old-walk-v4'))):
    S0, raw, clip, src = vorigin(stand)
    for pack in (stand,) + others:
        V, raw, clip, src = vorigin(pack)
        d = S0 - V
        im = np.asarray(Image.open(raw).convert('RGB'))
        bg = np.median(np.concatenate([im[:8].reshape(-1, 3), im[-8:].reshape(-1, 3), im[:, :8].reshape(-1, 3), im[:, -8:].reshape(-1, 3)]), 0)
        M = np.float32([[1, 0, d[0]], [0, 1, d[1]]])
        sh = cv2.warpAffine(im, M, (im.shape[1], im.shape[0]), flags=cv2.INTER_LINEAR, borderMode=cv2.BORDER_CONSTANT,
                            borderValue=tuple(float(v) for v in bg))
        name = pack.replace('-v4a', '').replace('-v4', '')
        Image.fromarray(sh).save(f'{O}/{name}.png')
        out[name] = dict(pack=pack, clip=clip, sourceFrame=src, videoOrigin=V.round(2).tolist(), shift=d.round(2).tolist())
        print(name, clip, src, V.round(1), d.round(1))
json.dump(out, open(f'{O}/keys.json', 'w'), indent=1)
