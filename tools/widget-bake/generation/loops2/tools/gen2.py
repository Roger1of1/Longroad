"""Run one Veo 3.1 image-to-video generation on Replicate (one at a time), save W/clips/<name>.mp4, add a line to W/ledger.md
and to generations.jsonl (W = DIR/loops2).

    gen2.py --work DIR NAME [JSON overrides]
The still is both the first and the last frame. Refuses to start when the ledger plus this job's estimate would pass the
lane's $12 budget.
Options: --dry-run prints the request (inputs by name and SHA-256) and spends nothing; --accept-version ID goes on when the
model's latest version is not the one lib/models.json records; --no-pin-in-request (lib/replicate.py). Needs
REPLICATE_API_TOKEN in the environment (never in a file in the repository). Exit codes: 0 done, 1 a check failed, the budget
would be passed or the prediction did not succeed, 2 usage.
"""
import json, os, sys

sys.path.insert(0, os.path.join(os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__)))), 'lib'))
import workdir  # noqa: E402
import outfit  # noqa: E402
import replicate  # noqa: E402

W = workdir.init('loops2')
OPTS = replicate.job_options()
BUDGET = 12.0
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


def main(name, extra=None):
    if name in JOBS:
        model, inp = JOBS[name]
    else:
        # NAME like knees-v3 reuses knees-v1's job with overrides
        model, inp = JOBS[name.rsplit('-', 1)[0] + '-v1']
    inp = dict(inp, **(extra or {}))
    for k in ('prompt', 'negative_prompt'):
        if isinstance(inp.get(k), str):
            inp[k] = outfit.phrase(inp[k])
    replicate.video_job(W, 'loops2', 'animation loops lane 2 (budget $12)', name, model, inp, BUDGET, OPTS)


if __name__ == '__main__':
    args = workdir.positional(__doc__, 1, 2)
    main(args[0], json.loads(args[1]) if len(args) > 1 else None)
