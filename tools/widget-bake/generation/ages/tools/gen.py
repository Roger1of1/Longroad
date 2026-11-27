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

# The seats: the rig's seated poses have a flat-cut coat (the grown-up) and a stick through the body (the older man), so each is
# first repainted by Seedream 5 Pro as a clean still (the rig render first, her painting of the body second), then animated.
SEEDREAM = 'bytedance/seedream-5-pro'
REPAINT = ("Keep the first image's pose, size, position and framing exactly, on the same plain flat blue background. Repaint it "
           "as one clean, finished hand-painted watercolour picture-book illustration of the character in the second image: the "
           "same face, eye, hair, clothes, colours, soft watercolour washes and thin brown outline. ")
MIDDLE_SEAT_STILL = REPAINT + (
    "A young man sits on the ground in strict side view facing right, relaxed, his knees drawn up and his hands resting on "
    "his knees. His long yellow coat with its brown belt falls naturally around him: its hem lies in soft folds on the ground "
    "behind and under him, with no straight cut edge. The red scarf hangs down his back. Calm expression, eye open. Not 3D, "
    "not a photo, not anime. No ground line, no shadow, no text, no border.")
OLD_SEAT_STILL = REPAINT + (
    "An old man sits on the ground in strict side view facing right, resting, his back stooped, his knees drawn up, both "
    "hands resting on his knees. His wooden walking stick lies on the ground beside him, in front of his feet, fully visible "
    "and never passing through his body. Calm, tired expression, eye open. Not 3D, not a photo, not anime. No ground line, "
    "no shadow, no text, no border.")
SEAT = dict(size='2K', aspect_ratio='16:9', output_format='png')
JOBS['middle-seatstill-v1'] = (SEEDREAM, dict(SEAT, prompt=MIDDLE_SEAT_STILL,
                                              image_input=[P('middle-seatpose-key.png'), P('middle-ref-key.png')]))
JOBS['old-seatstill-v1'] = (SEEDREAM, dict(SEAT, prompt=OLD_SEAT_STILL,
                                           image_input=[P('old-seatpose-key.png'), P('old-ref-key.png')]))

MIDDLE_SEAT = MIDDLE + (
    "He sits on the ground resting, his knees drawn up and his hands resting on his knees. A very light breeze: the red scarf "
    "hanging down his back sways gently a little, slowly and evenly; it never lifts up. He breathes slowly: his chest and "
    "shoulders rise and fall very slightly, once every two seconds. Everything else stays still: his hands stay on his knees, "
    "his feet and the coat stay where they are, the head is still and level, the eye stays open; he does not blink, does not "
    "talk, does not get up. Gentle, quiet, continuous motion. " + MIDDLE_LOOK)
OLD_SEAT = OLD + (
    "He sits on the ground resting, stooped, his knees drawn up and both hands resting on his knees; his walking stick lies "
    "still on the ground in front of him. He is awake: his head stays at the same height, his eye stays open. He breathes "
    "slowly and calmly, once every two seconds: his back and shoulders rise and fall a little. A very light breeze stirs his "
    "grey hair a little. Everything else stays still: the hands, the feet and the stick do not move; he does not blink, does "
    "not talk, does not get up. Gentle, quiet, continuous motion. " + OLD_LOOK)
SEAT_NEG = STAND_NEG + (", standing up, getting up, moving the hands, nodding, lowering the head, bowing the head, dozing, "
                        "sleeping, drooping eyelids")
SEAT_V = dict(BASE, aspect_ratio='16:9')
JOBS['middle-seat-v1'] = (VEO, dict(SEAT_V, image=P('middle-seat-key.png'), last_frame=P('middle-seat-key.png'),
                                    prompt=MIDDLE_SEAT, negative_prompt=SEAT_NEG))
JOBS['old-seat-v1'] = (VEO, dict(SEAT_V, seed=7, image=P('old-seat-key.png'), last_frame=P('old-seat-key.png'),
                                 prompt=OLD_SEAT, negative_prompt=SEAT_NEG + ', picking up the stick, moving the stick'))

# The run (Roger, 26-27 November 2026: the rig's run looked unnatural, "猥琐", hunched and sneaking). An upright, easy jog.
RUN_BODY = (
    "{who} runs in place, as if on a treadmill: {pron} keeps running but stays in the same spot in the centre of the frame and "
    "never moves forward. An easy, natural, cheerful jog, about two and a half strides a second. The body stays tall and "
    "upright, leaning forward only very slightly from the ankles; the chest is open, the shoulders relaxed and low, the head "
    "level and steady, looking ahead. Each stride: the foot lands softly under the hips, not far in front; the knee of the "
    "standing leg bends a little to take the weight and then straightens to push off; there is a short moment with both feet "
    "off the ground; the back foot lifts behind towards the seat, and the front knee comes up moderately in front. The arms "
    "are bent at about a right angle and swing forward and back from the shoulders, in opposition to the legs, close to the "
    "sides, the hands loosely closed; they never cross in front of the body. The body bounces only a little. Smooth, "
    "continuous motion. ")
RUN_NEG = ("running forward across the frame, leaving the frame, camera movement, zoom, pan, turning towards the camera, "
           "hunched, crouching, sneaking, creeping, tiptoeing, leaning far forward, head pushed forward, high knees, sprinting, "
           "bouncing high, stiff arms, straight arms, flailing arms, arms crossing the body, same arm and leg forward, extra "
           "limbs, deformed hands, ground, floor, shadow, background objects, text, choppy motion, held frames, low frame rate")
CHILD_LOOK = ("Keep exactly the same character as the first frame in every frame: the same face in profile, the open black "
              "eye, the calm expression, the short brown hair, the red scarf, the yellow coat, the brown trousers, the grey "
              "shoes, the thin brown outline and the soft watercolour washes, in the same colours. She stays in strict profile "
              "facing right the whole time and never turns towards the camera. " + FRAME)
CHILD_RUN = ("A small child painted in a soft hand-painted watercolour picture-book style, seen in strict side view facing "
             "right, on a plain flat blue background. " + RUN_BODY.format(who="She", pron="she")
             + "The long tail of the red scarf streams out behind her and ripples. " + CHILD_LOOK)
MIDDLE_RUN = (MIDDLE + RUN_BODY.format(who="He", pron="he") + "The long coat swings and opens with the legs, and the tail of "
              "the red scarf streams out behind him and ripples. " + MIDDLE_LOOK)
# child-run-key.jpg: the November walk input, loops/prep/walk-key916.jpg (sha256 c304aef0..., sources.sha256)
JOBS['child-run-v1'] = (VEO, dict(BASE, image=P('child-run-key.jpg'), prompt=CHILD_RUN, negative_prompt=RUN_NEG))
JOBS['middle-run-v1'] = (VEO, dict(BASE, image=P('middle-walk-key.png'), prompt=MIDDLE_RUN, negative_prompt=RUN_NEG))

# middle-run-v1 (seed 23): the near arm reached out almost straight in front for a third of the cycle, and he blinked.
MIDDLE_RUN2 = MIDDLE_RUN.replace("The arms are bent at about a right angle",
    "Both elbows stay clearly bent at about a right angle the whole time, the forearms never reaching out straight; the arms "
    "are bent at about a right angle").replace("looking ahead.", "looking ahead, the eye open; he does not blink.")
JOBS['middle-run-v2'] = (VEO, dict(JOBS['middle-run-v1'][1], seed=7, prompt=MIDDLE_RUN2,
                         negative_prompt=RUN_NEG + ', reaching forward, outstretched arm, straight elbow, blinking, closing eyes'))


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
