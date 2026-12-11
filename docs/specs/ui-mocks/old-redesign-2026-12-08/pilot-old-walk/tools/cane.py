import sys
from PIL import Image, ImageDraw, ImageFont
a, b, out = sys.argv[1], sys.argv[2], sys.argv[3]
idx = [0, 4, 8, 12, 76, 80, 84, 88]
F = ImageFont.truetype('/usr/share/fonts/truetype/wqy/wqy-zenhei.ttc', 26); f = ImageFont.truetype('/usr/share/fonts/truetype/wqy/wqy-zenhei.ttc', 20)
def load(d, i): return Image.open(f'{d}/frame-{i:02d}.png').convert('RGBA')
A = [load(a, i) for i in idx]; B = [load(b, i) for i in idx]
bota = max(im.getbbox()[3] for im in A); botb = max(im.getbbox()[3] for im in B)
H = 300; cw = 170; LW = 170
S = Image.new('RGB', (LW + len(idx) * cw, 90 + 2 * (H + 40)), 'white'); d = ImageDraw.Draw(S)
d.text((S.width // 2, 30), '拐杖：原来试做里拐杖落在腿后面的帧，和再试一次的同一帧', font=F, fill=(40, 30, 25), anchor='mm')
for r, (ims, bot, lab) in enumerate([(A, bota, '原来的试做'), (B, botb, '再试一次')]):
    y0 = 70 + r * (H + 40)
    d.text((20, y0 + H // 2), lab, font=F, fill=(40, 30, 25), anchor='lm')
    for n, (im, i) in enumerate(zip(ims, idx)):
        c = im.crop((0, bot - 380, im.width, bot + 2)); k = H / c.height; c = c.resize((round(c.width * k), H), Image.LANCZOS)
        S.paste(c, (LW + n * cw + (cw - c.width) // 2, y0), c)
        d.text((LW + n * cw + cw // 2, y0 + H + 18), f'第 {i} 帧', font=f, fill=(110, 100, 90), anchor='mm')
S.save(out, optimize=True); print(S.size)
