"""Contact sheet of a matted clip: every STEP-th frame, scaled, numbered.  r2_sheet.py MATTE_DIR OUT.png STEP [SCALE] [COLS]"""
import sys, os
from PIL import Image, ImageDraw
d, out, step = sys.argv[1], sys.argv[2], int(sys.argv[3]); sc = float(sys.argv[4]) if len(sys.argv) > 4 else 0.22
cols = int(sys.argv[5]) if len(sys.argv) > 5 else 12
fs = sorted(os.listdir(d)); idx = list(range(0, len(fs), step))
if idx[-1] != len(fs) - 1: idx.append(len(fs) - 1)
w, h = int(720 * sc), int(1280 * sc * 0.75)
rows = (len(idx) + cols - 1) // cols
S = Image.new('RGB', (cols * w, rows * h), (244, 240, 230)); dr = ImageDraw.Draw(S)
for n, i in enumerate(idx):
    im = Image.open(os.path.join(d, fs[i])).convert('RGBA').crop((0, 320, 720, 1280)).resize((w, h), Image.LANCZOS)
    r, c = divmod(n, cols); S.paste(im, (c * w, r * h), im); dr.text((c * w + 3, r * h + 3), str(i), fill=(200, 0, 0))
    dr.line([(c * w, r * h), (c * w, r * h + h)], fill=(200, 200, 200))
S.save(out); print(out, S.size)
