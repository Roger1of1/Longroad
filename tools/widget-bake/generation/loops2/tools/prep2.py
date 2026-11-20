"""Key inputs for Veo: each still's 2K matte (the one the shipped still was scaled from, prep/stills.json) at 0.72 px a figure
unit on the flat blue key (8, 60, 250), on a canvas exactly Veo's output size (no crop or letterbox by the model):
720 x 1280 (9:16) for the standing yawn, 1280 x 720 (16:9) for the seated, seated yawn and knees drawings.
Writes prep/<loop>-key.jpg (Veo input), prep/<loop>-in.png (RGBA figure alone on that canvas) and prep/prep.json
(pxPerUnit 0.72 and where figure space's origin lands on the canvas)."""
import json, os
from PIL import Image
W = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
SCR = os.path.dirname(W)
KEY = (8, 60, 250)
S = 0.72
st = json.load(open(os.path.join(W, 'prep', 'stills.json')))
CANVAS = {'standYawn': (720, 1280), 'seated': (1280, 720), 'seatedYawn': (1280, 720), 'knees': (1280, 720)}
info = {}
for loop, (cw, ch) in CANVAS.items():
    e = st[loop]
    im = Image.open(os.path.join(SCR, 'bake/matte', e['matte'])).convert('RGBA')
    bb = im.getbbox(); crop = im.crop(bb)
    s = S / 0.9375
    sm = crop.resize((round(crop.width * s), round(crop.height * s)), Image.LANCZOS)
    ox, oy = (e['originMatte'][0] - bb[0]) * s, (e['originMatte'][1] - bb[1]) * s
    left = round(cw / 2 - sm.width / 2)
    if ch > cw:
        top = round(ch * 0.86 - oy)          # ground at 86 % of the height, as the stand input
    else:
        top = round((ch - sm.height) / 2)    # ink box centred
    key = Image.new('RGBA', (cw, ch), KEY + (255,)); key.alpha_composite(sm, (left, top))
    key.convert('RGB').save(os.path.join(W, 'prep', f'{loop}-key.jpg'), quality=95)
    fig = Image.new('RGBA', (cw, ch), (0, 0, 0, 0)); fig.alpha_composite(sm, (left, top))
    fig.save(os.path.join(W, 'prep', f'{loop}-in.png'))
    info[loop] = {'pxPerUnit': S, 'originPx': [round(left + ox, 2), round(top + oy, 2)],
                  'box': [left, top, left + sm.width, top + sm.height], 'canvas': [cw, ch]}
json.dump(info, open(os.path.join(W, 'prep', 'prep.json'), 'w'), indent=1)
print(json.dumps(info))
