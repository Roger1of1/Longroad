"""Write W/plans/walkStopStretch.json (sequence A): plan_a.py --work DIR. See NOTES.md for the cuts. Exit codes: 0 done, 2 usage."""
import json, os, sys
sys.path.insert(0, os.path.join(os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__)))), 'lib'))
import workdir  # noqa: E402
W = workdir.init('sequences')
workdir.positional(__doc__, 0, 0)
F, segs = [], []


def seg(name, srcs, source):
    a = len(F); F.extend(srcs); segs.append(dict(name=name, range=[a, len(F) - 1], source=source))


walk = list(range(15, 35, 2)) + list(range(8, 27, 2))
seg('walk', [{'walk': t} for t in walk], 'walk-v2 (the delivered walk loop\'s clip) source frames ' + ','.join(map(str, walk)))
seg('walk-slow-stop', [{'clip': 'stop-v2', 'f': i} for i in range(0, 65, 2)],
    'stop-v2 frames 0..64 every 2nd (Veo 3.1, first = walk-v2 frame 28, last = standing still): walks on, last step, stands')
st = list(range(0, 37, 2)) + list(range(50, 85, 2))
seg('stretch', [{'clip': 'stretch-v1', 'f': i} for i in st],
    'stretch-v1 frames 0..36 and 50..84 every 2nd (Veo 3.1, first = last = standing still): arms up, hold (shortened), arms down')
sw = list(range(0, 45, 2)) + list(range(75, 88, 2))
seg('start-walk', [{'clip': 'start-v1', 'f': i} for i in sw],
    'start-v1 frames 0..44 and 75..87 every 2nd (Veo 3.1, first = standing still): starts walking; one gait cycle (45..74) '
    'skipped; frame 87 equals walk-v2 frame 13, so frame 0 (walk-v2 15) follows')
cuts = [dict(step=[segs[2]['range'][0] + 18, segs[2]['range'][0] + 19], what='stretch-v1 36 -> 50: overhead hold shortened'),
        dict(step=[segs[3]['range'][0] + 22, segs[3]['range'][0] + 23], what='start-v1 44 -> 75: one gait cycle (29 frames) skipped')]
plan = dict(name='walkStopStretch', fps=12, frames=F, segments=segs, cuts=cuts,
            origins={'stretch-v1': 'first', 'start-v1': 'first'})
os.makedirs(os.path.join(W, 'plans'), exist_ok=True)
json.dump(plan, open(os.path.join(W, 'plans', 'walkStopStretch.json'), 'w'), indent=1)
print(len(F), [(s['name'], s['range']) for s in segs])
