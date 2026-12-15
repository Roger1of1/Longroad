"""contact.png (every STEP-th frame, numbered) and preview.gif (every frame at 30 fps, on paper, a 0.5 s hold at each end)
for a round-2 transition or rest folder.  r2_preview.py DIR [STEP]"""
import sys, os, json
from PIL import Image, ImageDraw
d = sys.argv[1]; step = int(sys.argv[2]) if len(sys.argv) > 2 else 6
PAPER = (244, 240, 230)
if os.path.exists(os.path.join(d, 'rest.png')):
    bl = sorted(f for f in os.listdir(os.path.join(d, 'blink')) if f.startswith('frame-'))
    paths = [os.path.join(d, 'rest.png')] * 15 + [os.path.join(d, 'blink', f) for f in bl] + [os.path.join(d, 'rest.png')] * 15
    hold = 0
else:
    paths = [os.path.join(d, f) for f in sorted(os.listdir(d)) if f.startswith('frame-')]; hold = 15
ims = [Image.open(p).convert('RGBA') for p in paths]
W, H = ims[0].size
frames = [ims[0]] * hold + ims + [ims[-1]] * hold
g = []
for im in frames:
    c = Image.new('RGB', (W, H), PAPER); c.paste(im, (0, 0), im); g.append(c.resize((W // 2, H // 2), Image.LANCZOS))
g[0].save(os.path.join(d, 'preview.gif'), save_all=True, append_images=g[1:], duration=33, loop=0, optimize=True)
if hold:
    idx = list(range(0, len(ims), step)); idx += [len(ims) - 1] if idx[-1] != len(ims) - 1 else []
    cols = 10; w, h = W // 2, H // 2; rows = (len(idx) + cols - 1) // cols
    S = Image.new('RGB', (cols * w, rows * (h + 14)), PAPER); dr = ImageDraw.Draw(S)
    for n, i in enumerate(idx):
        r, c = divmod(n, cols); im = ims[i].resize((w, h), Image.LANCZOS)
        S.paste(im, (c * w, r * (h + 14)), im); dr.text((c * w + 3, r * (h + 14) + h), str(i), fill=(200, 0, 0))
    S.save(os.path.join(d, 'contact.png'))
print(d, len(ims))
