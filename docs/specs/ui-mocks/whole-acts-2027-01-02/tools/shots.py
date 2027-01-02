#!/usr/bin/env python3
"""The eighteen takes of README.md: writes prompts/<name>.txt and prompts/<age>-neg.txt, and prints one line a take, in the order in which they are worth making:
    shots.py            (then, for each line: veo.py NAME FIRST LAST PROMPT NEG SEED --limit 12.00)
The words that made December's twenty-nine takes (docs/specs/ui-mocks/living-actions-2026-12-26/prompts) are here in one place: who it is, what stays still, what the camera does."""
from pathlib import Path

HERE = Path(__file__).resolve().parents[1]
STYLE = "painted in a soft hand-painted watercolour picture-book style, on a plain flat blue background"
WHO = {"child": f"A young boy, {STYLE},", "middle": f"A young man, {STYLE},", "old": f"A kind old man with white hair and small round glasses, {STYLE},"}
LOOKS = {
    "child": "the same pale skin, the same rosy cheeks, the same small nose, the same reddish-brown hair falling over the forehead, two even dark eyes with a small highlight; the big brick-red scarf "
             "whose tail hangs down behind him, the plain bright yellow jacket with wide sleeves, the chocolate trousers, the small dark shoes, the thin dark contour",
    "middle": "the same pale skin, the same rosy cheeks, the same small nose, the same short brown hair falling over the forehead, the same straight brows, two even dark eyes with a small highlight; "
              "the brick-red scarf, the bright lemon-yellow belted trench coat, closed up to the scarf, with its folded collar, its belt with the buckle and its cuff strap with the button, the chocolate "
              "trousers, the dark shoes, the thin brown contour",
    "old": "the same pale skin, the same rosy cheeks, the same small nose, the same warm white hair falling over the forehead, two even dark eyes with a small highlight, each clearly visible through "
           "its lens, the glasses always small, thin, round and level; the brick-red scarf, the plain yellow vest with no quilting over the cream sleeves, the chocolate trousers, the dark shoes, one "
           "straight wooden cane with its crook handle, always whole, never bending, never passing through his body or his legs, the thin brown contour"}
STAND = {
    "child": "stands on both feet, his body and his face in side view facing right, his mouth closed, as in the first frame.",
    "middle": "stands on both feet, his body and his face in side view facing right, his mouth closed, as in the first frame.",
    "old": "stands leaning on his wooden cane, his near hand on its crook, his body and his face in side view facing right, his mouth closed, as in the first frame. The cane stays planted on one spot, "
           "straight up, and his near hand stays closed on its crook from the first frame to the last; only his free far arm, the one beyond his body, ever moves away."}
SEAT = {
    "child": "sits on the ground with his knees up, leaning back on his near hand, which is flat on the ground behind him, his far hand on his knee,",
    "middle": "sits on the ground with one knee up and both hands folded round it,",
    "old": "sits on the ground with his knees up and both hands resting on his knee, his wooden cane lying flat on the ground beside his feet,"}
SITS = " his body in side view facing right, as in the first frame."
SPOT = "Both shoes stay on exactly the same spot all the time."
SEATED = "His seat and both shoes stay on exactly the same spot all the time; he does not get up."
#: One flowing movement: what December's takes did by themselves where the whole body was asked for, said in words.
FLOW = ("It is one flowing movement of the whole body, with weight in it, like hand-drawn animation: a small movement the other way before each big one, the shoulders and the back going along with "
        "the arm, the hair and the scarf following a moment later and settling softly; nothing ever starts or stops with a jerk, and nothing is ever quite stiff.")


def turned(age: str) -> str:
    """The face to us: asked for from the front, for "the head turns" was not enough (README of December, "Learned")."""
    glasses = ", both lenses of his small thin round glasses side by side and level" if age == "old" else ""
    smile = "a warm closed-mouth smile that comes slowly and reaches his eyes" if age == "old" else "a warm closed-mouth smile"
    return ("In the first half second he turns his head all the way towards the camera, until we see his face from the front: the whole round face, both eyes side by side" + glasses
            + f", the small nose in the middle, with {smile}.")


WAVE = {
    "child": "his near arm swings up high, well above his head and clear of his face, the palm open towards us, he goes up on his toes with it, and he waves, wide and cheerful: the forearm "
             "swings from side to side three times, from the elbow, his whole body swaying a little along",
    "middle": "his near arm goes up beside his head, well clear of his face, the palm open towards us, his weight goes over to one leg, and he waves, easy and friendly: the forearm swings from side to "
              "side three times, from the elbow; his other arm hangs loose, his coat stays closed",
    "old": "his free far arm comes up in front of him to the right of his face, bent at the elbow, the open hand beside his head and well clear of it, the palm towards us, and he waves, slow and wide: "
           "the forearm swings from side to side three times, from the elbow, his shoulders rocking a little along"}
SEAT_WAVE = {
    "child": "his far hand leaves his knee and goes up high in front of him to the right of his face, clear of it, the palm open towards us, and he waves, wide and cheerful: the forearm swings from side to side "
             "three times, from the elbow, and he rocks a little on his seat; his near hand stays flat on the ground behind him",
    "middle": "his far hand leaves his knee and comes up in front of him to the right of his face, clear of it, the palm open towards us, and he waves, easy and friendly: the forearm swings from side to "
              "side three times, from the elbow, and his back straightens with it; his near hand stays on his knee",
    "old": "his far hand leaves his knee and comes up in front of him to the right of his face, clear of it, the palm open towards us, and he waves, slow and wide: the forearm swings from side to side three "
           "times, from the elbow, his shoulders rocking a little along; his near hand stays on his knee"}


def waves(age: str) -> str:
    return (f"{STAND[age]} He notices somebody he likes. {turned(age)} He keeps his face turned to us while he waves: {WAVE[age]}. Then the arm comes down, he looks ahead to the right again and stands, "
            f"exactly as in the last frame. His chest and his hips stay in side view. {SPOT}")


def seat_waves(age: str) -> str:
    return (f"{SEAT[age]}{SITS} He notices somebody he likes. {turned(age)} He keeps his face turned to us while he waves: {SEAT_WAVE[age]}. Then the hand goes back to his knee, he looks ahead to the "
            f"right again and sits, exactly as in the last frame. {SEATED}")


def knees(age: str) -> str:
    return (f"{STAND[age]} He has just run and is out of breath. He bends forward from the hips, his knees give way a little, and he puts one hand on each knee, his arms straight, his head hanging. He takes "
            "two deep quick breaths: each time his back and his shoulders rise and sink, his mouth a little open. Then he lifts his head, pushes himself up with both hands off his knees, straightens, lets "
            f"his arms fall loose and stands, exactly as in the last frame. His body stays in side view and does not turn around. {SPOT}")


RUN = ("seen from the side, walking to the right at a steady, easy pace, as in the first frame. He stays in the same spot in the frame, as if on a treadmill. {why} He leans forward and breaks into a run: his arms "
       "bend and pump, his knees come up, and between two steps both feet are off the ground for a moment; eight quick light steps. Then he leans back a little, his steps get longer and slower, and he walks "
       "again at the same easy pace, exactly as in the last frame. His body and his face stay in side view facing right. A foot on the ground moves back evenly with the ground under it and never slides.")

NEG = ("camera movement, zoom, pan, cut, extra limbs, extra arms, third hand, extra fingers, missing fingers, deformed hands, ground, floor, shadow, background objects, text, motion lines, speed lines, stains, blotches, "
       "sliding, gliding, feet sliding, body warping, morphing, melting, body turning around, body turning to the camera, walking towards the camera, walking across the frame, leaving the frame, talking, chewing, third eye, "
       "uneven eyes, cross-eyed, realistic face, teeth, crying, angry, wind, scarf flying, flapping scarf, hair blowing, belly swelling, belly moving, floating, hovering, stiff, robotic, frozen, hand covering the face, "
       "arm crossing the face")
NEGATIVE = {"child": NEG, "middle": NEG + ", open coat, shirt, tie, collar of a shirt",
            "old": NEG + ", two canes, bent cane, broken cane, cane lifted, cane standing alone, cane passing through the legs, hand letting go of the cane, big glasses, crooked glasses, dark glasses, glare on the glasses"}

#: name, age, first key, last key ("-": none), seed, what happens. "asleep.X": that age's sleeping picture (README.md, "The keys").
SHOTS = [
    *((f"{age}-wave-stand-1", age, f"{age}-stand", f"{age}-stand", waves(age)) for age in WHO),
    *((f"{age}-wave-seat-1", age, f"{age}-seat", f"{age}-seat", seat_waves(age)) for age in WHO),
    ("child-wake-1", "child", "asleep.child", "child-seat",
     f"{SEAT['child']} asleep, his eyes closed, his chin sunk on his scarf, in side view facing right, as in the first frame. He wakes up slowly, as children do: he draws a breath, his head comes up in two soft "
     "steps with the eyes still closed, his far hand leaves his knee and he rubs one eye with the back of it, twice; then the hand sinks back to his knee, he blinks twice, stretches his back and looks ahead, "
     f"awake, exactly as in the last frame. His face stays in side view. {SEATED}"),
    ("middle-wake-1", "middle", "asleep.middle", "middle-seat",
     f"{SEAT['middle']} asleep, his eyes closed, his chin sunk on his scarf, in side view facing right, as in the first frame. He wakes up slowly: he draws a breath, his shoulders rise, his head comes up in two "
     "soft steps, his eyes open halfway, close once more and open; he rolls his shoulders back, his back gets long, and he looks ahead, awake, exactly as in the last frame. Both hands stay folded round his knee. "
     f"His face stays in side view. {SEATED}"),
    ("old-asleep-1", "old", "old-seat", "-",
     f"{SEAT['old']}{SITS} His mouth is closed. He is tired and falls asleep: his eyes close slowly behind his glasses, open once more, close; his shoulders sink, his head sinks forward in two soft steps until his "
     f"chin is on his scarf, and his back gets round with it. Then he sleeps and does not move any more until the end. His face stays in side view. {SEATED}"),
    ("old-wake-1", "old", "asleep.old", "old-seat",
     f"{SEAT['old']} asleep, his eyes closed behind his glasses, his chin sunk on his scarf, in side view facing right, as in the first frame. He wakes up slowly: he draws a breath, his head comes up in two soft "
     "steps, his eyes open and blink twice; his far hand leaves his knee, he pushes his glasses up his nose with one finger, the hand sinks back to his knee, his back straightens and he looks ahead, awake, exactly "
     f"as in the last frame. His face stays in side view. {SEATED}"),
    ("child-knees-1", "child", "child-stand", "child-stand", knees("child")),
    ("middle-knees-1", "middle", "middle-stand", "middle-stand", knees("middle")),
    ("middle-waist-1", "middle", "middle-stand", "middle-stand",
     f"{STAND['middle']} His back is stiff. He puts his near hand on the small of his back, his elbow pointing back, leans back over it a little, his chest coming forward, his chin up, his eyes closed for a moment "
     "with relief; he turns his shoulders loose, once one way and once the other, then the hand lets go, his arm falls loose and he stands, exactly as in the last frame. His other arm hangs loose, his coat stays "
     f"closed. His body stays in side view and does not turn around. {SPOT}"),
    ("old-yawn-2", "old", "old-stand", "old-stand",
     f"{STAND['old']} He is tired and yawns: his free far arm comes up and he holds one loose hand before his open mouth, his head goes back a little, his eyes close behind his glasses, his shoulders rise slowly with "
     "the breath and sink again. Then the mouth closes, the hand sinks down behind his body again, his eyes open sleepily and he stands, exactly as in the last frame. His face stays in side view. " + SPOT),
    ("old-deep-breath-1", "old", "old-stand", "old-stand",
     f"{STAND['old']} He enjoys the air by the sea. He draws one long deep breath through the nose: his back gets long, his shoulders go up and back, his chin rises, his eyes close. He keeps it for a moment, then he "
     "lets it go: his shoulders sink loose, his head comes down again, his eyes open, a small contented closed-mouth smile, and he stands, exactly as in the last frame. His face stays in side view. " + SPOT),
    ("old-cane-rest-1", "old", "old-stand", "old-stand",
     f"{STAND['old']} He has walked far and rests for a moment: he lets his weight sink on the cane, his knees give way a little, his shoulders and his head sink, his back gets round; his eyes stay open and look ahead. He "
     "breathes out slowly. Then he draws himself up again along the cane, his back straightens, his head comes up, and he stands, exactly as in the last frame. His face stays in side view. " + SPOT),
    ("child-dash-1", "child", "child-walk", "child-walk", RUN.format(why="Suddenly he feels like running, for joy.")),
    ("middle-jog-1", "middle", "middle-walk", "middle-walk", RUN.format(why="He feels fresh.")),
]


def prompt(age: str, what: str) -> str:
    return (f"{WHO[age]} {what} {FLOW} Keep exactly the same character as the first and last frames in every frame: {LOOKS[age]} and the soft watercolour washes and edges, in the same colours; no stains, no blotches. "
            "No wind: the scarf moves only with his body. No talking. His belly never swells. Locked-off camera: no zoom, no pan, no cut, the framing never changes, he stays in the same spot in the frame. No ground, no "
            "shadow, no other objects, no motion lines, no text.\n")


if __name__ == "__main__":
    folder = HERE / "prompts"
    folder.mkdir(exist_ok=True)
    for age, words in NEGATIVE.items():
        (folder / f"{age}-neg.txt").write_text(words + "\n")
    for seed, (name, age, first, last, what) in enumerate(SHOTS, 3101):
        (folder / f"{name}.txt").write_text(prompt(age, what))
        print(name, first, last, f"prompts/{name}.txt", f"prompts/{age}-neg.txt", seed)
