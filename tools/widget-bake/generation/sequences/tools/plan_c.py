"""Write W/plans/seatedStretch.json (sequence C): seated-v2 frames 0..134 every 2nd (68 frames, 5.67 s). Frame 136 of the clip
is the nearest to its frame 0 in the settled tail (0.45 levels at half size), so the loop closes 134 -> 0 like 134 -> 136.
Not used: sequence C was made and checked but is not baked or shipped (19 November 2026). plan_c.py --work DIR.
Exit codes: 0 done, 2 usage."""
import json, os, sys
sys.path.insert(0, os.path.join(os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__)))), 'lib'))
import workdir  # noqa: E402
W = workdir.init('sequences')
workdir.positional(__doc__, 0, 0)
F = [{'clip': 'seated-v2', 'f': i} for i in range(0, 135, 2)]
segs = [dict(name='seated-stretch', range=[0, len(F) - 1],
             source='seated-v2 frames 0..134 every 2nd (Veo 3.1, 16:9, first = last = the seated still at 0.62 px a unit): '
                    'sits up, arms out wide and up over the head, holds, arms down, leans back on the far hand, settles; '
                    'loop closes at the clip frame nearest its first (136)')]
plan = dict(name='seatedStretch', used=False, fps=12, frames=F, segments=segs, origins={'seated-v2': 'first'}, videoPxPerUnit=0.62)
os.makedirs(os.path.join(W, 'plans'), exist_ok=True)
json.dump(plan, open(os.path.join(W, 'plans', 'seatedStretch.json'), 'w'), indent=1)
print(len(F))
