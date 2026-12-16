"""Zoomed torso tiles (3x) of every changing frame of a candidate's sit (72-95) and rise (0-8), on paper.
    belly_tiles.py CAND_DIR OUT.png"""
import sys, os, json
from PIL import Image, ImageDraw
c, out = sys.argv[1], sys.argv[2]; tiles = []
for t, ks in (('middle-sit', range(72, 96)), ('middle-rise', range(0, 9))):
    d = os.path.join(c, t); b = json.load(open(os.path.join(d, 'build.json'))); ox, oy = b['originPx']
    fs = sorted(f for f in os.listdir(d) if f.startswith('frame-'))
    for k in ks:
        im = Image.open(os.path.join(d, fs[k])).convert('RGBA'); x0, y0 = int(ox - 221 + 180), int(oy - 498 + 170)
        tile = Image.new('RGB', (90, 110), (244, 240, 230)); cr = im.crop((x0, y0, x0 + 90, y0 + 110)); tile.paste(cr, (0, 0), cr)
        tiles.append((tile.resize((270, 330), Image.LANCZOS), f'{t[7:]} {k}'))
cols = 11; rows = (len(tiles) + cols - 1) // cols
S = Image.new('RGB', (cols * 270, rows * 346), 'white'); dr = ImageDraw.Draw(S)
for n, (tl, lab) in enumerate(tiles):
    r, q = divmod(n, cols); S.paste(tl, (q * 270, r * 346)); dr.text((q * 270 + 4, r * 346 + 332), lab, fill=(200, 0, 0))
S.save(out); print(out, S.size)
