"""The family: the current child, the new grown-up and the new older man, standing (2 s) then walking (3 s), each placed by its
own origin on one ground line at the packs' common 0.48 px a unit. Usage: family.py OUT CHILD_STAND CHILD_WALK MID_STAND MID_WALK OLD_STAND OLD_WALK"""
import os, sys, json
from PIL import Image, ImageDraw, ImageFont
out = sys.argv[1]; dirs = sys.argv[2:8]
F = ImageFont.truetype('/usr/share/fonts/truetype/wqy/wqy-zenhei.ttc', 24)
def load(d):
    fs = sorted(f for f in os.listdir(d) if f.startswith('frame-')); b = json.load(open(os.path.join(d, 'build.json')))
    return [Image.open(os.path.join(d, f)).convert('RGBA') for f in fs], b['originPx']
packs = [load(d) for d in dirs]
stand = packs[0::2]; walk = packs[1::2]
colw = 300; W = 3 * colw; ground = 790; Hc = 850
labels = ['小孩', '大人', '老人']
seq = []
def frame(group, k, title):
    bg = Image.new('RGBA', (W, Hc), 'white'); d = ImageDraw.Draw(bg)
    for i, (fr, o) in enumerate(group):
        im = fr[k % len(fr)]; x = i * colw + colw // 2 - round(o[0]); y = ground - round(o[1]); bg.alpha_composite(im, (x, y))
        d.text((i * colw + colw // 2, ground + 30), labels[i], font=F, fill=(90, 80, 70), anchor='mm')
    d.line([(20, ground + 1), (W - 20, ground + 1)], fill=(225, 220, 212), width=2)
    d.text((W // 2, 24), title, font=F, fill=(40, 30, 25), anchor='mm')
    im = bg.convert('RGB').resize((W // 2, Hc // 2), Image.LANCZOS)
    return im.quantize(colors=128, method=Image.Quantize.MEDIANCUT, dither=Image.Dither.NONE)
for k in range(60): seq.append(frame(stand, k, '一家人：站'))
for k in range(90): seq.append(frame(walk, k, '一家人：走'))
dur = ([30, 40, 30] * 50)[:150]
seq[0].save(out, save_all=True, append_images=seq[1:], duration=dur, loop=0, optimize=True, disposal=1)
print(out, len(seq))
