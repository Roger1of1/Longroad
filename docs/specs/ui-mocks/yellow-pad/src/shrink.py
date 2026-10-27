"""Keep every render under 1 MB without a palette: a PNG over the limit drops the lowest bit of each channel (±1 level,
invisible), then a second bit if it is still over. Full RGB stays, so small saturated areas (the scarf) keep their colour,
which a 256-colour palette did not.

    python3 shrink.py            # after `node render.js`; touches only ../png/*.png over LIMIT bytes

Only the comparisons (two watercolors side by side at 2x) need it.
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
    for bits in (7, 6):
        mask = (0xFF << (8 - bits)) & 0xFF
        half = (1 << (8 - bits)) >> 1
        b = io.BytesIO()
        im.point(lambda v: (v & mask) + half).save(b, 'PNG', optimize=True)
        if len(b.getvalue()) <= LIMIT:
            break
    with open(path, 'wb') as f:
        f.write(b.getvalue())
    print('%s: %d KB -> %d KB (%d bits per channel)' % (os.path.basename(path), size // 1024, len(b.getvalue()) // 1024, bits))
