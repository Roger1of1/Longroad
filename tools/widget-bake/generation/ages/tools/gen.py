"""Run one generation for the ages lane (the grown-up and the older man; Roger's go of 26 November 2026, night, Seattle, $40 cap) on Replicate,
one at a time: W/clips/<name>.mp4 (or .png), a line in W/ledger.md and in generations.jsonl (W = DIR/ages).

    gen.py --work DIR NAME [JSON overrides]          NAME from JOBS below, or JOB-vN to rerun JOB with overrides
Refuses to start when the ledger plus this job's estimate would pass the lane's budget.
Options: --dry-run prints the request (inputs by name and SHA-256) and spends nothing; --accept-version ID goes on when the
model's latest version is not the one lib/models.json records; --no-pin-in-request (lib/replicate.py). Needs
REPLICATE_API_TOKEN in the environment (never in a file in the repository). Exit codes: 0 done, 1 a check failed, the budget
would be passed or the prediction did not succeed, 2 usage.

The prompts describe the body mechanics each age needs (Roger, 26 November 2026, night, Seattle: the older bodies' walks and the run need the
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

# The run (Roger, 26 November 2026, Seattle: the rig's run looked unnatural, "猥琐", hunched and sneaking). An upright, easy jog.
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

# Round 2 (Roger, 26 November 2026, night: "大人坐的姿势很喜欢衣服和腰带围巾很有质感我希望跑步时也有这些细节"; the grown-up's walk
# scarf stutters, because it moves to its own rhythm and no cut of middle-walk-v1 repeats it; the older man's back hand should
# stay behind him and never move, and his clothes clipped). First frames are repainted by Seedream with the texture Roger liked
# (middle-seatstill-v1-0.png, here prep/middle-texture.png, as the texture reference), then animated.
TEXTURE = ("Keep the first image's pose, size, position and framing exactly, on the same plain flat blue background. Repaint it "
           "as one finished hand-painted watercolour picture-book illustration with the rich texture of the second image: "
           "visible watercolour grain and soft washes in the coat, the folds of the fabric, the brown leather belt with its "
           "metal buckle, the red scarf's soft wool with folds and shading, a thin brown outline. The character looks exactly "
           "like the third image: the same face, eye, hair, clothes and colours. Not 3D, not a photo, not anime. No ground "
           "line, no shadow, no text, no border. ")
KEY916 = dict(size='2K', aspect_ratio='9:16', output_format='png')
JOBS['middle-runstill-v1'] = (SEEDREAM, dict(KEY916, prompt=TEXTURE + (
    "A young man running, seen in strict side view facing right, mid-stride: the body upright, both elbows bent at about a "
    "right angle, the hands loosely closed, the long coat swinging open around the legs, the red scarf streaming out behind "
    "him."), image_input=[P('middle-runpose-key.png'), P('middle-texture.png'), P('middle-ref-key.png')]))
JOBS['middle-walkstill-v1'] = (SEEDREAM, dict(KEY916, prompt=TEXTURE + (
    "A young man walking, seen in strict side view facing right, at the moment the front heel touches the ground: the arms "
    "swing loosely in opposition to the legs, the long coat swings with the legs, the tail of the red scarf hangs down "
    "behind his back."), image_input=[P('middle-walk-key.png'), P('middle-texture.png'), P('middle-ref-key.png')]))
JOBS['old-walkstill-v1'] = (SEEDREAM, dict(KEY916, prompt=TEXTURE.replace("the brown leather belt with its metal buckle, "
    "the red scarf's soft wool with folds and shading", "the brown waistcoat over the yellow sweater, the dark red collar") + (
    "An old man walking slowly with a wooden walking stick, seen in strict side view facing right: stooped, knees a little "
    "bent, a short step; his front hand holds the stick by its handle, its tip on the ground ahead of him; his other arm is "
    "bent behind him with the back of the hand resting on the small of his back. The waistcoat lies over the sweater, "
    "nothing passes through anything."), image_input=[P('old-walk-key.png'), P('middle-texture.png'), P('old-ref-key.png')]))

KEEP_TEXTURE = ("Keep the first frame's painted texture in every frame: the watercolour grain, the folds of the fabric, the "
                "leather belt and its buckle, the soft wool of the scarf. ")
MIDDLE_WALK2 = MIDDLE_WALK.replace(
    "The tail of the red scarf trails behind and ripples gently.",
    "The tail of the red scarf hangs down behind his back and swings gently in time with his steps, one small swing with "
    "every step, the same each step; it never blows up or flutters on its own.") + " " + KEEP_TEXTURE
OLD_WALK2 = OLD_WALK.replace(
    "His other arm hangs still behind him, bent at the elbow, and does not swing.",
    "His other arm stays bent behind him the whole time, the back of the hand resting on the small of his back; it never "
    "moves, never swings and never comes in front of his body.") + (
    " His waistcoat stays over his sweater and his arms stay outside his body: nothing passes through anything. His body "
    "stays in strict side view and never turns. ") + KEEP_TEXTURE.replace("the leather belt and its buckle, the soft wool of "
    "the scarf", "the waistcoat's mottled paint")
MIDDLE_RUN3 = MIDDLE_RUN2.replace("the tail of the red scarf streams out behind him and ripples.",
    "the tail of the red scarf streams out behind him and ripples in time with the strides.") + " " + KEEP_TEXTURE
JOBS['middle-walk-v2'] = (VEO, dict(BASE, image=P('middle-walk2-key.png'), prompt=MIDDLE_WALK2,
                          negative_prompt=MIDDLE_WALK_NEG + ', scarf blowing up, scarf flying, flapping scarf, blinking'))
JOBS['old-walk-v2'] = (VEO, dict(BASE, image=P('old-walk2-key.png'), prompt=OLD_WALK2,
                       negative_prompt=OLD_WALK_NEG + ', back arm swinging, hand leaving the back, arm in front of the body, '
                       'clothes passing through the body, body turning towards the camera, blinking'))
JOBS['middle-run-v3'] = (VEO, dict(BASE, seed=11, image=P('middle-run2-key.png'), prompt=MIDDLE_RUN3,
                         negative_prompt=RUN_NEG + ', walking, reaching forward, outstretched arm, straight elbow, blinking, '
                         'closing eyes'))

# old-walk-v2 (seed 23): the back hand stays put for two thirds of the cycle, but when the stick trails behind his legs the
# front arm sweeps back across his body and hides the back hand (reads as the clothes clipping). v3: the stick never trails.
OLD_WALK3 = OLD_WALK2.replace(
    "he lifts the stick a little, moves it forward and plants its tip on the ground together with his far foot, then leans a "
    "little of his weight on it while the near foot steps; the stick swings from the wrist and elbow, never above the hand.",
    "the stick always stays in front of him: its tip is planted a little ahead of his front foot, he leans a little on it, "
    "and as soon as his body comes level with it he lifts it and sets it forward again, before it can slope back behind "
    "him; the stick moves from the wrist and elbow, and the arm holding it stays in front of his body, never crossing it.")
assert OLD_WALK3 != OLD_WALK2
JOBS['old-walk-v3'] = (VEO, dict(JOBS['old-walk-v2'][1], seed=7, prompt=OLD_WALK3,
                       negative_prompt=JOBS['old-walk-v2'][1]['negative_prompt'] + ', stick behind the legs, stick sloping '
                       'backwards, dragging the stick, arm crossing the body'))

# Round 3 (the lead's review of 27 November 2026, 02:00 Seattle, inside Roger's $40 and "去打磨"): the stands were painted in
# round 1's flat style while the walks, run and seat are repainted; so the stands are repainted with each body's own walk
# repaint as the texture reference, then animated again (first = last frame). The older man's stand gets a breath and a
# small shift of weight (on Home the figure must be seen moving in every posture); his seat becomes a loop.
JOBS['middle-standstill-v1'] = (SEEDREAM, dict(KEY916, prompt=TEXTURE + (
    "A young man standing still and relaxed, seen in strict side view facing right, his weight on both feet, the arms hanging "
    "at his sides, the tail of the red scarf hanging down behind his back."),
    image_input=[P('middle-stand-key.png'), P('middle-texture-walk.png'), P('middle-ref-key.png')]))
JOBS['old-standstill-v1'] = (SEEDREAM, dict(KEY916, prompt=TEXTURE.replace("the brown leather belt with its metal buckle, "
    "the red scarf's soft wool with folds and shading", "the brown waistcoat's mottled paint over the yellow sweater, the dark "
    "red collar") + (
    "An old man standing still, stooped, seen in strict side view facing right, both hands resting on the handle of his "
    "wooden walking stick in front of him, its tip on the ground, his head at the same height as in the second image, his "
    "eye open."), image_input=[P('old-stand-key.png'), P('old-texture-walk.png'), P('old-ref-key.png')]))

JOBS['middle-stand-v2'] = (VEO, dict(BASE, image=P('middle-stand2-key.png'), last_frame=P('middle-stand2-key.png'),
                           prompt=MIDDLE_STAND + " " + KEEP_TEXTURE, negative_prompt=STAND_NEG))
OLD_STAND3 = OLD + (
    "He stands still, stooped, his hands resting on the handle of his walking stick in front of him, its tip planted on the "
    "ground. He is awake: his eye stays open and his head stays at the same height, looking calmly ahead and a little down. "
    "He breathes slowly and deeply, once every two seconds: his back and shoulders rise and fall clearly, and with each "
    "breath his weight shifts a little from one foot to the other and leans a little onto the stick and back. His feet stay "
    "planted and the stick's tip stays on the ground. Gentle, calm, continuous motion. " + OLD_LOOK + " "
    + KEEP_TEXTURE.replace("the leather belt and its buckle, the soft wool of the scarf", "the waistcoat's mottled paint"))
JOBS['old-stand-v3'] = (VEO, dict(BASE, seed=11, image=P('old-stand2-key.png'), last_frame=P('old-stand2-key.png'),
                        prompt=OLD_STAND3, negative_prompt=STAND_NEG + ', lifting the stick, moving the stick, nodding, '
                        'lowering the head, bowing the head, dozing, sleeping, falling asleep, drooping eyelids'))
OLD_SEAT2 = OLD + (
    "He sits on the ground resting, stooped, his knees drawn up and both hands resting on his knees; his walking stick lies "
    "still on the ground in front of him. He breathes slowly and calmly, once every two seconds: his back and shoulders rise "
    "and fall a little. Nothing else moves: his head stays at the same height, his eye stays open, his hands, feet, hair and "
    "the stick stay still. No wind. Gentle, quiet, continuous motion. " + OLD_LOOK)
JOBS['old-seat-v2'] = (VEO, dict(JOBS['old-seat-v1'][1], seed=11, prompt=OLD_SEAT2,
                       negative_prompt=SEAT_NEG + ', picking up the stick, moving the stick, wind, wind lines, hair blowing, '
                       'speed lines'))

# Round 5 (Roger, 27 November 2026, afternoon, Seattle: the older man is "最不精致": the head passes through the collar, the back
# hem and the thigh pass through each other, the thigh and knee joints show, the back hand swings, and there is no brush
# texture). A new key painting from a cleaned pose (tools/clean_pose.py: the trousers as one garment, the far hand painted
# out), with the grown-up's walk repaint as the paint reference and only the upper half of her painting of him (head to waist)
# as his likeness, so that the old lobed legs cannot come back through the reference.
OLD_KEY = ("Keep the first image's pose, size, position and framing exactly, on the same plain flat blue background. Paint it "
    "as one finished hand-painted watercolour picture-book illustration in exactly the brushwork of the second image: visible "
    "watercolour washes, blooms and paper grain on every garment, as strong as on the second image's coat, and a thin brown "
    "outline only on the outer silhouette. The character is the old man of the third image: the same face, grey hair, eye, "
    "dark red collar, mottled brown waistcoat over the yellow shirt, colours and proportions. An old man walking slowly with a "
    "wooden walking stick, seen in strict side view facing right, stooped, knees a little bent. His trousers are one soft "
    "brown garment over both legs: no seams, no outline round the thigh, no line across the knee, the folds only as soft "
    "darker washes. The dark red collar wraps round his neck and his jaw and chin are in front of it, the collar's front tip "
    "below his chin. The back hem of his shirt is short and lies over the trousers. His near hand holds the stick by its "
    "handle, the stick's tip on the ground ahead. His far arm is bent behind him, the forearm across the small of his back "
    "and the hand resting closed against the back of the waistcoat; no hand hangs at his side. Not 3D, not a photo, not "
    "anime. No ground line, no shadow, no text, no border.")
for _v in ('v1', 'v2', 'v3'):
    JOBS[f'old-walkkey-{_v}'] = (SEEDREAM, dict(KEY916, prompt=OLD_KEY, image_input=[P('old-walk3pose-key.png'),
                                 P('middle-texture-walk.png'), P('old-ref-upper.png')]))

# v1-v3 kept a pale fist hanging behind the hip (the painted-out hand read as one). v4-v5: the pose itself has the far arm on
# the lower back (keyposes.js 'walkhob': the elbow out behind, the hand behind his back), cleaned the same way.
OLD_KEY2 = OLD_KEY.replace("His far arm is bent behind him, the forearm across the small of his back and the hand resting "
    "closed against the back of the waistcoat; no hand hangs at his side.", "His far arm is bent behind him as in the first "
    "image, the elbow pointing back and the hand resting on the small of his back, mostly hidden behind his body; no hand "
    "hangs at his side.")
assert OLD_KEY2 != OLD_KEY
for _v in ('v4', 'v5'):
    JOBS[f'old-walkkey-{_v}'] = (SEEDREAM, dict(KEY916, prompt=OLD_KEY2, image_input=[P('old-walk4pose-key.png'),
                                 P('middle-texture-walk.png'), P('old-ref-upper.png')]))

OLD_WALK5 = OLD + (
    "He walks in place, as if on a treadmill: he keeps walking but stays in the same spot in the centre of the frame and never "
    "moves forward. A slow, careful old man's walk, about one step every second and a half: his back stays stooped and his "
    "knees a little bent; short steps, the feet lifted only a little and set down carefully. His near hand holds the walking "
    "stick by its handle: the stick always stays in front of him, its tip planted a little ahead of his front foot; he leans "
    "a little on it and, as his body comes level with it, lifts it and sets it forward again; the stick moves from the wrist "
    "and elbow. His far arm stays bent behind him exactly as in the first frame, the elbow out behind and the hand resting on "
    "the small of his back; it does not move at all, the whole time. His head and the dark red collar move together as one: "
    "the collar stays wrapped round his neck below his chin, and his chin never passes the collar. His shirt's back hem stays "
    "over his trousers. His body stays in strict side view and never turns. Smooth, continuous, unhurried motion. "
    + OLD_LOOK + " Keep the first frame's painted texture in every frame: the watercolour washes, blooms and paper grain on "
    "the shirt, the waistcoat and the trousers.")
JOBS['old-walk-v4'] = (VEO, dict(BASE, image=P('old-walk3-key.png'), prompt=OLD_WALK5,
                       negative_prompt=OLD_WALK_NEG + ', back arm swinging, moving the back arm, hand leaving the back, arm in '
                       'front of the body, chin passing the collar, collar sliding, clothes passing through the body, seams on '
                       'the trousers, body turning towards the camera, blinking'))

# old-walk-v4: the back elbow moves 11.9 px against the collar over the clip (old-walk-v2: 31.2). v5, the lead's suggestion:
# the same painting as first and last frame, so the clip returns to it.
JOBS['old-walk-v5'] = (VEO, dict(JOBS['old-walk-v4'][1], seed=7, last_frame=P('old-walk3-key.png')))

# Round 5: his stand and seat from the same painting as the new walk (old-walkkey-v4 as the paint reference), so the three
# postures are one painting; the poses cleaned the same way (tools/clean_pose.py).
OLD_PAINT = ("Keep the first image's pose, size, position and framing exactly, on the same plain flat blue background. Paint it "
    "as one finished hand-painted watercolour picture-book illustration of exactly the old man of the second image, in "
    "exactly its brushwork, colours and texture: visible washes, blooms and paper grain on the shirt, the waistcoat and the "
    "trousers, and a thin brown outline only on the outer silhouette; his face as in the third image. His trousers are one "
    "soft brown garment: no seams, no outline round the thigh, no line across the knee, folds only as soft darker washes. The "
    "dark red collar wraps round his neck, his jaw in front of it and the collar's front tip below his chin. Not 3D, not a "
    "photo, not anime. No ground line, no shadow, no text, no border. ")
JOBS['old-standkey-v1'] = (SEEDREAM, dict(KEY916, prompt=OLD_PAINT + (
    "He stands still, stooped, seen in strict side view facing right, both hands resting one over the other on the handle of "
    "his wooden walking stick in front of him, its tip on the ground, his eye open."),
    image_input=[P('old-stand3pose-key.png'), P('old-texture-new.png'), P('old-ref-upper.png')]))
JOBS['old-seatkey-v1'] = (SEEDREAM, dict(SEAT, prompt=OLD_PAINT + (
    "He sits on the ground resting, seen in strict side view facing right, stooped, his knees drawn up and both hands "
    "resting on his knees, his eye open. His wooden walking stick lies on the ground in front of his feet, fully visible and "
    "never passing through his body."),
    image_input=[P('old-seat3pose-key.png'), P('old-texture-new.png'), P('old-ref-upper.png')]))

TEXT_OLD = (" Keep the first frame's painted texture in every frame: the watercolour washes, blooms and paper grain on the shirt, "
            "the waistcoat and the trousers.")
JOBS['old-stand-v4'] = (VEO, dict(JOBS['old-stand-v3'][1], image=P('old-stand3-key.png'), last_frame=P('old-stand3-key.png'),
                        prompt=OLD_STAND3.replace("He breathes slowly and deeply, once every two seconds: his back and "
                        "shoulders rise and fall clearly", "He breathes slowly and gently, once every two seconds: his back "
                        "and shoulders rise and fall a little") + TEXT_OLD))
JOBS['old-seat-v3'] = (VEO, dict(JOBS['old-seat-v2'][1], image=P('old-seat3-key.png'), last_frame=P('old-seat3-key.png'),
                       prompt=OLD_SEAT2 + TEXT_OLD))

# Round 5, B: the child's run, as the grown-up runs (Roger: "小孩跑步的话，他的手摆的姿势还是有点奇怪，我更喜欢大人那种手臂弯曲的
# 那种跑步姿势，把小孩做的一样"), painted with the brush texture ("以后都做有笔触的"). This painting sets the child's later look.
# Route A: the grown-up's running painting as the pose; route B: the child's own rig run pose, its trousers cleaned.
CHILD_KEY = ("Paint one finished hand-painted watercolour picture-book illustration on a plain flat blue background, in exactly "
    "the brushwork of the third image: visible watercolour washes, blooms and paper grain on the coat and the trousers, a thin "
    "brown outline only on the outer silhouette. The character is the small child of the second image: the same face, big "
    "round head, short brown hair, red scarf, short yellow coat, brown trousers, grey shoes, colours and child's proportions "
    "(a big head and short legs). The child runs, seen in strict side view facing right, an easy upright jog: the body tall "
    "and upright, the head level; both elbows bent at about a right angle, the hands loosely closed into fists, the near arm "
    "forward and the far arm back, opposite to the legs, close to the sides; one leg forward with the foot about to land "
    "under the hips, the other pushing off behind. The red scarf's tail streams out behind. The trousers are one garment: no "
    "seams, no line across the knee. Not 3D, not a photo, not anime. No ground line, no shadow, no text, no border. ")
JOBS['child-runkey-a1'] = (SEEDREAM, dict(KEY916, prompt=CHILD_KEY + "Use the first image only for the running pose of the arms "
    "and legs, and draw the child at the child's own size and proportions, the feet on the same ground line.",
    image_input=[P('child-runpose-adult.png'), P('child-ref.png'), P('middle-texture-run.png')]))
JOBS['child-runkey-a2'] = JOBS['child-runkey-a1']
JOBS['child-runkey-b1'] = (SEEDREAM, dict(KEY916, prompt=CHILD_KEY + "Keep the first image's size, position and framing; "
    "straighten the body upright and bend both arms as described.",
    image_input=[P('child-runpose-key.png'), P('child-ref.png'), P('middle-texture-run.png')]))

# child-runkey-a1/a2 drew a younger, generic child: the likeness image (child-ref.png) was scaled 3x too large and showed only
# a cropped torso, no face. b1 has her child's face and proportions (from her parts through the rig pose): chosen.
CHILD_RUN3 = ("A small child painted in a soft hand-painted watercolour picture-book style, seen in strict side view facing "
    "right, on a plain flat blue background. " + RUN_BODY.format(who="The child", pron="the child").replace(
    "The arms are bent at about a right angle", "Both elbows stay clearly bent at about a right angle the whole time, the "
    "fists loosely closed, the forearms never reaching out straight; the arms are bent at about a right angle")
    + "The tail of the red scarf streams out behind and ripples in time with the strides. Keep exactly the same character as "
    "the first frame in every frame: the same face in profile, the open eye, the short brown hair, the red scarf, the short "
    "yellow coat, the brown trousers, the grey shoes, the thin brown outline, and the first frame's painted texture, the "
    "watercolour washes and paper grain, in the same colours. The child stays in strict profile facing right and never turns "
    "towards the camera; the eye stays open. " + FRAME)
JOBS['child-run-v2'] = (VEO, dict(BASE, seed=11, image=P('child-run3-key.png'), prompt=CHILD_RUN3,
                        negative_prompt=RUN_NEG + ', walking, reaching forward, outstretched arm, straight elbow, blinking, '
                        'closing eyes'))

# Round 5, the child again (the lead's review of 27 November 2026, 19:45 Seattle): b1 took its paint AND its person from the
# grown-up's run (a smaller head, his eye, nose and chin, his hair cut, his pale straw and pink). Only the paint may change.
# Inputs (tools/child_compose.py): the pose is b1's with her child's head put back at her proportions and the clothes in her
# hues; the likeness is the November key, her child large and whole; the brushwork comes from the grown-up's run cut below
# his scarf, so his face is not in it.
CHILD_KEY4 = ("Repaint the first image as one finished hand-painted watercolour picture-book illustration, on the same plain "
    "flat blue background. Keep the first image's pose, size, position, framing and proportions exactly: the head as big as "
    "it is there, about one sixth of the child's height, the long jumper and the short legs. Change only the paint: lay "
    "everything in soft watercolour washes with visible paper grain and gentle folds, in the brushwork of the third image, "
    "with a thin brown outline on the outer silhouette. The child is exactly the child of the second image and keeps that "
    "child's own face and colours: a big round head; a dark red-brown hair cap with one big swoop over the forehead; one "
    "tall dark oval eye, about a quarter of the face high; a large round pink blush on the cheek; a small dot of a nose; a "
    "short curved smile; a warm, saturated yellow jumper; a full red wool scarf whose tail streams out behind; dark brown "
    "trousers; grey shoes. Not the face of the third image: no almond eye, no eyebrow line, no drawn nose or chin. The child "
    "runs in strict side view facing right, upright, both elbows bent at about a right angle, the hands loosely closed into "
    "fists, the arms opposite to the legs. The jumper and the trousers are one garment each: no seams, no line across the "
    "knee. Not 3D, not a photo, not anime. No ground line, no shadow, no text, no border.")
JOBS['child-runkey-c1'] = (SEEDREAM, dict(KEY916, prompt=CHILD_KEY4, image_input=[P('child-run4pose-key.png'),
                           P('child-likeness.png'), P('middle-texture-coat.png')]))
JOBS['child-runkey-c2'] = JOBS['child-runkey-c1']

# c1 and c2 both kept her child's face (the tall oval eye, the round blush, the dot nose, the hair's swoop); c2's head is her
# ratio (0.170 of the height; c1 0.161), but the jumper came out pale again (saturation 0.46 against her 0.59): graded to her
# hues (tools/child_grade.py, child-runkey-c2g), then matted and prepped at the November figure height (child-run4-key.png).
CHILD_RUN4 = CHILD_RUN3.replace("the same face in profile, the open eye, the short brown hair, the red scarf, the short "
    "yellow coat, the brown trousers, the grey shoes,", "the same child's face in profile with its one tall dark oval eye, "
    "the large round pink blush, the small dot of a nose and the short smile, the dark red-brown hair with its swoop over "
    "the forehead, the full red scarf, the warm saturated yellow jumper, the dark brown trousers, the grey shoes (grey in "
    "every frame, never purple or mauve, also the far shoe),")
assert CHILD_RUN4 != CHILD_RUN3
JOBS['child-run-v3'] = (VEO, dict(BASE, seed=11, image=P('child-run4-key.png'), prompt=CHILD_RUN4,
                        negative_prompt=RUN_NEG + ', walking, reaching forward, outstretched arm, straight elbow, blinking, '
                        'closing eyes, purple shoe, mauve shoe, grown-up face, eyebrow, almond eye'))

# Round 6 (Roger, 27 November 2026, about 23:15 Seattle: "老人走路的时候，我不想让他头看地面，就是呈现一个正常走路，只是略显吃力的一个
# 状态"). Three key paintings from round 5's painting bent by tools/headup_warp.py (his stoop and his downward look are in her
# parts, so the rig cannot lift them): A her stoop with the head lifted; B the head level and the stoop about halved; C nearly
# upright. The painting itself (prep/old-walk3-key.png) is the paint and likeness reference.
OLD_HEADUP = ("Repaint the first image as one finished hand-painted watercolour picture-book illustration on the same plain flat "
    "blue background, with exactly the paint, brushwork, face, grey hair, dark red collar, brown waistcoat, yellow sweater, "
    "brown trousers, grey shoes and wooden walking stick of the second image, which is the same old man. Keep the first "
    "image's pose, size, position and framing. He walks in strict side view facing right with a wooden walking stick in his "
    "front hand, its tip on the ground ahead; his other hand rests on the small of his back. {body} His face is level and "
    "his eye looks straight ahead, not down; a little effort in the face: the brow slightly drawn, the mouth closed or "
    "barely open; calm, not miserable. His neck rises out of the dark red collar, which goes round the neck under the chin "
    "with a little room between collar and chin. The stick is straight. The trousers are one garment: no seams, no line "
    "across the knee. Not 3D, not a photo, not anime. No ground line, no shadow, no text, no border.")
HEADUP_BODY = {
    'A': "His back stays rounded and stooped as in the first image; only his head is lifted.",
    'B': "His back is only a little rounded, the shoulders still soft and the upper body leaning forward a little, some "
         "weight on the stick.",
    'C': "He is nearly upright: an ordinary walk with a slight forward lean and the stick.",
}
for _k, _b in HEADUP_BODY.items():
    JOBS[f'old-headupkey-{_k}'] = (SEEDREAM, dict(KEY916, prompt=OLD_HEADUP.format(body=_b),
                                   image_input=[P(f'old-headup{_k}-key.png'), P('old-walk3-key.png')]))

# B came out the most rounded of the three (the lead's "stoop about halved" was not met); A is the middle reading: the face
# level and looking ahead, the shoulders rounded, a slight forward lean, weight on the stick. The clip is from A
# (prep/old-walk4-key.png), first and last frame the painting, as old-walk-v5.
OLD_WALK6 = OLD_WALK5.replace("his back stays stooped and his knees a little bent;",
    "he looks straight ahead the whole time, his face level and his eye on the way ahead, never down at the ground; his "
    "shoulders stay softly rounded and he leans a little on the stick, a little effort in each step, steady and unhurried; "
    "his knees a little bent;").replace("His head and the dark red collar move together as one:",
    "His head stays up: it never drops or nods towards the ground. His head and the dark red collar move together as one:")
assert OLD_WALK6.count("looks straight ahead") == 1 and "never drops" in OLD_WALK6
JOBS['old-walk-v6'] = (VEO, dict(JOBS['old-walk-v4'][1], seed=7, prompt=OLD_WALK6, image=P('old-walk4-key.png'),
                       last_frame=P('old-walk4-key.png'),
                       negative_prompt=JOBS['old-walk-v4'][1]['negative_prompt'] + ', looking down, looking at the ground, '
                       'head dropping, chin down, bowing the head, nodding'))

# Round 7 (the lead's review of round 6, 27 November 2026, 23:50 Seattle: old-walk4-3s passes below the collar, but its head
# is not her older man). Pose A's body with his own head (round 5's painting, turned level, his own size:
# tools/own_head_key.py compose); the repaint only finishes the join; his head is then laid back over it, rigidly
# (own_head_key.py restore), so whatever the repaint does to the face is discarded.
OLD_JOIN = ("Keep the first image exactly as it is: the same old man, the same pose, size, position and framing, the same "
    "face, eye, eyebrow, grey hair, ear, clothes and colours, on the same plain flat blue background. Only finish the join "
    "between his head and his body: paint his neck between the chin and the dark red collar, the collar wrapped round the "
    "neck below the chin, and the yellow sweater's shoulder below the collar, in exactly the watercolour paint of the second "
    "image. Do not change his face or his head. Not 3D, not a photo, not anime. No ground line, no shadow, no text, no border.")
JOBS['old-walkkey-own'] = (SEEDREAM, dict(KEY916, prompt=OLD_JOIN, image_input=[P('old-walk5c-key.png'), P('old-walk3-key.png')]))

# The repaint of the join (old-walkkey-own) moved the head forward and redrew the face; it is not used. The key is the
# composite itself (own_head_key.py compose on pose A re-prepped at his own body size, old-walk4b, then grade to
# old-stand3's clothes): prep/old-walk5-key.png. The clip keeps round 6's walk and asks for his face to stay as painted.
OLD_WALK7 = OLD_WALK6 + (" His face stays exactly as in the first frame in every frame: the same soft round face, the one "
    "round dark eye, the short thick eyebrow, the three short strokes at the temple, the small open mouth, the round blush; "
    "no nose bridge, no nostril, no wrinkles added.")
JOBS['old-walk-v7'] = (VEO, dict(JOBS['old-walk-v6'][1], prompt=OLD_WALK7, image=P('old-walk5-key.png'),
                       last_frame=P('old-walk5-key.png'),
                       negative_prompt=JOBS['old-walk-v6'][1]['negative_prompt'] + ', realistic face, pointed nose, nostril, '
                       'deep wrinkles, heavy eyebrow, changing face'))

# Round 8 (Roger, 28 November 2026, about 00:28 Seattle: too young; the neck stuck in the scarf; still head down). Her head
# as drawn (the cheek stroke kept), raised out of the collar into round 6's carriage with a plain neck, the hair over the
# collar (own_head_key.py compose8): prep/old-walk6-key.png.
OLD_WALK8 = OLD_WALK7.replace(" no nose bridge, no nostril, no wrinkles added.", " no nose bridge, no nostril, no new lines.") + (
    " His head rides clear of the collar the whole time: his neck shows between the jaw and the collar, his chin is up and "
    "he looks ahead; the collar stays low round his neck and never covers his chin or the back of his hair.")
JOBS['old-walk-v8'] = (VEO, dict(JOBS['old-walk-v7'][1], prompt=OLD_WALK8, image=P('old-walk6-key.png'),
                       last_frame=P('old-walk6-key.png'),
                       negative_prompt=JOBS['old-walk-v7'][1]['negative_prompt'] + ', chin tucked into the collar, neck hidden, '
                       'collar over the chin'))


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
