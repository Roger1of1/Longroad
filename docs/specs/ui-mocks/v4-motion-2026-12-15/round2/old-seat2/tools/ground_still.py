"""Before and after, same scale, on white, a thin ground line, every picture standing on it by its origin.
    ground_still.py OUT.png FONT PNG,OX,OY,LABEL [PNG,OX,OY,LABEL ...]"""
import sys
from PIL import Image, ImageDraw, ImageFont
out, font = sys.argv[1], sys.argv[2]; items = [x.rsplit(',', 3) for x in sys.argv[3:]]
ims = [(Image.open(p).convert('RGBA'), float(ox), float(oy), lab) for p, ox, oy, lab in items]
W = max(i.width for i, *_ in ims); top, pad, base = 70, 30, max(oy for _, _, oy, _ in ims) + 70
H = int(base + 30); c = Image.new('RGB', (len(ims) * (W + pad) + pad, H), 'white'); d = ImageDraw.Draw(c); f = ImageFont.truetype(font, 40)
d.line([(0, base - 1), (c.width, base - 1)], fill=(150, 135, 120), width=1)
for k, (im, ox, oy, lab) in enumerate(ims):
    x = pad + k * (W + pad); c.paste(im, (int(x + W / 2 - ox), int(base - oy)), im)
    tw = d.textlength(lab, font=f); d.text((x + (W - tw) / 2, 14), lab, fill=(60, 40, 30), font=f)
c.save(out); print(out, c.size)
