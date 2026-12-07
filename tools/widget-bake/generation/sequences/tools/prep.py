"""Veo inputs for the sequences: 720 x 1280 on the outfit's flat key (blue), 0.72 px a figure unit (walk-v2's frame and scale).

    prep.py --work DIR P1 P2
P1: the walk-v2 source frame the walk -> stand clip starts from; P2: the one the stand -> walk clip ends on.
Writes W/prep/<name>-key.jpg (+ .png) and W/prep/prep.json: per input, where figure space's origin lies in the frame.
Exit codes: 0 done, 1 an input is missing or a check failed, 2 usage.
"""
import json, os, sys
import numpy as np
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import seqlib as L  # noqa: E402

P = lambda n: os.path.join(L.W, 'prep', n)


def save(name, pm, origin, info, **extra):
    im = L.on_key(pm)
    im.save(P(f'{name}-key.jpg'), quality=95)
    im.save(P(f'{name}-key.png'))
    L.save_pm(pm, P(f'{name}-in.png'))
    ys, xs = np.where(pm[..., 3] > 0.03)
    info[name] = dict(originPx=[round(float(origin[0]), 3), round(float(origin[1]), 3)], pxPerUnit=L.PPU_V,
                      box=[int(xs.min()), int(ys.min()), int(xs.max()) + 1, int(ys.max()) + 1], **extra)


def main(p1, p2):
    os.makedirs(P(''), exist_ok=True)
    info = {}
    for t in (p1, p2):
        save(f'walk{t}', L.walk_matte(t), L.walk_origin(t), info, source=f'walk-v2 frame {t} (matte on the key)')
    pm, ppu, org = L.stand_hi()
    for t in (p1, p2):
        o = L.walk_origin(t)
        save(f'stand-at{t}', L.place(pm, ppu, org, o), o, info, source='bake/matte/standing.png at 0.72, origin on walk-v2 frame %d origin' % t)
    o = np.array([318.0, 1230.0])  # lower: head room for the arms over the head
    save('stand-low', L.place(pm, ppu, org, o), o, info, source='bake/matte/standing.png at 0.72, ground at 1230 for head room')
    o = L.walk_origin(8)
    save('stand', L.place(pm, ppu, org, o), o, info, source='bake/matte/standing.png at 0.72, origin at walk-v2 frame 8 origin')
    json.dump(info, open(P('prep.json'), 'w'), indent=1)
    print(json.dumps(info, indent=1))


if __name__ == '__main__':
    args = L.workdir.positional(__doc__, 2, 2)
    main(int(args[0]), int(args[1]))
