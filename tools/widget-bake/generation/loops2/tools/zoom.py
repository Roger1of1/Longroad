"""zoom.py LOOP X0 Y0 X1 Y1 [frames...]: rows = un-anchored (work/built/LOOP) and anchored (LOOP), the box at 3x on the sky."""
import sys, os
from PIL import Image
W = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
loop = sys.argv[1]; box = tuple(int(v) for v in sys.argv[2:6]); ks = [int(v) for v in sys.argv[6:]] or [0, 7, 15]
rows = []
for d in (os.path.join(W, 'work', 'built', loop), os.path.join(W, loop)):
    cells = []
    for k in ks:
        im = Image.open(os.path.join(d, f'frame-{k:02d}.png')).convert('RGBA')
        bg = Image.new('RGBA', im.size, (200, 215, 235, 255)); bg.alpha_composite(im)
        c = bg.crop(box); cells.append(c.resize((c.width * 3, c.height * 3), Image.LANCZOS))
    rows.append(cells)
w, h = rows[0][0].size
out = Image.new('RGB', (len(ks) * (w + 6), 2 * (h + 6)), (255, 255, 255))
for r, cells in enumerate(rows):
    for i, c in enumerate(cells):
        out.paste(c.convert('RGB'), (i * (w + 6), r * (h + 6)))
out.save(os.path.join(W, 'preview', f'{loop}-zoom.png'))
