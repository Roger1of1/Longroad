"""The family at one scale on one ground line: the current child, the new grown-up and the new older man standing (2 s),
walking (3 s), then seated (2 s) with the older man's seat A and seat B side by side. Each figure is placed by its own
build.json originPx at the packs' common 0.48 px a unit. Usage: family8.py OUT CHILD_DIR MID_DIR OLD_DIR"""
import os, sys, json
from PIL import Image, ImageDraw, ImageFont
out, child, mid, old = sys.argv[1:5]
R = '/home/user/Longroad/tools/widget-bake/drawn-frames/'
F = ImageFont.truetype('/usr/share/fonts/truetype/wqy/wqy-zenhei.ttc', 26)
def load(d):
    fs = sorted(f for f in os.listdir(d) if f.startswith('frame-')); b = json.load(open(os.path.join(d, 'build.json')))
    return [Image.open(os.path.join(d, f)).convert('RGBA') for f in fs], b['originPx']
stand = [load(R + 'stand'), load(os.path.join(mid, 'middle-stand-v4')), load(os.path.join(old, 'old-stand-v4'))]
walk = [load(R + 'walk'), load(os.path.join(mid, 'middle-walk-v4')), load(os.path.join(old, 'old-walk-v4'))]
seat = [load(R + 'seated'), load(os.path.join(mid, 'middle-seat-v4')), load(os.path.join(old, 'old-seat-v4a')), load(os.path.join(old, 'old-seat-v4b'))]
ground, Hc = 790, 850
W = 1760
seq = []
def frame(group, labels, k, title):
    bg = Image.new('RGBA', (W, Hc), 'white'); d = ImageDraw.Draw(bg)
    colw = 330 if len(group) == 3 else 440
    off = (W - len(group) * colw) // 2
    for i, (fr, o) in enumerate(group):
        im = fr[k % len(fr)]; cx = off + i * colw + colw // 2
        bg.alpha_composite(im, (cx - round(o[0]), ground - round(o[1])))
        d.text((cx, ground + 30), labels[i], font=F, fill=(90, 80, 70), anchor='mm')
    d.line([(20, ground + 1), (W - 20, ground + 1)], fill=(225, 220, 212), width=2)
    d.text((W // 2, 24), title, font=F, fill=(40, 30, 25), anchor='mm')
    im = bg.convert('RGB').resize((W * 2 // 5, Hc * 2 // 5), Image.LANCZOS)
    return im.quantize(colors=128, method=Image.Quantize.MEDIANCUT, dither=Image.Dither.NONE)
L3 = ['小孩（现在）', '大人（新）', '老人（新）']
for k in range(60): seq.append(frame(stand, L3, k, '一家人：站'))
for k in range(90): seq.append(frame(walk, L3, k, '一家人：走'))
for k in range(60): seq.append(frame(seat, ['小孩（现在）', '大人（新）', '老人 A', '老人 B'], k, '一家人：坐'))
dur = ([30, 40, 30] * 80)[:len(seq)]
seq[0].save(out, save_all=True, append_images=seq[1:], duration=dur, loop=0, optimize=True, disposal=1)
print(out, len(seq))
