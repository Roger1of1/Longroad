"""Run one video generation on Replicate (one at a time), save the clip to W/clips/<name>.mp4 and add a line to W/ledger.md
and to generations.jsonl (W = DIR/loops).

    gen.py --work DIR NAME [JSON overrides]      (NAME from JOBS below)
Refuses to start when the ledger plus this job's estimate (lib/models.json) would pass the lane's budget.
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

W = workdir.init('loops')
OPTS = replicate.job_options()
BUDGET = 20.0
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


def main(name, extra=None):
    model, inp = JOBS[name]
    inp = dict(inp, **(extra or {}))
    for k in ('prompt', 'negative_prompt'):
        if isinstance(inp.get(k), str):
            inp[k] = outfit.phrase(inp[k])
    replicate.video_job(W, 'loops', 'animation loops lane (budget $20)', name, model, inp, BUDGET, OPTS)


if __name__ == '__main__':
    args = workdir.positional(__doc__, 1, 2)
    main(args[0], json.loads(args[1]) if len(args) > 1 else None)
