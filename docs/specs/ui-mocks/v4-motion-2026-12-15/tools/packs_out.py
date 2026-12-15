"""Assemble a pack's deliverables: frames and build.json, contact.png, loop.gif, compare.gif (the current pack, "现在", beside
the new one, "新的", at one common scale). Usage: packs_out.py NEW_LOOP_DIR CURRENT_PACK_DIR OUT_DIR"""
import os, sys, json, shutil
from PIL import Image, ImageDraw, ImageFont
new, cur, out = sys.argv[1:4]
F = ImageFont.truetype('/usr/share/fonts/truetype/wqy/wqy-zenhei.ttc', 26)
os.makedirs(out, exist_ok=True)
fs = sorted(f for f in os.listdir(new) if f.startswith('frame-'))
for f in fs: shutil.copy(os.path.join(new, f), out)
shutil.copy(os.path.join(new, 'build.json'), out)
N = [Image.open(os.path.join(new, f)).convert('RGBA') for f in fs]
cfs = sorted(f for f in os.listdir(cur) if f.startswith('frame-'))
C = [Image.open(os.path.join(cur, f)).convert('RGBA') for f in cfs]
n = len(N); dur = ([30, 40, 30] * n)[:n]
def q(im): return im.convert('RGB').quantize(colors=200, method=Image.Quantize.MEDIANCUT, dither=Image.Dither.NONE)
# loop.gif
k = 0.7; w, h = N[0].size
seq = []
for im in N:
    bg = Image.new('RGBA', (w, h), 'white'); bg.alpha_composite(im); seq.append(q(bg.resize((round(w * k), round(h * k)), Image.LANCZOS)))
seq[0].save(os.path.join(out, 'loop.gif'), save_all=True, append_images=seq[1:], duration=dur, loop=0, optimize=True, disposal=1)
# compare.gif
def span(fr): return min(i.getbbox()[1] for i in fr), max(i.getbbox()[3] for i in fr)
H = 380
# one factor for both (both packs are drawn at 0.48 px a figure unit), so their true sizes show
(ct, cb), (nt, nb) = span(C), span(N)
s_common = H / max(cb - ct, nb - nt)
def scaled(fr, t, b):
    return [i.crop((0, t, i.width, b)).resize((round(i.width * s_common), max(1, round((b - t) * s_common))), Image.LANCZOS) for i in fr]
Cs, Ns = scaled(C, ct, cb), scaled(N, nt, nb)
cw = max(Cs[0].width, Ns[0].width) + 40; Wd = 2 * cw; Hd = H + 90
seq = []
for j in range(n):
    c, m = Cs[j % len(Cs)], Ns[j]
    bg = Image.new('RGBA', (Wd, Hd), 'white'); d = ImageDraw.Draw(bg)
    bg.alpha_composite(c, ((cw - c.width) // 2, 50 + H - c.height)); bg.alpha_composite(m, (cw + (cw - m.width) // 2, 50 + H - m.height))
    d.text((cw // 2, 25), '现在', font=F, fill=(40, 30, 25), anchor='mm'); d.text((cw + cw // 2, 25), '新的', font=F, fill=(40, 30, 25), anchor='mm')
    d.line([(20, 50 + H + 2), (Wd - 20, 50 + H + 2)], fill=(225, 220, 212), width=2)
    seq.append(q(bg))
seq[0].save(os.path.join(out, 'compare.gif'), save_all=True, append_images=seq[1:], duration=dur, loop=0, optimize=True, disposal=1)
# contact.png: every 3rd frame (every 2nd for a 30-frame loop)
step = 2 if n <= 30 else 3; idx = list(range(0, n, step)); cols = 10; rows = (len(idx) + cols - 1) // cols
w, h = N[0].size; S = Image.new('RGB', (cols * w, rows * (h + 26)), 'white'); d = ImageDraw.Draw(S)
f2 = ImageFont.truetype('/usr/share/fonts/truetype/wqy/wqy-zenhei.ttc', 20)
for i, kk in enumerate(idx):
    r, c = divmod(i, cols); S.paste(N[kk], (c * w, r * (h + 26)), N[kk]); d.text((c * w + w // 2, r * (h + 26) + h + 12), f'{kk:02d}', font=f2, fill=(110, 100, 90), anchor='mm')
S = S.resize((S.width // 2, S.height // 2), Image.LANCZOS)
S.quantize(colors=256, method=Image.Quantize.MEDIANCUT, dither=Image.Dither.NONE).save(os.path.join(out, 'contact.png'), optimize=True)
print(out, n, 'frames')
