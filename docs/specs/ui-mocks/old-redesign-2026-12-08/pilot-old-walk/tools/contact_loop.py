import sys, os
from PIL import Image, ImageDraw, ImageFont
d, out, step = sys.argv[1], sys.argv[2], int(sys.argv[3]); title = sys.argv[4] if len(sys.argv) > 4 else None
fs = sorted(f for f in os.listdir(d) if f.startswith('frame-'))[::step]
ims = [Image.open(os.path.join(d, f)).convert('RGBA') for f in fs]
w, h = ims[0].size; cols = 10; rows = (len(ims) + cols - 1) // cols
F = ImageFont.truetype('/usr/share/fonts/truetype/wqy/wqy-zenhei.ttc', 20)
top = 50 if title else 0
S = Image.new('RGB', (cols * w, top + rows * (h + 26)), 'white'); dr = ImageDraw.Draw(S)
if title: dr.text((S.width // 2, 26), title, font=F, fill=(40, 30, 25), anchor='mm')
for i, (im, f) in enumerate(zip(ims, fs)):
    r, q = divmod(i, cols); S.paste(im, (q * w, top + r * (h + 26)), im)
    dr.text((q * w + w // 2, top + r * (h + 26) + h + 12), f[6:8], font=F, fill=(110, 100, 90), anchor='mm')
S.save(out, optimize=True); print(S.size)
