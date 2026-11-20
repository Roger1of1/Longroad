"""Run one Veo 3.1 image-to-video generation on Replicate (one at a time), save W/clips/<name>.mp4, add a line to W/ledger.md.

    gen2.py NAME [JSON overrides]
Reuses bake/run.py's call() and data_uri() (the token is read into the request header only). The still is both the first and
the last frame. Refuses to start when the ledger plus this job's price would pass the lane's $12 budget.
"""
import json, os, re, sys, time, urllib.request

W = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
SCR = os.path.dirname(W)
sys.path.insert(0, os.path.join(SCR, 'bake'))
import run  # noqa: E402

BUDGET = 12.0
PRICE = {'google/veo-3.1': 0.20}
P = lambda n: os.path.join(W, 'prep', n)

STYLE = ("A small child painted in a soft hand-painted watercolour picture-book style, seen in strict side view facing right, "
         "on a plain flat blue background. ")
def look(eye):
    return ("Keep exactly the same character as the first frame in every frame: the same face in profile, " + eye + ", the short "
            "brown hair, the red scarf, the yellow coat, the brown trousers, the grey shoes, the thin brown outline and the soft "
            "watercolour washes, in the same colours. She stays in strict profile facing right the whole time and never turns "
            "towards the camera. Locked-off camera: no zoom, no pan, no cut, the framing never changes. No ground, no shadow, no "
            "other objects, no text.")
OPEN = "the open black eye, the calm expression"
SHUT = "the eyes closed, the mouth open in the yawn"
NEG = ("walking, stepping, standing up, getting up, turning, turning towards the camera, waving, new gesture, talking, camera "
       "movement, zoom, pan, extra limbs, deformed hands, ground, floor, shadow, background objects, text, strong wind, scarf "
       "blowing up, scarf whipping")
PROMPTS = {
    'standYawn': STYLE + ("She stands still in the middle of a long, slow yawn: her head tipped back, her eyes closed, her mouth "
        "open, her near hand loosely at her mouth with the elbow forward. She holds the yawn: her chest rises slowly with the long "
        "breath in and her shoulders lift very slightly. A very light breeze: the long tail of the red scarf hanging behind her "
        "back sways gently a little at its loose lower end, with a soft ripple; it never lifts up. The feet stay planted, the far "
        "arm hangs relaxed, the hand stays at the mouth. Gentle, quiet, continuous motion. " + look(SHUT)),
    'seated': STYLE + ("She sits relaxed on the ground, leaning back on her far hand, her knees up, her near hand resting on her "
        "knee. A light, steady breeze: the long tail of the red scarf streaming out behind her ripples and flutters softly and "
        "evenly. She breathes slowly and calmly: her shoulders and chest rise and fall very slightly. Everything else stays still: "
        "she does not move her hands, legs, feet or hips, her head stays still, the eye stays open, she does not blink or talk. "
        "Gentle, quiet, continuous motion. " + look(OPEN)),
    'seatedYawn': STYLE + ("She sits on the ground, leaning back on her far hand, her knees up, in the middle of a long, slow "
        "yawn: her head tipped up, her eyes closed, her mouth open, her near hand loosely in front of her mouth. She holds the "
        "yawn: her chest rises slowly with the long breath in. A light, steady breeze: the long tail of the red scarf streaming "
        "out behind her ripples and flutters softly and evenly. Her hips, legs, feet and far hand stay still on the ground. "
        "Gentle, quiet, continuous motion. " + look(SHUT)),
    'knees': STYLE + ("She crouches with both hands on her knees, catching her breath after running: her back and shoulders "
        "rise and fall gently with slow, calm breaths. A light, steady breeze: the long tail of the red scarf streaming out "
        "behind her neck ripples and flutters softly and evenly. Her feet stay planted, her hands stay on her knees, her head "
        "stays still, the eye stays open; she does not blink, does not talk, does not stand up. Gentle, quiet, continuous "
        "motion. " + look(OPEN)),
}
ASPECT = {'standYawn': '9:16', 'seated': '16:9', 'seatedYawn': '16:9', 'knees': '16:9'}
JOBS = {}
for loop, prompt in PROMPTS.items():
    neg = NEG + (", blinking, closing eyes" if 'Yawn' not in loop else ", opening the eyes, lowering the hand, ending the yawn")
    JOBS[loop + '-v1'] = ('google/veo-3.1', dict(image=P(f'{loop}-key.jpg'), last_frame=P(f'{loop}-key.jpg'), duration=4,
                          resolution='720p', aspect_ratio=ASPECT[loop], generate_audio=False, seed=23, prompt=prompt,
                          negative_prompt=neg))


KNEES2 = STYLE + ("She stays crouched with both hands resting on her knees, quietly getting her breath back: her head stays bowed "
    "and still, her mouth stays closed, and her back rises and falls only very slightly with one slow, calm breath. A light, "
    "steady breeze: the long tail of the red scarf streaming out behind her neck ripples and flutters softly and evenly; that "
    "is the only clear movement. Her feet stay planted, her hands stay on her knees, the eye stays open; she does not blink, "
    "does not look up, does not talk, does not stand up. Gentle, quiet, continuous motion. " + look(OPEN))
JOBS['knees-v2'] = ('google/veo-3.1', dict(JOBS['knees-v1'][1], prompt=KNEES2, negative_prompt=JOBS['knees-v1'][1]['negative_prompt']
                    + ", raising the head, looking up, opening the mouth, panting, heavy breathing"))


def spent():
    path = os.path.join(W, 'ledger.md')
    if not os.path.exists(path):
        return 0.0
    return sum(float(m) for m in re.findall(r'\|\s*\$([0-9.]+)\s*\|\s*$', open(path).read(), re.M))


def ledger(line):
    path = os.path.join(W, 'ledger.md')
    if not os.path.exists(path):
        open(path, 'w').write('# Ledger: animation loops lane 2 (budget $12)\n\n| Date (UTC) | Clip | Model | Prediction | Status | '
                              'Seconds | Cost |\n| --- | --- | --- | --- | --- | --- | --- |\n')
    open(path, 'a').write(line + '\n')


def main(name, extra=None):
    base = name if name in JOBS else None
    if base is None:
        # NAME like knees-v2 reuses knees-v1's job with overrides
        stem = name.rsplit('-', 1)[0]
        model, inp = JOBS[stem + '-v1']
    else:
        model, inp = JOBS[name]
    inp = dict(inp, **(extra or {}))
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


if __name__ == '__main__':
    main(sys.argv[1], json.loads(sys.argv[2]) if len(sys.argv) > 2 else None)
