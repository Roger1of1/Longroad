"""Run one video generation on Replicate (one at a time), save the clip to W/clips/<name>.mp4 and add a line to W/ledger.md.

    gen.py NAME            (NAME from JOBS below)
Reuses bake/run.py's call() and data_uri() (its token handling: read into the header only).
Refuses to start when the ledger plus this job's price would pass the lane's budget.
"""
import json, os, re, sys, time, urllib.request

W = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
SCR = os.path.dirname(W)
sys.path.insert(0, os.path.join(SCR, 'bake'))
import run  # noqa: E402

BUDGET = 20.0
PRICE = {'bytedance/seedance-2.0': 0.18, 'kwaivgi/kling-v2.5-turbo-pro': 0.07, 'google/veo-3.1': 0.20}
P = lambda n: os.path.join(W, 'prep', n)

LOOK = ("Keep exactly the same character as the first frame in every frame: the same face in profile, the open black eye, the "
        "calm expression, the short brown hair, the red scarf, the yellow coat, the brown trousers, the grey shoes, the thin brown "
        "outline and the soft watercolour washes, in the same colours. She stays in strict profile facing right the whole time and "
        "never turns towards the camera. Locked-off camera: no zoom, no pan, no cut, the framing never changes. No ground, no "
        "shadow, no other objects, no text.")
WALK = ("A small child painted in a soft hand-painted watercolour picture-book style, seen in strict side view facing right, "
        "walking in place on a plain flat blue background, as if on a treadmill: she keeps walking steadily but stays in the same "
        "spot in the centre of the frame and never moves forward. A natural, relaxed everyday walk at an easy, unhurried pace with "
        "an even rhythm, like a real child strolling: the heel touches down first and the foot rolls to the toe; the legs pass "
        "each other under the body with the knees softly bent; the body rises a little over the standing leg and dips a little at "
        "each heel strike. The arms hang loose and swing gently from the shoulders, each arm forward with the opposite leg; the "
        "hands stay relaxed and open. Not marching, not stiff, not running. The long tail of the red scarf trails behind her and "
        "ripples and flutters with every step. " + LOOK)
STAND = ("A small child painted in a soft hand-painted watercolour picture-book style, seen in strict side view facing right, "
         "standing still and relaxed on a plain flat blue background. A light, steady breeze blows from the front: the loose tail "
         "of the red scarf behind her sways and ripples gently and continuously, and her hair stirs a little. She breathes calmly: "
         "the chest and shoulders rise and fall very slightly. She makes no gesture and takes no step: the feet stay planted, the "
         "arms hang relaxed, the head stays still and level, the eye stays open. " + LOOK)
SEATED = ("A small child painted in a soft hand-painted watercolour picture-book style, seen in strict side view facing right, "
          "sitting relaxed on the ground on a plain flat blue background, leaning back a little on one hand, the other hand "
          "resting on the knee. A light, steady breeze blows from the front: the loose tail of the red scarf behind her sways and "
          "ripples gently and continuously, and her hair stirs a little. She breathes calmly: the chest and shoulders rise and "
          "fall very slightly. She makes no gesture and does not move her hands, legs or head; the eye stays open. " + LOOK)

S20 = 'bytedance/seedance-2.0'
JOBS_WALK_B_PROMPT = None
BASE = {'resolution': '720p', 'aspect_ratio': '3:4', 'generate_audio': False}
JOBS = {
    'walk-a': (S20, dict(BASE, image=P('walk-key.jpg'), duration=5, seed=11, prompt=WALK)),
    'walk-b': (S20, dict(BASE, image=P('walk-key.jpg'), duration=5, seed=23, prompt=WALK.replace(
        "Not marching, not stiff, not running.",
        "The arms swing clearly forward and back from the shoulders: when the near leg steps forward the near arm swings back "
        "and the far arm forward, and the other way round on the next step. Not marching, not stiff, not running. Smooth, fluid, "
        "continuous motion at the full frame rate: her body moves a little in every single frame, with no held frames, no "
        "stop-motion and no choppy limited animation."))),
    'walk-k1': ('kwaivgi/kling-v2.5-turbo-pro', dict(start_image=P('walk-key.jpg'), duration=5, prompt=JOBS_WALK_B_PROMPT,
        negative_prompt="walking forward across the frame, leaving the frame, camera movement, zoom, pan, turning towards the "
        "camera, running, jogging, marching, stiff legs, same arm and leg forward, extra limbs, deformed hands, ground, floor, "
        "shadow, background objects, text")),
    'stand-a': (S20, dict(BASE, image=P('stand-key.jpg'), last_frame_image=P('stand-key.jpg'), duration=4, seed=11, prompt=STAND)),
}

JOBS_WALK_B_PROMPT = JOBS['walk-b'][1]['prompt']
JOBS['walk-k1'][1]['prompt'] = JOBS_WALK_B_PROMPT.replace(' Smooth, fluid, continuous motion at the full frame rate: her body moves a little in every single frame, with no held frames, no stop-motion and no choppy limited animation.', ' Smooth, fluid, continuous motion.')

JOBS['walk-v1'] = ('google/veo-3.1', dict(image=P('walk-key916.jpg'), duration=4, resolution='720p', aspect_ratio='9:16',
                    generate_audio=False, seed=11, prompt=JOBS['walk-k1'][1]['prompt'],
                    negative_prompt=JOBS['walk-k1'][1]['negative_prompt'] + ", choppy motion, held frames, low frame rate"))

VEO_WALK = ("A small child painted in a soft hand-painted watercolour picture-book style, seen in strict side view facing right, "
            "walking in place on a plain flat blue background, as if on a treadmill: she keeps walking steadily but stays in the "
            "same spot in the centre of the frame and never moves forward. A natural, relaxed everyday walk at an easy pace with an "
            "even rhythm, like a real child strolling: the heel touches down first and the foot rolls to the toe, the legs pass "
            "each other under the body with the knees softly bent, the body rises a little over the standing leg and dips a little "
            "at each heel strike. Her arms swing in opposition to her legs, once per stride: when her near leg steps forward, her "
            "near arm swings back behind her hip and her far arm swings forward; on the next step her far leg steps forward, her "
            "near arm swings forward in front of her body and her far arm swings back. Loose, relaxed arms and open hands. Not "
            "marching, not stiff, not running. Smooth, continuous motion. The long tail of the red scarf trails behind her and "
            "ripples and flutters softly with every step. " + LOOK)
JOBS['walk-v2'] = ('google/veo-3.1', dict(JOBS['walk-v1'][1], seed=23, prompt=VEO_WALK))
JOBS['walk-v3'] = ('google/veo-3.1', dict(JOBS['walk-v1'][1], seed=37, prompt=VEO_WALK))

VEO_STAND = ("A small child painted in a soft hand-painted watercolour picture-book style, seen in strict side view facing right, "
             "standing still and relaxed on a plain flat blue background. A light, steady breeze blows from the front: the loose "
             "tail of the red scarf hanging behind her back sways and ripples gently and continuously, and the tips of her hair "
             "stir very slightly. She breathes slowly and calmly: her chest and shoulders rise and fall a little. She makes no "
             "gesture and takes no step: the feet stay planted, the arms hang relaxed at her sides, the head stays still and "
             "level, the eye stays open, she does not blink, does not talk and does not smile more. Subtle, calm, continuous "
             "motion. " + LOOK)
JOBS['stand-v1'] = ('google/veo-3.1', dict(image=P('stand-key916.jpg'), last_frame=P('stand-key916.jpg'), duration=4,
                    resolution='720p', aspect_ratio='9:16', generate_audio=False, seed=11, prompt=VEO_STAND,
                    negative_prompt="walking, stepping, turning, turning towards the camera, waving, gesture, talking, blinking, "
                    "camera movement, zoom, pan, extra limbs, deformed hands, ground, floor, shadow, background objects, text"))

VEO_STAND2 = ("A small child painted in a soft hand-painted watercolour picture-book style, seen in strict side view facing right, "
              "standing still, calm and relaxed on a plain flat blue background. A very light breeze: the long tail of the red "
              "scarf keeps hanging down behind her back, and only its loose lower end sways gently back and forth a little, slowly "
              "and evenly, with a soft ripple; it never lifts up or blows out sideways. She breathes slowly and calmly: her "
              "shoulders and chest rise and fall very slightly, once every two seconds. Everything else stays still: no gesture, "
              "no step, the feet planted, the arms hanging relaxed at her sides, the head still and level, the eye open; she does "
              "not blink, does not talk. Gentle, quiet, continuous motion. " + LOOK)
JOBS['stand-v2'] = ('google/veo-3.1', dict(JOBS['stand-v1'][1], seed=23, prompt=VEO_STAND2,
                    negative_prompt=JOBS['stand-v1'][1]['negative_prompt'] + ", closing eyes, strong wind, scarf blowing up, "
                    "scarf flying horizontally"))

JOBS['stand-s1'] = (S20, dict(BASE, image=P('stand-key.jpg'), last_frame_image=P('stand-key.jpg'), duration=4, seed=11,
                    prompt=VEO_STAND2))


def spent():
    path = os.path.join(W, 'ledger.md')
    if not os.path.exists(path):
        return 0.0
    return sum(float(m) for m in re.findall(r'\|\s*\$([0-9.]+)\s*\|\s*$', open(path).read(), re.M))


def ledger(line):
    path = os.path.join(W, 'ledger.md')
    if not os.path.exists(path):
        open(path, 'w').write('# Ledger: animation loops lane (budget $20)\n\n| Date (UTC) | Clip | Model | Prediction | Status | Seconds | Cost |\n'
                              '| --- | --- | --- | --- | --- | --- | --- |\n')
    open(path, 'a').write(line + '\n')


def main(name, extra=None):
    model, inp = JOBS[name]
    inp = dict(inp, **(extra or {}))
    price = PRICE[model] * inp['duration']
    have = spent()
    if have + price > BUDGET:
        raise SystemExit(f'budget: spent ${have:.2f}, this job ${price:.2f} would pass ${BUDGET:.2f}')
    record = {k: v for k, v in inp.items()}
    body = {k: (run.data_uri(v) if isinstance(v, str) and v.endswith('.jpg') else v) for k, v in inp.items()}
    p = run.call('POST', f'{run.API}/models/{model}/predictions', {'input': body})
    pid = p['id']
    print(name, 'started', pid, flush=True)
    os.makedirs(os.path.join(W, 'clips'), exist_ok=True)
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
