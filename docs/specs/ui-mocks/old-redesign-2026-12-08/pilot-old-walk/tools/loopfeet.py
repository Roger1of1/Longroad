import sys, os, numpy as np
from PIL import Image, ImageDraw
d, out = sys.argv[1], sys.argv[2]; step = int(sys.argv[3]) if len(sys.argv) > 3 else 2
fs = sorted(f for f in os.listdir(d) if f.startswith('frame-'))
ims = [Image.open(os.path.join(d, f)).convert('RGBA') for f in fs]
bot = max(im.getbbox()[3] for im in ims); h = 190; w = ims[0].width
idx = list(range(0, len(ims), step)); per = 15; cw, ch = 150, 150
rows = (len(idx) + per - 1) // per
S = Image.new('RGB', (per * cw, rows * (ch + 14)), 'white'); dr = ImageDraw.Draw(S)
for n, i in enumerate(idx):
    c = ims[i].crop((0, bot - h, w, bot + 4)); c = c.resize((cw, round(c.height * cw / c.width)), Image.LANCZOS)
    r, q = divmod(n, per); y = r * (ch + 14) + ch - c.height; S.paste(c, (q * cw, y), c)
    dr.text((q * cw + 3, r * (ch + 14) + ch), str(i), fill=(200, 0, 0))
S.save(out)
