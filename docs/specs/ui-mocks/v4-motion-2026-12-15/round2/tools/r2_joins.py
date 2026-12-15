"""2x close-ups of a scene's figure round every join (4 frames before, 4 after), one row a join.  r2_joins.py OUT.mp4 OUT.png"""
import sys, os, json
from PIL import Image, ImageDraw
mp4, out = sys.argv[1], sys.argv[2]
sc = json.load(open(mp4 + '.scan.json')); L = sc['labels']; fd = mp4 + '.frames'
base = lambda s: s.split('/')[0]
joins = [k for k in range(1, len(L)) if base(L[k]) != base(L[k - 1])]
box = (420, 330, 680, 530); z = 2; w, h = (box[2] - box[0]) * z // 2, (box[3] - box[1]) * z // 2
S = Image.new('RGB', (9 * w, len(joins) * (h + 14)), 'white'); dr = ImageDraw.Draw(S)
for r, j in enumerate(joins):
    for c, k in enumerate(range(j - 4, j + 5)):
        im = Image.open(os.path.join(fd, f'{k:04d}.png')).crop(box).resize((w, h), Image.LANCZOS)
        S.paste(im, (c * w, r * (h + 14))); dr.text((c * w + 2, r * (h + 14) + h), f'{k} {L[k][:14]}', fill=(200, 0, 0))
S.save(out); print(out, joins)
