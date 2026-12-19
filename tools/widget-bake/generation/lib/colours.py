"""Compare a loop's colours with its still: colours.py --work DIR --lane LANE LOOP STILL.png
Per region of the outfit (outfits/*.json `regions`, by hue/saturation/value of opaque pixels; for the November child: coat
(yellow), scarf (red), trousers (dark brown-red), skin (pale warm)): median HSV in the still and over all frames, and the
frames' spread (frame-to-frame std of the medians). Prints JSON. A region with fewer than 30 pixels is reported as null.
Exit codes: 0 done, 1 an input is missing, 2 usage.
(The sequences lane's sequences/tools/colours.py imports stats() from here.)"""
import os, sys, json
import numpy as np
from PIL import Image

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import workdir  # noqa: E402
import outfit  # noqa: E402
W = workdir.init(None) if __name__ == '__main__' else None


def stats(a):
    h, s, v = outfit.hsv(a[..., :3].astype(np.float32) / 255)
    out = {}
    for k, sel in outfit.region_masks(a).items():
        if sel.sum() < 30:
            out[k] = None; continue
        out[k] = [float(np.median(h[sel])), float(np.median(s[sel])), float(np.median(v[sel])), int(sel.sum())]
    return out


REGIONS = outfit.load()['regions']


def main():
    loop, still = workdir.positional(__doc__, 2, 2)
    d = workdir.need(os.path.join(W, loop), f'loop {loop}')
    workdir.need(still, 'the still')
    report(d, still)


def report(d, still):
    frames = [np.asarray(Image.open(os.path.join(d, f)).convert('RGBA')) for f in sorted(os.listdir(d)) if f.startswith('frame-')]
    st = stats(np.asarray(Image.open(still).convert('RGBA')))
    fs = [stats(a) for a in frames]
    res = {}
    for k in REGIONS:
        vals = np.array([f[k][:3] for f in fs if f[k]])
        res[k] = {'still': [round(x, 3) for x in st[k][:3]] if st[k] else None,
                  'frames': [round(float(x), 3) for x in vals.mean(0)] if len(vals) else None,
                  'spread': [round(float(x), 4) for x in vals.std(0)] if len(vals) else None}
    print(json.dumps(res, indent=1))


if __name__ == '__main__':
    main()
