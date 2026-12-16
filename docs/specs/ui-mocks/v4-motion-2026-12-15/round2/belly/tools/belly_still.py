"""The side-by-side still for Roger: the current seated rest, then each candidate, same scale, on white, labelled.
    belly_still.py OUT.png FONT REST.png LABEL [PNG LABEL ...]"""
import sys
from PIL import Image, ImageDraw, ImageFont
out, font = sys.argv[1], sys.argv[2]; items = list(zip(sys.argv[3::2], sys.argv[4::2]))
ims = [Image.open(p).convert('RGBA') for p, _ in items]
W, H = max(i.width for i in ims), max(i.height for i in ims); pad, top = 30, 70
c = Image.new('RGB', (len(ims) * (W + pad) + pad, H + top + pad), 'white'); d = ImageDraw.Draw(c)
f = ImageFont.truetype(font, 40)
for k, (im, (_, lab)) in enumerate(zip(ims, items)):
    x = pad + k * (W + pad); c.paste(im, (x, top + H - im.height), im)
    tw = d.textlength(lab, font=f); d.text((x + (W - tw) / 2, 14), lab, fill=(60, 40, 30), font=f)
c.save(out); print(out, c.size)
