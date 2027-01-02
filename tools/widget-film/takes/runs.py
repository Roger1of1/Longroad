"""The runs: the widget's drawings of a run in the walk's colours, a round of them in which both arms swing with the legs, and the clips out of the walk into it and back."""
from __future__ import annotations

import json
from functools import lru_cache

import cv2
import numpy as np
from PIL import Image

import bridge as B
import colour
import face
import feet
import jogger
import join
import marks
import stage as S

#: How many drawings there are in a run's pack before it repeats itself.
DRAWN = {"child": 60, "middle": 30}

#: By age. `round`: the stretches of the pack's drawings a round is made of (in the child's pack the near arm stays behind for three steps running, 40 to 59: that stretch is left out), and the
#: drawing that follows a stretch in the pack: the next one begins by running out of it, over three pictures.
#: `into`, `out`: one line a picture between the walk and the run: how much of the run, the walk's time, the run's time, the two drawings that are bent, how far the run's points are lifted (px: the
#: far foot of the walk stands higher than the run's), and the drawing the far sleeve behind the back is taken from with its way (px) until it is gone.
#: `joint`: the round's drawing at which the clips of the way in and the way out meet the round. The grown-up's ways stand in `jogger.py`.
#: `last`, `then`: the walk's drawing before the run and after it; `begin`, `end`: the run's first whole drawing and its last (of the round); `up`: how far those round them are lifted.
RUNS = {
    "child": {
        "round": [(0, 40), (20, 40)], "follows": 40,
        "into": [(.2, 11.1, 16.9, 11, 17, 18, None), (.4, 12.4, 17.6, 12, 18, 18, None), (.6, 13.75, 18.4, 12, 18, 18, None), (.8, 14.95, 19.2, 12, 19, 18, None)],
        "out": [(.8, 9.2, 15.0, 9, 15, 8, (15, (0, 0))), (.6, 10.2, 16.0, 10, 16, 12, (16, (8, 0))), (.4, 11.45, 17.0, 11, 17, 17, (17, (14, 4))), (.2, 12.85, 17.9, 12, 18, 18, (18, (20, 8)))],
        "last": 10, "then": 14, "begin": 20, "end": 14, "up": {20: 18, 21: 18, 22: 18, 23: 18, 24: 14, 25: 9, 26: 4, 74: 4}, "joint": 1,
    },
    "middle": {"round": [(0, 30)], "follows": 0, "last": 14, "then": 21, "begin": 24, "end": 16, "up": {}, "joint": 0},
}


#: The walk's brown belt and its buckle, out of the yellow ones of the grown-up's run: what each channel is multiplied by.
LEATHER, BUCKLE = np.array([0.61, 0.415, 0.525], np.float32), np.array([0.80, 0.62, 0.95], np.float32)


@lru_cache(2)
def painted(age: str) -> list:
    """The pack's sixty drawings, in the walk's colours (kept beside the mattes). The grown-up's are thirty, twice."""
    kept = S.WORK / f"run-{age}.npz"
    if not kept.is_file():
        drawn = [S.drawing(age, B.RUN[age], k) for k in range(DRAWN[age])]
        row = colour.washed(drawn, age, ring=True)
        by = colour.factors([*row, *row, *row], age, 4.0)["skin"][len(row):2 * len(row)]
        row = [colour.toned(p, age, {"skin": f}) for p, f in zip(row, by)]
        if age == "middle":
            for which, gain in ((0, LEATHER), (1, BUCKLE)):
                row = [np.dstack([p[..., :3] * (1 + (gain - 1) * m[..., None]), p[..., 3]]) for p, m in zip(row, marks.carried(drawn, marks.BELT, which))]
            row = [S.shifted(p, 0, jogger.sinks(k)) for k, p in enumerate(row)]
        if age == "child":                                                       # a flat little line in the pack; he runs because he is glad
            lie, _ = face.lies([*row[-4:], *row, *row[:4]])
            row = [face.smiling(face.wiped(p, m), m) for p, m in zip(row, lie[4:-4])]
        np.savez_compressed(kept, p=np.stack([(p * 255 + 0.5).astype(np.uint8) for p in row]))
    return list(np.load(kept)["p"])


def own(age: str, k: int) -> np.ndarray:
    return painted(age)[k % DRAWN[age]].astype(np.float32) / 255


def order(age: str) -> list[int]:
    return [k for a, b in RUNS[age]["round"] for k in range(a, b)]


@lru_cache(2)
def rounds(age: str) -> tuple[list, list]:
    """The round's pictures and where each comes from: stretches of the pack that run into each other."""
    run = RUNS[age]
    made, names_ = [], []
    for a, b in run["round"]:
        for i, k in enumerate(range(a, b)):
            after = run["follows"] + i
            if i < 3 and a != run["follows"]:
                w = float(join.smooth((i + 1) / 4))
                made.append(join.meld(own(age, after), own(age, k), w))
                names_.append(f"run {after} > run {k} ({w:.2f})")
            else:
                made.append(own(age, k))
                names_.append(f"run {k}")
    return made, names_


def bridged(age: str, which: str) -> tuple[list, list, list]:
    """The pictures between the walk and the run (`into`) or the run and the walk (`out`), their names, and where the planted far heel is in each."""
    if age == "middle":
        return jogger.bridged(which)
    table = RUNS[age][which]
    walk = B.followed_through(age, "walk", min(int(r[1]) for r in table), max(int(r[1]) + 1 for r in table))
    run = B.followed_through(age, "run", min(int(r[2]) for r in table), max(int(r[2]) + 1 for r in table))
    walking = {k: B.Drawing(S.walk(age, k), walk[k]) for k in sorted({r[3] for r in table})}
    running = {k: B.Drawing(own(age, k), run[k], True) for k in sorted({r[4] for r in table} | {r[6][0] for r in table if r[6]})}
    made, names_, heel = [], [], []
    for w, t, r, kt, kr, up, far in table:
        pose = B.between(B.moment(walk, t), B.lifted(B.moment(run, r), up), w)
        under = None
        if far is not None:
            k, more = far
            dx, dy = np.array(pose["coat back 1"]) - np.array(run[k]["coat back 1"])
            under = (running[k].far, (dx + more[0], dy + more[1]))
        made.append(B.one_out_of_two(walking[kt], running[kr], pose, w, under))
        names_.append(f"walk {t:g} > run {r:g} ({w:.2f})")
        heel.append(pose["far heel low"][0])
    return made, names_, heel


#: How far the ground goes back in the run from one drawing to the next (px: the middle of the steps in which a shoe stands flat), and on the way out while he is in the air.
PACE = {"child": 50.6, "middle": 38.3}
SLOWING = {"child": (50.0, 48.0, 45.0), "middle": (37.0, 35.0)}


def far_heel(age: str, kind: str, k: int) -> float:
    """Where the heel of the far shoe stands in a drawing of the walk or the run (px)."""
    if age == "middle":
        return jogger.pose(kind, k)["far heel"][0] if kind == "walk" or k <= 23 else jogger.pose(kind, 23)["far heel"][0] - PACE[age] * (k - 23)
    return B.followed_through(age, kind, k, k)[k]["far heel low"][0]


def through(age: str, word: str, turns: int = 0, half: str = ""):
    """Out of the walk, the short way or `turns` rounds more, and back into the walk; `half`: only the way in (up to the round's first drawing) or only the way out."""
    import clips
    run = RUNS[age]
    row, names_ = rounds(age)
    n = len(row)
    ks = list(range(run["begin"], n * (1 + turns) + run["end"] + 1))
    joint = run["joint"]
    if half == "in":
        ks = [k for k in ks if k < n + joint]
    if half == "out":
        ks = [k for k in ks if k >= n + joint]
    lift = {k if k < n else k + n * turns: v for k, v in run["up"].items()}
    made, names, into = [S.shifted(row[k % n], 0, -lift.get(k, 0)) for k in ks], [names_[k % n] for k in ks], [PACE[age]] * len(ks)
    walk_at = lambda k: far_heel(age, "walk", k)
    after = PACE[age]
    if half != "out":
        one, one_names, heel = bridged(age, "into")
        begin = far_heel(age, "run", run["begin"])
        steps = -np.diff([walk_at(run["last"]), *heel, begin])
        made, names, into = one + made, one_names + names, [*steps[:-1], steps[-1], *into[1:]]
    if half != "in":
        two, two_names, heel = bridged(age, "out")
        steps = -np.diff([*heel[len(SLOWING[age]) - 1:], walk_at(run["then"])])
        made, names, into, after = made + two, names + two_names, [*into, *SLOWING[age], *steps[:-1]], steps[-1]
    size = S.ROUND[age]
    return clips.Made(age, word, "run" if half == "out" else "walk", "run" if half == "in" else "walk", made, names, joint if half == "out" else (run["last"] + 1) % size, joint if half == "in" else run["then"], "",
                      row[joint - 1] if half == "out" else S.walk(age, run["last"]), row[joint] if half == "in" else S.walk(age, run["then"]),
                      {"road": ([round(float(v) / S.PX[age], 2) for v in into], round(float(after) / S.PX[age], 2))})


def pack(age: str) -> None:
    """The run's round for the film, in its pack's own size and names: $TAKES_OUT/<age>.run/frame-00.png to frame-59.png and build.json."""
    info = S.build(B.RUN[age])
    row, names_ = rounds(age)
    folder = S.OUT / f"{age}.run"
    folder.mkdir(parents=True, exist_ok=True)
    wide, high = info["canvas"]
    s, (ox, oy) = S.PX[age] / info["pxPerUnit"], info["originPx"]
    m = np.float32([[s, 0, S.ORIGIN[0] - ox * s + 0.5 * s - 0.5], [0, s, S.ORIGIN[1] - oy * s + 0.5 * s - 0.5]])
    for k, p in enumerate(row):
        small = cv2.warpAffine(S.blurred(p, 0.35 * s), m, (wide, high), flags=cv2.INTER_CUBIC | cv2.WARP_INVERSE_MAP, borderValue=0)
        Image.fromarray(S.straight(S.tidy(small)), "RGBA").save(folder / f"frame-{k:02d}.png", optimize=True)
    (folder / "build.json").write_text(json.dumps({"clip": f"{age}.run", "fps": 30, "frames": len(row), "canvas": info["canvas"], "pxPerUnit": info["pxPerUnit"], "originPx": info["originPx"],
                                                   "from": "run", "to": "run", "road": [round(PACE[age] / S.PX[age], 2)] * len(row), "source": names_}, indent=1) + "\n", encoding="utf-8")
    print(folder.name, len(row), "drawings", flush=True)
