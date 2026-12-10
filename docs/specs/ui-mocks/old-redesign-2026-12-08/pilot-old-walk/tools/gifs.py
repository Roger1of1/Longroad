import sys, os
from PIL import Image, ImageDraw, ImageFont
new, cur, outdir = sys.argv[1], sys.argv[2], sys.argv[3]
F = ImageFont.truetype('/usr/share/fonts/truetype/wqy/wqy-zenhei.ttc', 26)
def frames(d): return [Image.open(os.path.join(d, f'frame-{k:02d}.png')).convert('RGBA') for k in range(90)]
N, C = frames(new), frames(cur)
dur = [30, 40, 30] * 30          # 100 ms for every 3 frames: 30 fps on average (GIF delays are whole centiseconds)
def flat(im, size, pos):
    bg = Image.new('RGBA', size, (255, 255, 255, 255)); bg.alpha_composite(im, pos); return bg.convert('RGB')
# walk.gif: the new loop alone on white
N = [im.resize((round(im.width*0.7), round(im.height*0.7)), Image.LANCZOS) for im in N]
w, h = N[0].size
seq = [flat(im, (w, h), (0, 0)).quantize(colors=160, method=Image.Quantize.MEDIANCUT, dither=Image.Dither.NONE) for im in N]
seq[0].save(os.path.join(outdir, 'walk.gif'), save_all=True, append_images=seq[1:], duration=dur, loop=0, optimize=True, disposal=1)
# compare.gif: both at the same figure height, feet on one line, labelled
def fig_h(fr): return max(im.getbbox()[3] for im in fr) - min(im.getbbox()[1] for im in fr)
H = 380
def scaled(fr):
    k = H / fig_h(fr); top = min(im.getbbox()[1] for im in fr); bot = max(im.getbbox()[3] for im in fr)
    out = []
    for im in fr:
        c = im.crop((0, top, im.width, bot)); out.append(c.resize((round(c.width * k), round(c.height * k)), Image.LANCZOS))
    return out
Cs, Ns = scaled(C), scaled(N)
cw = max(Cs[0].width, Ns[0].width) + 40; Wd = 2 * cw; Hd = H + 90
seq = []
for c, n in zip(Cs, Ns):
    bg = Image.new('RGBA', (Wd, Hd), (255, 255, 255, 255)); d = ImageDraw.Draw(bg)
    bg.alpha_composite(c, ((cw - c.width) // 2, 50 + H - c.height)); bg.alpha_composite(n, (cw + (cw - n.width) // 2, 50 + H - n.height))
    d.text((cw // 2, 25), '现在', font=F, fill=(40, 30, 25), anchor='mm'); d.text((cw + cw // 2, 25), '新老人', font=F, fill=(40, 30, 25), anchor='mm')
    d.line([(20, 50 + H + 2), (Wd - 20, 50 + H + 2)], fill=(225, 220, 212), width=2)
    seq.append(bg.convert('RGB').quantize(colors=160, method=Image.Quantize.MEDIANCUT, dither=Image.Dither.NONE))
seq[0].save(os.path.join(outdir, 'compare.gif'), save_all=True, append_images=seq[1:], duration=dur, loop=0, optimize=True, disposal=1)
print('ok', Wd, Hd)
