"""Tile phone screenshots side by side for review: python3 grid.py out.png a.png b.png ..."""
import sys
from PIL import Image
ims = [Image.open(f) for f in sys.argv[2:]]
h = max(i.height for i in ims)
W = sum(i.width for i in ims) + 12 * (len(ims) - 1)
g = Image.new('RGB', (W, h), (227, 230, 225))
x = 0
for i in ims:
    g.paste(i, (x, 0)); x += i.width + 12
g.save(sys.argv[1])
