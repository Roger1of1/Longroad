"""Run one Veo 3.1 image-to-video generation on Replicate (one at a time), first AND last frame given; save W/clips/<name>.mp4
and add a line to W/ledger.md.

    gen.py NAME [JSON overrides]
Reuses bake/run.py's call() and data_uri() (the token goes into the request header only). Refuses to start when the ledger
plus this job's price would pass the lane's budget ($40; was $20).
"""
import json, os, re, sys, time, urllib.request

W = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
SCR = os.path.dirname(W)
sys.path.insert(0, os.path.join(SCR, 'bake'))
import run  # noqa: E402

BUDGET = 40.0  # raised from $20 by the coordinator (Roger topped up Replicate), 19 Nov 2026
PRICE = {'google/veo-3.1': 0.20}
P = lambda n: os.path.join(W, 'prep', n)

STYLE = ("A small child painted in a soft hand-painted watercolour picture-book style, seen in strict side view facing right, "
         "on a plain flat blue background. ")
LOOK = ("Keep exactly the same character as the first frame in every frame: the same face in profile, the short brown hair, the "
        "red scarf, the yellow coat, the brown trousers, the grey shoes, the thin brown outline and the soft watercolour washes, "
        "in the same colours and the same size. She stays in strict profile facing right the whole time and never turns towards "
        "the camera. Locked-off camera: no zoom, no pan, no cut, the framing never changes. No ground, no shadow, no other "
        "objects, no text.")
NATURAL = ("Natural, relaxed, smooth continuous motion like a real child, with soft bending knees and elbows; nothing stiff or "
           "robotic. ")
NEG = ("walking forward across the frame, leaving the frame, moving out of the centre, camera movement, zoom, pan, cut, turning "
       "towards the camera, turning around, facing left, running, jumping, dancing, stiff robotic motion, extra limbs, extra "
       "arms, extra hands, extra fingers, deformed hands, ground, floor, shadow, background objects, text, choppy motion, held "
       "frames, low frame rate")

PROMPTS = {
    'stop': STYLE + ("She is walking in place at an easy, relaxed pace, as if on a treadmill, staying in the same spot in the "
        "centre of the frame. She takes one more step, slows down and comes to a gentle stop: her back foot swings forward and "
        "sets down beside her front foot, her arms stop swinging and settle to hang loosely at her sides, and she stands still, "
        "upright and calm, for the rest of the clip. The long tail of the red scarf swings down and settles, hanging behind her "
        "back. " + NATURAL + LOOK),
    'stretch': STYLE + ("She stands in place with her feet planted and does one big, slow, happy stretch: she raises both arms "
        "up high above her head, reaching up towards the sky with both hands, her chin lifts and her back arches a little, she "
        "holds the big stretch for a moment, then she lowers both arms slowly back down to hang loosely at her sides and "
        "stands still and relaxed again. Both arms clearly go all the way up above her head. Her feet stay planted on the same "
        "spot. The long tail of the red scarf hangs behind her back and sways a little with the movement. " + NATURAL + LOOK),
    'start': STYLE + ("She stands still for a moment, then starts walking in place, as if on a treadmill, staying in the same "
        "spot in the centre of the frame: she leans forward a little, lifts her foot and takes her first step, her arms begin "
        "to swing in opposition to her legs, and she walks on steadily at an easy, relaxed pace with an even rhythm: the heel "
        "touches down first and the foot rolls to the toe, the legs pass each other under the body with the knees softly "
        "bent. Her arms swing in opposition to her legs. The long tail of the red scarf lifts and trails behind her, rippling "
        "softly with every step. Not marching, not running. " + NATURAL + LOOK),
    'yawn': STYLE + ("She stands in place and gives one big, slow, sleepy yawn: she lifts her near hand up to her mouth, her "
        "head tips back, her eyes close and her mouth opens wide, her shoulders rise with the long breath in; then she lowers "
        "her hand back down to her side, her head comes back level, she opens her eyes, and she stands quietly for the rest of "
        "the clip, breathing slowly and calmly: her shoulders rise and fall gently and the long tail of the red scarf sways "
        "softly in a light breeze. Her feet stay planted on the same spot. " + NATURAL + LOOK),
}
NEGS = {
    'stop': NEG + ", walking backwards",
    'stretch': NEG + ", walking, stepping, one arm only, arms behind the back, bending over, sitting",
    'start': NEG + ", walking backwards, same arm and leg forward",
    'yawn': NEG + ", walking, stepping, talking, waving, both hands at the face, bending over, sitting",
}
FRAMES = {
    'stop': ('walk28-key.jpg', 'stand-at28-key.jpg'),
    'stretch': ('stand-low-key.jpg', 'stand-low-key.jpg'),
    'start': ('stand-at14-key.jpg', 'walk14-key.jpg'),
    'yawn': ('stand-key.jpg', 'stand-key.jpg'),
}
DUR = {'stop': 4, 'stretch': 4, 'start': 4, 'yawn': 6}
JOBS = {}
for k in PROMPTS:
    JOBS[k + '-v1'] = ('google/veo-3.1', dict(image=P(FRAMES[k][0]), last_frame=P(FRAMES[k][1]), duration=DUR[k],
                       resolution='720p', aspect_ratio='9:16', generate_audio=False, seed=23, prompt=PROMPTS[k],
                       negative_prompt=NEGS[k]))


def spent():
    path = os.path.join(W, 'ledger.md')
    if not os.path.exists(path):
        return 0.0
    return sum(float(m) for m in re.findall(r'\|\s*\$([0-9.]+)\s*\|\s*$', open(path).read(), re.M))


def ledger(line):
    path = os.path.join(W, 'ledger.md')
    if not os.path.exists(path):
        open(path, 'w').write('# Ledger: sequences lane (budget $20)\n\n| Date (UTC) | Clip | Model | Prediction | Status | '
                              'Seconds | Cost |\n| --- | --- | --- | --- | --- | --- | --- |\n')
    open(path, 'a').write(line + '\n')


def main(name, extra=None):
    if name in JOBS:
        model, inp = JOBS[name]
    else:
        model, inp = JOBS[name.rsplit('-', 1)[0] + '-v1']
    inp = dict(inp, **(extra or {}))
    for k in ('image', 'last_frame'):
        if isinstance(inp.get(k), str) and not os.path.isabs(inp[k]):
            inp[k] = P(inp[k])
    price = PRICE[model] * inp['duration']
    have = spent()
    if have + price > BUDGET:
        raise SystemExit(f'budget: spent ${have:.2f}, this job ${price:.2f} would pass ${BUDGET:.2f}')
    record = dict(inp)
    body = {k: (run.data_uri(v) if isinstance(v, str) and v.endswith('.jpg') else v) for k, v in inp.items()}
    p = run.call('POST', f'{run.API}/models/{model}/predictions', {'input': body})
    pid = p['id']
    print(name, 'started', pid, flush=True)
    json.dump({'model': model, 'id': pid, 'input': record}, open(os.path.join(W, 'clips', f'{name}.request.json'), 'w'), indent=1)
    while p['status'] not in ('succeeded', 'failed', 'canceled'):
        time.sleep(10)
        p = run.call('GET', f'{run.API}/predictions/{pid}')
    out = p.get('output'); url = out[0] if isinstance(out, list) else out
    secs = (p.get('metrics') or {}).get('video_output_duration_seconds', inp['duration'] if p['status'] == 'succeeded' else 0)
    cost = PRICE[model] * secs if p['status'] == 'succeeded' else 0.0
    json.dump({'status': p['status'], 'error': p.get('error'), 'metrics': p.get('metrics'), 'logs': (p.get('logs') or '')[-2000:]},
              open(os.path.join(W, 'clips', f'{name}.result.json'), 'w'), indent=1)
    if p['status'] == 'succeeded' and url:
        data = urllib.request.urlopen(urllib.request.Request(url, headers={'User-Agent': 'longroad-frames/1.0'}), timeout=300).read()
        open(os.path.join(W, 'clips', f'{name}.mp4'), 'wb').write(data)
    ledger(f"| {time.strftime('%Y-%m-%d %H:%M', time.gmtime())} | {name} | {model} | {pid} | {p['status']} | {secs} | ${cost:.2f} |")
    print(name, p['status'], (p.get('error') or '')[:300], p.get('metrics'), f'spent now ${spent():.2f}', flush=True)




STOP2 = STYLE + ("She is walking in place, as if on a treadmill, staying in the same spot in the centre of the frame. She walks "
    "more and more slowly: each step is slower and shorter than the one before and her arm swing gets smaller. After two slow "
    "steps she stops: on the last small step her back foot lifts, swings forward under her body and sets down softly beside "
    "her front foot, her weight settles over both feet, her arms come to rest hanging loosely at her sides, and the long tail "
    "of the red scarf swings down slowly and settles behind her back. Then she stands still, upright and calm, until the end. "
    + NATURAL + LOOK)
JOBS['stop-v2'] = ('google/veo-3.1', dict(JOBS['stop-v1'][1], prompt=STOP2, seed=7,
                   negative_prompt=NEGS['stop'] + ", sudden stop, sliding feet, feet gliding, morphing"))


YAWN2 = STYLE + ("She stands in place and gives one big, slow, sleepy yawn. Her near arm bends at the elbow and her hand rises "
    "close in front of her chest up to her mouth, the elbow staying low and bent, the way a real child covers a yawn; at the "
    "same time her head tips back, her eyes close and her mouth opens wide, her shoulders lift with the long breath in. She "
    "holds the yawn for a moment, then her hand drops back down close to her body, the elbow bending and straightening "
    "softly, until her arm hangs loosely at her side again; her head comes back level and she opens her eyes. Then she stands "
    "quietly, breathing slowly: her chest and shoulders rise and fall gently, and the long tail of the red scarf hanging behind "
    "her back sways softly. Her feet stay planted on the same spot. " + NATURAL + LOOK)
JOBS['yawn-v2'] = ('google/veo-3.1', dict(JOBS['yawn-v1'][1], prompt=YAWN2, seed=7,
                   negative_prompt=NEGS['yawn'] + ", arm stretched out straight, reaching forward, offering, palm up, scarf "
                   "blowing up, scarf streaming sideways, strong wind"))


SEATED = STYLE + ("She sits on the ground with her knees up, leaning back on her far hand, her near hand resting on her knee. "
    "She lifts both arms up high above her head in one big, slow, happy stretch, her elbows straightening as her hands go up, "
    "her back straightening and her chin lifting a little, her eyes closing with pleasure; she holds the stretch for a moment, "
    "then lowers her arms slowly: her near hand comes back to rest on her knee and her far hand goes back down onto the "
    "ground behind her, and she sits still and relaxed again, looking ahead, breathing calmly, while the long tail of the red "
    "scarf ripples softly in a light breeze. Her hips, legs and feet stay where they are on the ground the whole time. "
    + NATURAL + LOOK)
JOBS['seated-v1'] = ('google/veo-3.1', dict(image=P('seated-low-key.jpg'), last_frame=P('seated-low-key.jpg'), duration=6,
                     resolution='720p', aspect_ratio='16:9', generate_audio=False, seed=23, prompt=SEATED,
                     negative_prompt=NEG + ", standing up, getting up, lying down, moving the legs, sliding, one arm only, "
                     "arms leaving the frame"))


STRETCH2 = STYLE + ("She stands in place with her feet planted and does one big, slow, happy stretch, the way a child stretches "
    "after sitting still: her elbows bend and her hands come up past her shoulders and face, then her arms straighten and "
    "reach high above her head with the fingers spread, she rises a little onto her toes, her back arches gently and her chin "
    "lifts with her eyes closed; she holds the big stretch for a moment, then lets her arms come down: the elbows bend first "
    "and the hands drop past her shoulders, and her arms settle to hang loosely at her sides again, she sinks back onto her "
    "heels and stands still and relaxed. Both arms clearly go all the way up above her head. The long tail of the red scarf "
    "hangs behind her back and sways a little with the movement. " + NATURAL + LOOK)
JOBS['stretch-v2'] = ('google/veo-3.1', dict(JOBS['stretch-v1'][1], prompt=STRETCH2, seed=7,
                      negative_prompt=NEGS['stretch'] + ", stiff straight arms swinging, arms held straight out in front"))


if __name__ == '__main__':
    main(sys.argv[1], json.loads(sys.argv[2]) if len(sys.argv) > 2 else None)
