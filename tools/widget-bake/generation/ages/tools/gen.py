"""Run one generation for the ages lane (the grown-up and the older man; Roger's go of 27 November 2026, $40 cap) on Replicate,
one at a time: W/clips/<name>.mp4 (or .png), a line in W/ledger.md and in generations.jsonl (W = DIR/ages).

    gen.py --work DIR NAME [JSON overrides]          NAME from JOBS below, or JOB-vN to rerun JOB with overrides
Refuses to start when the ledger plus this job's estimate would pass the lane's budget.
Options: --dry-run prints the request (inputs by name and SHA-256) and spends nothing; --accept-version ID goes on when the
model's latest version is not the one lib/models.json records; --no-pin-in-request (lib/replicate.py). Needs
REPLICATE_API_TOKEN in the environment (never in a file in the repository). Exit codes: 0 done, 1 a check failed, the budget
would be passed or the prediction did not succeed, 2 usage.

The prompts describe the body mechanics each age needs (Roger, 27 November 2026: the older bodies' walks and the run need the
details of real movement): the walking cycle's contacts, the arms in opposition, what the coat and the cane do.
"""
import json
import os
import sys

sys.path.insert(0, os.path.join(os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__)))), 'lib'))
import workdir  # noqa: E402
import replicate  # noqa: E402

W = workdir.init('ages')
OPTS = replicate.job_options()
BUDGET = 40.0
P = lambda n: os.path.join(W, 'prep', n)
VEO = 'google/veo-3.1'

FRAME = ("Locked-off camera: no zoom, no pan, no cut, the framing never changes. No ground, no shadow, no other objects, "
         "no text.")
MIDDLE = ("A young man painted in a soft hand-painted watercolour picture-book style, seen in strict side view facing right, "
          "on a plain flat blue background. ")
MIDDLE_LOOK = ("Keep exactly the same character as the first frame in every frame: the same face in profile, the open black "
               "eye, the calm expression, the short brown hair, the red scarf, the long yellow coat with its brown belt, the "
               "brown trousers, the dark grey shoes, the thin brown outline and the soft watercolour washes, in the same "
               "colours. He stays in strict profile facing right the whole time and never turns towards the camera. " + FRAME)
OLD = ("An old man painted in a soft hand-painted watercolour picture-book style, seen in strict side view facing right, on a "
       "plain flat blue background. ")
OLD_LOOK = ("Keep exactly the same character as the first frame in every frame: the same face in profile, the open black eye, "
            "the grey hair, the dark red collar, the brown waistcoat over the yellow sweater, the brown trousers, the dark grey "
            "shoes, the wooden walking stick, the thin brown outline and the soft watercolour washes, in the same colours. He "
            "stays in strict profile facing right the whole time and never turns towards the camera. " + FRAME)

MIDDLE_WALK = MIDDLE + (
    "He walks in place, as if on a treadmill: he keeps walking steadily but stays in the same spot in the centre of the frame "
    "and never moves forward. A natural, unhurried adult walk with an even rhythm, about two steps a second. Each step: the "
    "heel strikes first with the knee almost straight, the foot rolls flat and then pushes off from the toes; the swinging leg "
    "passes under the body with the knee bent and the foot lifted just clear of the ground. The body rises slightly over the "
    "standing leg and settles slightly at each heel strike; the shoulders stay level and the head steady. The arms swing "
    "loosely from the shoulders in opposition to the legs, once per stride: when the near leg steps forward the near arm "
    "swings back and the far arm forward, and the other way round on the next step; the elbows are softly bent and the hands "
    "relaxed. The long coat swings with the legs: its hem opens forward over the stepping leg and sways back, with a soft "
    "delay. The tail of the red scarf trails behind and ripples gently. Smooth, continuous motion. " + MIDDLE_LOOK)
MIDDLE_WALK_NEG = ("walking forward across the frame, leaving the frame, camera movement, zoom, pan, turning towards the camera, "
                   "running, jogging, marching, stiff legs, robotic motion, same arm and leg forward, shuffling, extra limbs, "
                   "deformed hands, ground, floor, shadow, background objects, text, choppy motion, held frames, low frame "
                   "rate")
MIDDLE_STAND = MIDDLE + (
    "He stands still, calm and relaxed, his weight resting easily on both feet. A very light breeze: the tail of the red scarf "
    "behind his back sways gently a little, slowly and evenly, with a soft ripple; it never lifts up or blows out sideways; "
    "the hem of the coat stirs very slightly. He breathes slowly: his chest and shoulders rise and fall very slightly. "
    "Everything else stays still: no gesture, no step, the feet planted, the arms hanging relaxed at his sides, the head "
    "still and level, the eye open; he does not blink and does not talk. Gentle, quiet, continuous motion. " + MIDDLE_LOOK)
STAND_NEG = ("walking, stepping, turning, turning towards the camera, waving, gesture, talking, blinking, closing eyes, camera "
             "movement, zoom, pan, extra limbs, deformed hands, ground, floor, shadow, background objects, text, strong wind, "
             "scarf blowing up, scarf flying horizontally")

OLD_WALK = OLD + (
    "He walks in place, as if on a treadmill: he keeps walking but stays in the same spot in the centre of the frame and never "
    "moves forward. A slow, careful old man's walk, about one step a second: his back stays stooped and his knees stay a "
    "little bent the whole time; short steps, the feet lifted only a little and set down flat and carefully. His front hand "
    "holds the walking stick by its handle: he lifts the stick a little, moves it forward and plants its tip on the ground "
    "together with his far foot, then leans a little of his weight on it while the near foot steps; the stick swings from the "
    "wrist and elbow, never above the hand. His other arm hangs still behind him, bent at the elbow, and does not swing. His "
    "head stays low and steady, bobbing only slightly with each step. Smooth, continuous, unhurried motion. " + OLD_LOOK)
OLD_WALK_NEG = ("walking forward across the frame, leaving the frame, camera movement, zoom, pan, turning towards the camera, "
                "fast walking, running, marching, long strides, straightening up, swinging the stick high, the stick leaving "
                "the hand, both arms swinging, stiff legs, robotic motion, extra limbs, extra stick, deformed hands, ground, "
                "floor, shadow, background objects, text, choppy motion, held frames, low frame rate")
OLD_STAND = OLD + (
    "He stands still, stooped, both hands resting on the handle of his walking stick in front of him, its tip planted on the "
    "ground. He breathes slowly and calmly: his back and shoulders rise and fall very slightly. A very light breeze stirs his "
    "hair a little. Everything else stays still: no gesture, no step, the feet planted, the stick does not move, the head "
    "still, the eye open; he does not blink and does not talk. Gentle, quiet, continuous motion. " + OLD_LOOK)

BASE = dict(duration=4, resolution='720p', aspect_ratio='9:16', generate_audio=False, seed=23)
JOBS = {
    'middle-walk-v1': (VEO, dict(BASE, image=P('middle-walk-key.png'), prompt=MIDDLE_WALK, negative_prompt=MIDDLE_WALK_NEG)),
    'middle-stand-v1': (VEO, dict(BASE, image=P('middle-stand-key.png'), last_frame=P('middle-stand-key.png'),
                                  prompt=MIDDLE_STAND, negative_prompt=STAND_NEG)),
    'old-walk-v1': (VEO, dict(BASE, image=P('old-walk-key.png'), prompt=OLD_WALK, negative_prompt=OLD_WALK_NEG)),
    'old-stand-v1': (VEO, dict(BASE, image=P('old-stand-key.png'), last_frame=P('old-stand-key.png'),
                               prompt=OLD_STAND, negative_prompt=STAND_NEG + ', lifting the stick, moving the stick')),
}
# old-stand-v1 (seed 23): he bowed his head and dozed off with his eyes shut, twice in 4 s. v2 keeps him awake and the head up.
OLD_STAND2 = OLD + (
    "He stands still, stooped, both hands resting on the handle of his walking stick in front of him, its tip planted on the "
    "ground. He is awake and attentive: his head stays up at the same height the whole time, he looks calmly ahead, his eye "
    "stays wide open. He breathes slowly and calmly, one breath every two seconds: his back and shoulders rise and fall a "
    "little, and his weight settles a little onto the stick and back. A very light breeze stirs his grey hair a little. No "
    "gesture, no step, the feet planted, the stick does not move, he does not talk. Gentle, quiet, continuous motion. "
    + OLD_LOOK)
JOBS['old-stand-v2'] = (VEO, dict(JOBS['old-stand-v1'][1], seed=7, prompt=OLD_STAND2, negative_prompt=STAND_NEG
                        + ', lifting the stick, moving the stick, nodding, lowering the head, bowing the head, dozing, '
                        'sleeping, falling asleep, drooping eyelids'))


def main(name, extra=None):
    if name in JOBS:
        model, inp = JOBS[name]
    else:
        model, inp = JOBS[name.rsplit('-', 1)[0] + '-v1']
    inp = dict(inp, **(extra or {}))
    replicate.video_job(W, 'ages', 'ages lane: the grown-up and the older man (budget $40)', name, model, inp, BUDGET, OPTS)


if __name__ == '__main__':
    args = workdir.positional(__doc__, 1, 2)
    main(args[0], json.loads(args[1]) if len(args) > 1 else None)
