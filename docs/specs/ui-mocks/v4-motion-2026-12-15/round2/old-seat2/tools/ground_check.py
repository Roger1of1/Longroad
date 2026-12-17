"""Per frame of a changed clip: ground contact and the head's height.
    ground_check.py mid|old DIR OUT.json
mid: the coat's lowest ink (left of the feet) and the shoes' lowest ink (the right 120 px of the figure's bottom),
     checked in the seated frames (the coat within 3 px of the ground);
old: his body's lowest ink (trousers and shoes), the cane's lowest ink (wood) and his hand's (skin, when it is down at
     the ground), checked when the cane lies on the floor (flat: over 150 px long, under 45 px tall, its bottom the lowest ink).
For each: the ground line (originPx y - 1) and the difference of each lowest ink to it, and whether all lie within 2 px
of one line; the head's top above the ground and its frame-to-frame step (a step above 3 x the local median and 1.5 px
is flagged)."""
import sys, os, json, numpy as np, cv2
from PIL import Image
fig, d, out = sys.argv[1:4]
b = json.load(open(os.path.join(d, 'build.json'))); gy = b['originPx'][1] - 1
fs = sorted(f for f in os.listdir(d) if f.startswith('frame-'))
rows = []
for f in fs:
    a = np.asarray(Image.open(os.path.join(d, f)).convert('RGBA')).astype(int); al = a[..., 3] >= 128
    ys = np.where(al.any(1))[0]; top = int(ys.min()); low = int(ys.max())
    r, g, bb = a[..., 0], a[..., 1], a[..., 2]
    if fig == 'mid':
        lowband = al[low - 60:low + 1]; xr = np.where(lowband.any(0))[0].max()
        feet = al.copy(); feet[:, :max(0, xr - 120)] = False
        coat = al.copy(); coat[:, max(0, xr - 120):] = False
        fb = int(np.where(feet.any(1))[0].max()); cb = int(np.where(coat.any(1))[0].max()) if coat.any() else fb
        parts = dict(coat=cb, feet=fb); applies = cb >= gy - 3                 # seated: the coat on the ground
    else:
        wood = (r > 140) & (g - bb > 30) & (r - bb > 60) & (r < 215) & al
        wood[:max(0, low - 45)] = False                                  # the cane on the floor lies in the bottom 45 px
        import cv2
        near = cv2.dilate(wood.astype(np.uint8), np.ones((7, 7), np.uint8)) > 0       # the cane with its outline
        dark = (r + g + bb < 400) & (g - bb < 28) & al & ~near
        bodyb = int(np.where(dark.any(1))[0].max()) if dark.any() else low
        wb = int(np.where((near & al).any(1))[0].max()) if wood.any() else None
        flat = wood.any() and (np.ptp(np.where(wood.any(0))[0]) > 150) and (np.ptp(np.where(wood.any(1))[0]) < 45)
        skin = (r > 220) & (g > 180) & (bb > 140) & al
        hb = int(np.where(skin.any(1))[0].max()) if skin.any() else None
        parts = dict(body=bodyb) | (dict(cane=wb) if wb is not None else {}) | (dict(hand=hb) if hb is not None and hb >= low - 6 else {})
        applies = bool(flat) and wb is not None and wb >= low - 3          # the cane lying on the floor
    if fig == 'old':                                                    # the head: the top of what is over 25 px thick (the cane can rise above it)
        thick = cv2.morphologyEx(al.astype(np.uint8), cv2.MORPH_OPEN, np.ones((25, 25), np.uint8)) > 0   # no cane (about 10 px wide)
        headtop = int(np.where(thick.any(1))[0].min()) if thick.any() else top
    else:
        headtop = top
    offs = {k: v - gy for k, v in parts.items()}
    rows.append(dict(frame=f, headAboveGround=gy - headtop, lowest=low - gy, inkUnderGroundPx=max(0, low - gy - 1), **{k + 'ToGround': v for k, v in offs.items()},
                     applies=bool(applies), withinTwoPx=bool(max(parts.values()) - min(parts.values()) <= 2) if applies else None))
h = np.array([r_['headAboveGround'] for r_ in rows], float); st = np.abs(np.diff(h)); flags = []
for k in range(len(st)):
    med = float(np.median(np.concatenate([st[max(0, k - 7):k], st[k + 1:k + 8]])))
    if st[k] > 3 * max(med, 0.3) and st[k] > 1.5: flags.append(dict(frame=k + 1, step=float(st[k]), localMedian=med))
res = dict(groundRow=gy, frames=rows, headSteps=flags)
json.dump(res, open(out, 'w'), indent=0)
nc = [r_['frame'] for r_ in rows if r_['withinTwoPx'] is False]; na = sum(1 for r_ in rows if r_['applies'])
under = max(r_['inkUnderGroundPx'] for r_ in rows)
print(os.path.basename(d.rstrip('/')), 'deepest ink under the ground', under, 'px; contact frames', na, '; not within 2 px:', len(nc), (nc[0], nc[-1]) if nc else '', '| head steps flagged:', flags[:6])
