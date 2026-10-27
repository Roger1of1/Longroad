"""Keep every render under 1 MB: a PNG over the limit is reduced to a 256-colour palette (fast octree, which keeps small saturated areas such as the scarf) with Floyd-Steinberg dithering.

    python3 shrink.py            # after `node render.js`; touches only ../png/*.png over LIMIT bytes

Only the picture comparison (two watercolors at 2x) needs it; the dithering is invisible at phone size.
"""
import glob
import io
import os

from PIL import Image

LIMIT = 1_000_000
HERE = os.path.dirname(os.path.abspath(__file__))

for path in sorted(glob.glob(os.path.join(HERE, '..', 'png', '*.png'))):
    size = os.path.getsize(path)
    if size <= LIMIT:
        continue
    im = Image.open(path).convert('RGB')
    q = im.quantize(colors=256, method=Image.Quantize.FASTOCTREE, dither=Image.Dither.FLOYDSTEINBERG)
    b = io.BytesIO()
    q.save(b, 'PNG', optimize=True)
    with open(path, 'wb') as f:
        f.write(b.getvalue())
    print('%s: %d KB -> %d KB' % (os.path.basename(path), size // 1024, len(b.getvalue()) // 1024))
