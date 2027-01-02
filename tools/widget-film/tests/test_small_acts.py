#!/usr/bin/env python3
"""Tests for the small acts made from the drawings (tools/widget-film/small_acts.py) and the older man's answers (old_answers.py): an act
begins and ends on the very pictures its neighbours show, from the collar down he is the picture that was there, the head turns with ease and
never jumps, in the walk the acts last whole rounds over the walk's own road, his face lives while he looks at us, and acts.json and the packs
are what the script makes. Needs numpy and Pillow (the environment of tools/widget-bake/bake.sh).

    python -I -B tools/widget-film/tests/test_small_acts.py
    python -I -B tools/widget-film/small_acts.py --check          # every pack made again and compared, bit for bit (minutes)
"""
from __future__ import annotations

import itertools
import json
import sys
import unittest
from pathlib import Path

import numpy as np
from PIL import Image

HERE = Path(__file__).resolve().parent
sys.path.insert(0, str(HERE.parent))
import small_acts as sa  # noqa: E402
import blink  # noqa: E402
import cane  # noqa: E402
import hands  # noqa: E402
import knee  # noqa: E402
import mends  # noqa: E402
import nape  # noqa: E402
import mouths  # noqa: E402
import on_his_cane  # noqa: E402
import run_arms  # noqa: E402
import run_colours  # noqa: E402
import old_answers  # noqa: E402  (its tools need OpenCV; its tables do not)
import clip_bake  # noqa: E402  (tools/widget-bake, which small_acts puts on the path)
import life  # noqa: E402


def in_place(pack: Path, i: int, build: dict, origin: tuple[float, float], shape: tuple[int, int]) -> np.ndarray:
    """Picture i of a pack laid where the picture it was made from lies, its ground point on `origin`."""
    picture = Image.open(pack / f"frame-{i:03d}.webp").convert("RGBA")
    x, y = (origin[axis] - build["originPx"][axis] for axis in (0, 1))
    assert abs(x - round(x)) < 0.02 and abs(y - round(y)) < 0.02, "between two pixels"
    whole = Image.new("RGBA", (shape[1], shape[0]))
    whole.paste(picture, (round(x), round(y)))
    out = np.asarray(whole).copy()
    out[out[..., 3] == 0] = 0
    return out


class SmallActs(unittest.TestCase):

    def packs(self, check):
        """Calls `check` with each act, its folder and its build.json."""
        for act in sa.ACTS:
            folder = sa.PACKS / act.pack
            with self.subTest(act.pack):
                check(act, folder, json.loads((folder / "build.json").read_text(encoding="utf-8")))

    def test_the_packs_are_like_the_others(self):
        def check(act, folder, build):
            each = len(set(build["take"]))
            pictures = sorted(path.name for path in folder.glob("frame-*.webp"))
            self.assertEqual(pictures, [f"frame-{i:03d}.webp" for i in range(each)])
            self.assertEqual(sorted(set(build["take"])), list(range(each)))
            self.assertEqual((build["frames"], build["fps"], build["pxPerUnit"]), (act.frames + 1, life.FPS, life.PACK_PX_PER_UNIT))
            self.assertEqual((len(build["take"]), len(build["footTravelPxPerFrame"])), (act.frames + 1, act.frames))
            for name in pictures:
                with Image.open(folder / name) as picture:
                    self.assertEqual(list(picture.size), build["canvas"])
            self.assertEqual([life.LETTERS.get(build[key], build[key]) for key in ("from", "to")], [act.begins, act.ends])
        self.packs(check)

    def test_an_act_begins_and_ends_on_its_neighbours_pictures(self):
        def check(act, folder, build):
            shown = {k: act.shows(k) for k in range(act.frames + 1) if not act.up[k] and act.lid(k) == "open"}
            neighbours = {k: (name, i) for k, (name, i) in shown.items() if name not in ("run", "jog")}
            neighbours |= {0: (act.begins, 0), act.frames: (act.ends, act.frames if act.on == "walk" else 0)}
            for i, k in {build["take"][k]: k for k in neighbours}.items():
                where = sa.posture(act.age, neighbours[k][0])
                own = where.own(neighbours[k][1])
                shown = in_place(folder, i, build, where.origin, own.shape[:2])
                self.assertTrue(np.array_equal(shown, own), f"picture {i} is not the neighbour's own")
        self.packs(check)

    def ready(self, clips, check):
        """Calls `check` with each of the clips whose pack another tool makes, its folder and its build.json."""
        for clip in clips:
            folder = sa.PACKS / clip.pack
            with self.subTest(clip.pack):
                check(clip, folder, json.loads((folder / "build.json").read_text(encoding="utf-8")))

    def test_an_answer_begins_and_ends_on_its_neighbours_pictures(self):
        def check(answer, folder, build):
            pictures = sorted(path.name for path in folder.glob("frame-*.webp"))
            self.assertEqual(pictures, [f"frame-{i:03d}.webp" for i in range(len(set(build["take"])))])
            self.assertEqual((len(build["take"]), len(build["footTravelPxPerFrame"])), (build["frames"], build["frames"] - 1))
            for key, i in (("from", build["take"][0]), ("to", build["take"][-1])):
                on = life.LETTERS.get(build[key], build[key])
                where = sa.posture(answer.age, on)
                own = where.own(build.get("first", 0) if on == "walk" else 0)
                self.assertTrue(np.array_equal(in_place(folder, i, build, where.origin, own.shape[:2]), own), f"picture {i} is not the neighbour's own")
            if build["from"] == build["to"] == "W":
                walk = sa.table().clips[f"{answer.age}.walk"]
                self.assertEqual((build["frames"] - 1) % walk.frames, 0, "whole rounds")
                road = np.roll(walk.road * ((build["frames"] - 1) // walk.frames), -build.get("first", 0))
                self.assertTrue(np.allclose([px / life.PACK_PX_PER_UNIT for px in build["footTravelPxPerFrame"]], road, atol=0.06), "the walk's own road")
        self.ready(sa.ANSWERS + sa.MENDED, check)

    def test_the_face_of_an_answer_lives(self):
        """Where the older man looks at us no picture of his face stands longer than half a second, and he smiles no wider than in the wave."""
        def check(answer, folder, build):
            still = longest = 1
            heads = [(time, build["nodDeg"].get(str(k), 0)) for k, time in enumerate(build["headTimes"])]
            for before, now in zip(heads, heads[1:]):
                still = still + 1 if now == before and now[0] in old_answers.LOOKS else 1
                longest = max(longest, still)
            self.assertLessEqual(longest, 5)
            self.assertLessEqual({time for time, _ in heads if time in old_answers.LOOKS or not isinstance(time, (int, float))}, set(old_answers.LOOKS))
            looks = [k for k, (time, _) in enumerate(heads) if time in old_answers.LOOKS]
            self.assertTrue(heads[looks[0] - 1][0] in old_answers.LIDS_DOWN and heads[looks[-1] + 1][0] in old_answers.LIDS_DOWN, "he turns with his lids down")
            if build["from"] != "W":
                back = next(k for k in range(looks[-1] + 1, len(heads)) if heads[k][0] >= max(old_answers.LIDS_DOWN))
                where = sa.posture(answer.age, life.LETTERS.get(build["from"], build["from"]))
                own = where.own(0)
                other = (in_place(folder, build["take"][back], build, where.origin, own.shape[:2]) != own).any(axis=2)
                below = int(np.flatnonzero((own[..., 3] > 128).any(axis=1))[0]) + 150
                self.assertTrue(other[below:].any(), "his head is back on the road before his hand is down")
        self.ready(sa.ANSWERS, check)

    def test_a_mend_changes_what_it_mends_and_nothing_else(self):
        #: Where he nods off: his scarf and the coat's lines, his chin and his nape; where he sits down: his eye; where he gets up: what is above his
        #: hand, and his brow and nose (x0, y0, x1, y1).
        places = {"drawn-actions/child-nod-off-mended": (0, 198, 364, 296), "drawn-actions/old-nod-off-mended": (74, 90, 186, 224),
                  "drawn-ages/trans-middle-sit-mended": (274, 66, 297, 86), "drawn-ages/trans-old-rise-mended": (246, 0, 439, 444),
                  f"{mends.STOPS}-mended": (190, 220, 270, 270), f"{hands.STRETCHES}-mended": (236, 68, 278, 102),
                  f"{mends.SEAT_WAVE}-mended": (115, 76, 240, 155)}
        for name, tenths in blink.OPEN.items():
            left, down = sa.ground(f"drawn-actions/{name}")["originPx"]
            x, y = zip(*itertools.chain(*tenths.values()))
            places.setdefault(f"drawn-actions/{name}-mended", tuple(round(v) for v in (left + min(x) - 9, down + min(y) - 13, left + max(x) + 9, down + max(y) + 13)))
        for name, made in mends.MENDED.items():
            source = sa.BAKE / name.removesuffix("-mended")
            files = made()
            build = json.loads(files["build.json"])
            with self.subTest(name):
                self.assertEqual({path.name for path in (sa.BAKE / name).iterdir()}, set(files))
                for file, data in files.items():
                    self.assertEqual((sa.BAKE / name / file).read_bytes(), data, file)
                    if not file.startswith("frame-"):
                        continue
                    if not life.frame_file(source, int(Path(file).stem[6:])):
                        continue                                                    # a picture on top of the pack's own
                    if int(Path(file).stem[6:]) not in build["mended"]:
                        self.assertEqual(data, (source / file).read_bytes(), file)
                        continue
                    was, now = (np.asarray(Image.open(life.frame_file(folder, int(Path(file).stem[6:]))).convert("RGBA")).astype(int)
                                for folder in (source, sa.BAKE / name))
                    if name in places:
                        left, top, right, bottom = places[name]
                    else:
                        left, top, right, bottom = Image.fromarray(was[..., 3] - now[..., 3] > 100).getbbox()
                        self.assertLessEqual((right - left) * (bottom - top), 3500, "the place that is mended")
                    away = np.abs(was * (was[..., 3:] > 0) - now * (now[..., 3:] > 0))
                    away[max(top - 4, 0):bottom + 4, max(left - 4, 0):right + 4] = 0
                    self.assertLessEqual(int(away[..., 3].max()), 60, "his outline elsewhere")

    def test_no_blotch_lies_on_his_knee_as_he_gets_up(self):
        """From the foot drawn in till he half stands the cloth in the hollow of his knee is nearly as light as the cloth round it (it was darker by 14 to 20 of 255);
        his outline is the one that was drawn, and beside the hollow and its folds nothing is new."""
        source = sa.BAKE / mends.RISES
        left, down = json.loads((source / "build.json").read_text())["originPx"]
        for k, at in knee.KNEE.items():
            with self.subTest(k):
                was, now = (np.asarray(Image.open(life.frame_file(folder, k)).convert("RGBA")).astype(int) for folder in (source, sa.BAKE / f"{mends.RISES}-mended"))
                y, x = np.indices(was.shape[:2])
                x, y = x - left, y - down
                away = np.hypot((x - at.x) / at.wide, (y - at.y) / at.high)
                cloth = (now[..., 3] == 255) & (now[..., 0] > 95) & (now[..., 0] < 160)
                hollow, round_it = (now[..., 0][cloth & (away > low) & (away < high)] for low, high in ((0, 0.8), (1.3, 1.7)))
                self.assertGreater(np.median(hollow) - np.median(round_it), -8 if at.gone == 1 else -12, "a dark patch")
                if k in cane.HELD:
                    continue
                self.assertTrue((was[..., 3] == now[..., 3]).all(), "his outline")
                points = np.array([(at.x + i * at.wide, at.y + j * at.high) for i, j in ((-1, -1), (1, 1))] + [point for fold in at.folds for point in fold])
                (x0, y0), (x1, y1) = points.min(axis=0) - 6, points.max(axis=0) + 6
                self.assertFalse(((was != now).any(axis=2) & (was[..., 3] > 0) & ((x < x0) | (x > x1) | (y < y0) | (y > y1))).any(), "beside the hollow")

    def test_nothing_yellow_stands_before_his_brow_while_his_hands_are_behind_his_head(self):
        source, mended = sa.BAKE / hands.STRETCHES, sa.BAKE / f"{hands.STRETCHES}-mended"
        for k in mends.HANDS_BEHIND:
            with self.subTest(k):
                was, now = (np.asarray(Image.open(life.frame_file(folder, k)).convert("RGBA")).astype(int) for folder in (source, mended))
                place = np.s_[68:102, 236:278]
                yellow = [int(((p[..., 0] > 200) & (p[..., 1] > 150) & (p[..., 2] < 110) & (p[..., 3] > 128))[place].sum()) for p in (was, now)]
                self.assertTrue(yellow[0] > 150 and yellow[1] == 0, yellow)
                other = (was * (was[..., 3:] > 0) != now * (now[..., 3:] > 0)).any(axis=2)
                other[place] = False
                self.assertFalse(other.any(), "beside it")
                self.assertTrue(((now[..., 3] <= was[..., 3]) | (now[..., 3] == 0)).all(), "nothing is added")

    def test_his_nape_is_round_and_his_collar_red_as_he_waves_seated(self):
        """Where he looks ahead the edge of his hair runs to the scarf without a corner (it stood upright for 15 to 20 rows and then went in at once), and the collar has
        the still's red (it was duller by 22 of 255)."""
        source, mended = sa.BAKE / mends.SEAT_WAVE, sa.BAKE / f"{mends.SEAT_WAVE}-mended"
        left, down = json.loads((source / "build.json").read_text())["originPx"]
        read = lambda folder, k: np.asarray(Image.open(life.frame_file(folder, k)).convert("RGBA")).astype(int)
        red = lambda p: float(np.mean([p[down + y, left - 70:left - 45, 0].mean() for y in range(-376, -356)]))
        for k in nape.NAPE:
            with self.subTest(k):
                was, now = read(source, k), read(mended, k)
                edges = [[int((p[down + y, :left - 40, 3] > 127).argmax()) for y in range(-420, -388)] for p in (was, now)]
                steps = np.diff(edges[1])
                self.assertTrue(steps.min() >= 0 and steps.max() <= 2, f"the edge goes in little by little: {edges[1]}")
                upright = [max(edge.count(x) for x in edge) for edge in edges]
                self.assertTrue(upright[1] <= min(upright[0] - 5, 11), f"no straight column: {upright}")
                self.assertLess(abs(red(now) - red(read(source, 0))), 4, "the collar's red")
                self.assertTrue((was[:down - 430] == now[:down - 430]).all(), "his face and the top of his head")

    def test_they_blink_once_as_they_laugh_at_us(self):
        """In each of the six waves the eyes are shut for two tenths, one after the other, between 1.3 and 1.6 s. No iris is left, a line is there instead, no end of an
        open lash stands beside it, and nothing but the eyes is new."""
        for name, tenths in blink.OPEN.items():
            first, second = sorted(tenths)
            self.assertTrue(13 <= first and second == first + 1 <= 15, tenths)
            source = sa.BAKE / "drawn-actions" / name
            left, down = sa.ground(f"drawn-actions/{name}")["originPx"]
            for k, eyes in tenths.items():
                with self.subTest(f"{name}, {k}"):
                    was, now = (np.asarray(Image.open(life.frame_file(folder, k)).convert("RGBA")).astype(int)
                                for folder in (source, source.with_name(f"{name}-mended")))
                    y, x = np.indices(was.shape[:2])
                    away = np.ones(x.shape, bool)
                    for ex, ey in eyes:
                        here = np.hypot((x - left - ex) / 15, (y - down - ey) / 15) < 1
                        away &= ~here
                        dark = [int((p[..., 0] < 75)[np.hypot(x - left - ex, y - down - ey) < 5].sum()) for p in (was, now)]
                        self.assertTrue(dark[0] > 40 and dark[1] < 25, f"the iris: {dark}")
                        lines = (now[..., 0] < 130) & here & (np.abs(y - down - ey - 3) < 8)
                        self.assertGreater(int(lines.sum()), 12, "the line of the lid")
                        kept = (now[..., 0] < 130) & (was == now).all(axis=2) & (np.hypot(x - left - ex, y - down - ey) < 11)
                        self.assertEqual(int(kept.sum()), 0, "ink of the open eye")
                    self.assertTrue((was == now)[away].all(), "beside his eyes")
                    self.assertTrue((was[..., 3] == now[..., 3]).all(), "his outline")

    def test_the_childs_smile_grows_and_goes(self):
        """In his stop and his setting-off nothing but the line of his mouth is new, and it is there, as large as it should be, till he blinks and from his first
        step on. After a joy he smiles on for a second at the most, as he is at rest but for his eyes and his mouth, and it goes while he blinks."""
        def ink(picture, other):
            rows, columns = np.nonzero((picture != other).any(axis=2))
            dark = (picture[rows, columns, :3].astype(int).sum(axis=1) < 200) & (picture[rows, columns, 3] > 250)
            return int(columns.max() - columns.min()), int(rows.max() - rows.min()), int(dark.sum())
        large = {1: (7, 11, 2, 6), 2: (11, 15, 3, 7), 3: (14, 18, 5, 9)}                   # the line's width and height in px
        for k, (much, *_) in mends.SMILES.items():
            with self.subTest(k):
                was, now = (np.asarray(Image.open(life.frame_file(sa.BAKE / folder, k)).convert("RGBA")) for folder in (mends.STOPS, f"{mends.STOPS}-mended"))
                wide, high, dark = ink(now * (now[..., 3:] > 0), was * (was[..., 3:] > 0))
                self.assertTrue(large[much][0] <= wide <= large[much][1] and large[much][2] <= high <= large[much][3], (wide, high))
                self.assertGreater(dark, (0, 5, 15, 25)[much])
        self.assertEqual([much for much, *_ in mends.SMILES.values()], [3] * 8 + [2, 1] + [1, 2] + [3] * 13)
        for clip in sa.TAKEN:
            if clip.pack not in mends.JOYS:
                continue
            with self.subTest(clip.pack):
                last = clip.take[-1]
                held = clip.take.count(last + 1)
                self.assertEqual(clip.take, (*range(last), *[last + 1] * held, last + 2, last + 3, last))
                self.assertLessEqual(held, 10)
                pictures = [np.asarray(Image.open(sa.drawn(life.Picture(f"{life.ACTIONS}/{clip.pack}", k))).convert("RGBA")) for k in range(last, last + 4)]
                rest, build = pictures[0] * (pictures[0][..., 3:] > 0), sa.ground(f"{life.ACTIONS}/{clip.pack}")
                head = mouths.turned([(41 - mouths.NECK[0], -500 - mouths.NECK[1])], *((mends.SEATED[0], np.add(mouths.NECK, mends.SEATED[1:])) if clip.ends == "seat" else
                                                                                       (0, mouths.NECK)))[0] + np.array(build["originPx"])
                for picture, most in zip(pictures[1:], (12, 45, 45)):                        # his eye is 40 px above his mouth
                    rows, columns = np.nonzero((picture != rest).any(axis=2))
                    self.assertTrue(head[1] - most <= rows.min() and rows.max() <= head[1] + 8 and head[0] - 40 <= columns.min() and columns.max() <= head[0] + 14)

    def test_his_cane_has_one_length_while_he_gets_up(self):
        """From its foot to what is farthest from it, above his knees and before his face: as long as on the ground, and at the end of it his hand."""
        pack = sa.BAKE / mends.RISES
        x, y = (round(v) for v in json.loads((pack / "build.json").read_text(encoding="utf-8"))["originPx"])
        for k, foot in {48: (-9, -56), 54: (10, -42), 57: (33, -19), 60: (63, -31), 63: (92, -53), 66: (96, -54), 69: (101, -43),
                        72: (103, -27), 78: (104, -1), 84: (105, 0), 87: (105, 0), 90: (106, 0), 93: (107, 0)}.items():
            with self.subTest(k):
                mended = life.frame_file(pack.with_name(pack.name + "-mended"), k)
                self.assertEqual(mended is not None, 54 <= k <= 93)
                solid = np.asarray(Image.open(mended or life.frame_file(pack, k)).convert("RGBA"))[..., 3] > 128
                face = 84 if k > 90 else 66
                rows, columns = np.nonzero(solid[:y - 130, x + face:])
                long = float(np.hypot(columns + face - foot[0], rows - y - foot[1]).max())
                self.assertTrue(262 <= long <= 308, f"{long:.0f} px")

    def test_where_the_child_nods_off_he_is_whole(self):
        """No step in the back of his sleeve where the clip's shoulders meet the still body, and the tip of his scarf comes to a point."""
        for k in mends.NODS:
            with self.subTest(k):
                picture = np.asarray(Image.open(sa.PACKS / "child-nod-off-mended" / f"frame-{k:03d}.webp").convert("RGBA"))
                solid = picture[..., 3] > 128
                sleeve = [int(np.flatnonzero(solid[row, 112:])[0]) for row in range(218, 320)]
                self.assertLessEqual(max(abs(a - b) for a, b in zip(sleeve, sleeve[1:])), 1)
                tail = [px for px in (int(solid[row, :112].sum()) for row in range(200, 260)) if px]
                self.assertLessEqual(tail[-1], 4)

    def test_he_sleeps_as_in_life_json_the_grown_up_with_a_drawn_lid(self):
        for age in life.AGES:
            with self.subTest(age):
                asleep, there = sa.posture(age, "sleep"), sa.table().clips[f"{age}.sleep"].pictures[0]
                differs = (asleep.own(0) != sa.read(life.frame_file(sa.BAKE / there.pack, there.frame))).any(axis=2)
                if age != "middle":
                    self.assertFalse(differs.any())
                    continue
                left, top, right, bottom = Image.fromarray(differs).getbbox()
                x0, y0, x1, y1 = (v + sa.ROOM for v in asleep.at["eye"])
                self.assertTrue(x0 - 4 <= left and right <= x1 + 5 and y0 - 4 <= top and bottom <= y1 + 5, "the eye alone")

    def test_the_child_runs_as_he_is_drawn_and_joins_the_walk(self):
        act, run, walk = sa.DASH, sa.posture("child", "run"), sa.posture("child", "walk")
        x, y = (float(v) for v in sa.ground(run.source)["originPx"])
        for k in sorted({i for name, i in act.steps if name == "run"}):
            with self.subTest(k):
                drawn, own = np.asarray(Image.open(run.files[k]).convert("RGBA")), run.own(k)
                top, left = round(walk.origin[1] - y), round(walk.origin[0] - x) + sa.RUN_AHEAD
                laid = own[top:top + drawn.shape[0], left:left + drawn.shape[1]]
                head = np.s_[:round(y) - 500]
                if k in run_arms.POSES:     # at the joins arms, coat and scarf are between walk and run; below the hem he is the run's own
                    legs = np.s_[round(y) - 205:]
                    for part in (head, legs):
                        self.assertTrue(np.array_equal(laid[part][..., 3], drawn[part][..., 3]), "his outline")
                    plain = run.running(k)[top:top + drawn.shape[0], left:left + drawn.shape[1]][legs]
                    self.assertTrue(np.array_equal(laid[legs][plain[..., 3] > 0], plain[plain[..., 3] > 0]), "his legs")
                else:
                    self.assertTrue(np.array_equal(laid[..., 3], drawn[..., 3]), "his outline")
                solid = drawn[head][..., 3] > 0
                self.assertTrue(np.array_equal(laid[head][solid], drawn[head][solid]), "his face and his hair")

        def sole(name, k):
            """The back and the front edge of the shoe that is planted, from his place."""
            row = sa.posture("child", name).own(k)[round(walk.origin[1]) - 6, :, 3]
            inked = np.flatnonzero(row > 128)
            return np.array([inked.min(), inked.max()]) - walk.origin[0]
        back = (sole("run", 16) - sole("walk", 0)) * clip_bake.PX_PER_UNIT / life.PACK_PX_PER_UNIT
        self.assertLessEqual(float(np.abs(back - act.ground[-1]).max()), 2, "the shoe planted as the run ends stays where it is")
        self.assertEqual((len(act.ground), sum(act.ground) % (act.ground[0] * 10)), (act.frames, 0), "whole rounds of the walk's road")

    def test_between_walk_and_run_nothing_jumps(self):
        """As the film lays the pictures, from the shoulders to the hem no step into the run or out of it changes more of his outline than the
        largest of the run's own steps does, give or take a twentieth."""
        def torso(name, k, drawn=False):
            where = sa.posture("child", name)
            own = where.running(k) if drawn and name == "run" else where.own(k)
            beside = round(sa.RUN_BESIDE[k] * life.PACK_PX_PER_UNIT / clip_bake.PX_PER_UNIT) if name == "run" else 0
            return np.roll(own[170:420, :, 3].astype(float) / 255, beside, axis=1)

        def change(before, after, drawn=False):
            return float(np.abs(torso(*after, drawn) - torso(*before, drawn)).sum())
        steps = list(zip(sa.DASH.steps, sa.DASH.steps[1:]))
        most = max(change(*step, drawn=True) for step in steps if step[0][0] == step[1][0] == "run")
        for step in steps:
            with self.subTest(step):
                self.assertLessEqual(change(*step), 1.05 * most)

    def test_the_grown_up_runs_with_the_ground_under_him(self):
        """As the film lays the pictures: the toe that is planted goes back with the ground, his head goes over it faster and slower without a jerk, no
        step into the run or out of it changes much more of his outline than the run's own do, and nothing hangs loose."""
        act, large = sa.JOG, clip_bake.PX_PER_UNIT / life.PACK_PX_PER_UNIT
        # So far beside his place each picture of the walk lies in the film, and so long is a round of its road there (footing.json; px of the widget).
        walks, around = (-1, -1, 1, 4, 1, 1, 3, 4, 3, -1), 214
        self.assertEqual((len(act.ground), sum(act.ground) % around), (act.frames, 0), "whole rounds of the walk's road")
        wide = sa.posture("middle", "jog")

        def laid(k):
            """Where he is in picture k of the act, and how far beside his place."""
            name, i = act.steps[k]
            where = sa.posture("middle", name)
            right, down = (round(wide.origin[axis] - where.origin[axis]) for axis in (0, 1))
            solid = np.zeros(wide.own(0).shape[:2], np.uint8)
            own = where.own(i)[..., 3]
            solid[down:down + own.shape[0], right:right + own.shape[1]] = own
            return solid, walks[i] if name == "walk" else 0

        def toe(k, left, right):
            solid, beside = laid(k)
            feet = np.flatnonzero(solid[round(wide.origin[1]) - 30:].max(axis=0) >= 128) - wide.origin[0]
            return feet[(feet >= left) & (feet <= right)].max() * large + beside

        def head(k):
            solid, beside = laid(k)
            top = np.flatnonzero((solid > 128).any(axis=1))[0]
            row = np.flatnonzero(solid[top + 43] > 128)
            return ((row[0] + row[-1]) / 2 - wide.origin[0]) * large + beside
        ahead, under, behind = (0, 140), (-75, 40), (-155, -50)
        for k, one, other in ((6, ahead, under), (7, under, behind), (11, ahead, under), (12, under, behind), (16, ahead, under), (17, under, behind),
                              (27, under, behind)):
            self.assertLessEqual(abs(toe(k + 1, *other) - toe(k, *one) + act.ground[k]), 1.5, f"the planted shoe after picture {k}")
        heads = [head(k) for k in range(act.frames + 1)]
        pace = [ground + after - before for ground, before, after in zip(act.ground, heads, heads[1:])]
        self.assertTrue(all(19 <= one <= 24 for one in pace[:6]) and all(36 <= one <= 43 for one in pace[6:29]) and 24 <= pace[29] <= 36, str(pace))

        def trunk(k):
            solid, beside = laid(k)
            return np.roll(solid[round(wide.origin[1]) - 560:round(wide.origin[1]) - 150].astype(float) / 255, round(beside / large), axis=1)
        steps = [float(np.abs(trunk(k + 1) - trunk(k)).sum()) for k in range(act.frames)]
        self.assertLessEqual(max(steps[6:10] + steps[26:]), 1.15 * max(steps[10:26]))
        for k in range(len(wide)):
            self.assertEqual(len(run_colours.pieces(wide.own(k)[..., 3] >= 100)), 1, f"picture {k}")

    def test_from_the_collar_down_he_is_the_picture_that_was_there(self):
        for act in sa.ACTS:
            where = sa.posture(act.age, act.on)
            most = max(range(act.frames + 1), key=lambda k: abs(act.up[k]))
            with self.subTest(act.pack):
                own, picture = where.own(most), where.picture(most, act.up[most], act.lid(most))
                below = np.arange(own.shape[0])[:, None] > where.parts(most % len(where))[2][None] + 2
                # A chin that goes down shows in front of the collar and beside it, never on it.
                on_him = below & (own[..., 3] == 255)
                self.assertTrue(np.array_equal(picture[on_him], own[on_him]))
                low = np.zeros_like(below)
                low[int(where.at["collar"][-1][1]) + sa.ROOM + 40:] = True
                self.assertTrue(np.array_equal(picture[low], own[low]))

    def test_nothing_stands_beside_him(self):
        def near(solid, px):
            for _ in range(px):
                solid = solid | np.roll(solid, 1, 0) | np.roll(solid, -1, 0) | np.roll(solid, 1, 1) | np.roll(solid, -1, 1)
            return solid
        for act in sa.ACTS:
            where = sa.posture(act.age, act.on)
            with self.subTest(act.pack):
                for k in {min(range(act.frames + 1), key=lambda k: act.up[k]), max(range(act.frames + 1), key=lambda k: act.up[k])}:
                    own, picture = where.own(k), where.picture(k, act.up[k], act.lid(k))
                    pivot = np.array(where.at["pivot"]) + where.moved(k % len(where), "box") + sa.ROOM
                    his = (own[..., 3] > 100) | (sa.turned(sa.premultiplied(own), act.up[k], tuple(pivot))[..., 3] > 0.4)
                    self.assertFalse(((picture[..., 3] > 60) & ~near(his, 4)).any(), f"picture {k}: something that is neither his body nor his head")

    def test_at_rest_nothing_but_the_head_moves(self):
        def check(act, folder, build):
            if act.on == "walk" or act.steps:
                return
            where = sa.posture(act.age, act.on)
            own, low = where.own(0), int(where.at["collar"][-1][1]) + sa.ROOM + 40
            for i in range(len(set(build["take"]))):
                shown = in_place(folder, i, build, where.origin, own.shape[:2])
                self.assertTrue(np.array_equal(shown[low:], own[low:]), f"picture {i}")
        self.packs(check)

    def test_bent_to_his_knee_he_stands_where_he_stood(self):
        """His hand goes to his knee and back: his shoes stay where they are, he goes down and comes to rest with ease, straightens up by the same
        way, and is bent for a second and a half to two; only with his head down, which the film does not show, for longer."""
        for pack, least, most in (("child-knees-rest", 20, 30), ("child-knees-rest-up", 15, 18), ("middle-knees-rest", 15, 18)):
            with self.subTest(pack):
                folder = sa.PACKS / pack
                build = json.loads((folder / "build.json").read_text(encoding="utf-8"))
                take, top, shoes = build["take"], [], []
                for i in range(max(take) + 1):
                    solid = np.asarray(Image.open(folder / f"frame-{i:03d}.webp").convert("RGBA"))[..., 3] > 128
                    sole = np.flatnonzero(solid[round(build["originPx"][1]) - 26:].any(axis=0))
                    top.append(int(np.flatnonzero(solid.any(axis=1))[0]))
                    shoes.append((int(sole[0]), int(sole[-1])))
                self.assertLessEqual(int(np.ptp(np.array(shoes), axis=0).max()), 3, "his shoes")
                lowest = max(set(take), key=take.count)
                self.assertTrue(least <= sum(top[i] == top[lowest] for i in take) <= most)
                down = np.diff([top[i] for i in take[:take.index(lowest) + 1]])
                self.assertEqual([top[i] for i in take], [top[i] for i in take[::-1]])
                self.assertGreaterEqual(int(down[1:].min()), 1, "down all the way")
                self.assertLessEqual(int(np.abs(np.diff([0, *down, 0])).max()), 10, "no jerk")
                self.assertLessEqual(int(down[-1]), 4, "he settles")

    def test_out_of_breath_only_his_mouth_moves(self):
        """While he stands bent he breathes once: the mouth opens, and opens wider, for half a second; the rest of him stands still, but for a blink with the mouth
        shut, and never for longer than half a second. At the end he looks ahead."""
        mouths_ = {"child": (84, -439, 101, -419), "middle": (116, -485, 136, -465)}
        eyes = {"child": (30, -476, 96, -403), "middle": (122, -512, 150, -488)}           # the child's, with the cheek he has with his eyes shut
        for age, pack in (("child", "child-knees-rest-up"), ("middle", "middle-knees-rest")):
            with self.subTest(pack):
                folder = sa.PACKS / pack
                build = json.loads((folder / "build.json").read_text(encoding="utf-8"))
                take, pictures = build["take"], [np.asarray(Image.open(folder / f"frame-{i:03d}.webp").convert("RGBA")) for i in range(max(build["take"]) + 1)]
                held = max(set(take), key=take.count)
                little, wide, blink = held + 1, held + 2, held + 3
                breath = [little, wide, wide, wide, little]
                while_bent = take[take.index(held):len(take) - take[::-1].index(held)]
                self.assertEqual(set(while_bent), {held, little, wide, blink})
                self.assertEqual(while_bent[1:6], breath)
                runs = [(k, len(list(same))) for k, same in itertools.groupby(while_bent[6:])]
                self.assertEqual([k for k, _ in runs], [held, blink, held])
                self.assertTrue(runs[1][1] == 2 and 3 <= runs[0][1] <= 5 and 4 <= runs[2][1] <= 5, runs)
                dark = []
                for picture, (left, top, right, bottom) in ((little, mouths_[age]), (wide, mouths_[age]), (blink, eyes[age])):
                    rows, columns = np.nonzero((pictures[picture] != pictures[held]).any(axis=2))
                    x, y = columns - build["originPx"][0], rows - build["originPx"][1]
                    self.assertTrue(left < x.min() and x.max() < right and top < y.min() and y.max() < bottom, f"picture {picture}")
                    there = pictures[picture][rows, columns].astype(int)
                    dark.append(int(((there[:, 3] > 250) & (there[:, 0] < 170) & (there[:, 1] < 60)).sum()))
                self.assertTrue(20 <= dark[0] < dark[1] <= 120, dark)

    def test_a_hand_comes_to_his_waist_and_the_rest_of_him_stands_still(self):
        """The grown-up puts a hand to his waist: nothing but the near arm is another than where he stands (and his lids, for a moment), the elbow
        goes back and comes to rest with ease, lies there for less than a second, his eyes shut in the midst of it, and comes down quicker than up."""
        folder = sa.PACKS / "middle-waist"
        build, where = json.loads((folder / "build.json").read_text(encoding="utf-8")), sa.posture("middle", "stand")
        own, take = where.own(0), build["take"]
        held = max(take) - 1
        rests = [k for k, i in enumerate(take) if i >= held]
        down = take[rests[-1] + 1:]
        self.assertEqual(take[:held + 1] + rests, [*range(held + 1), *range(held, held + len(rests))], "every picture of the way up, and one rest")
        self.assertTrue(8 <= len(rests) <= 9 and 20 <= len(take) - 1 <= 22)
        self.assertEqual([i for i, _ in itertools.groupby(take[rests[0]:rests[-1] + 1])], [held, held + 1, held])
        self.assertTrue(down == sorted(down, reverse=True) and held - 3 <= down.index(0) + 1 < held, f"down by {down}")
        elbow = []
        for i in range(max(take) + 1):
            shown = in_place(folder, i, build, where.origin, own.shape[:2])
            other = (shown != own).any(axis=2)
            if i == held + 1:
                lids = (where.picture(0, 0.0, "shut") != own).any(axis=2)
                self.assertTrue(lids.any() and other[lids].all())
                other &= ~lids
            other[200:508, 26:172] = False
            self.assertFalse(other.any(), f"picture {i}: more than the arm is another")
            red, green, blue, cover = (shown[262:330, :, c].astype(int) for c in range(4))
            elbow.append(int(np.flatnonzero(((cover > 250) & (red > 200) & (green > 150) & (blue < 150)).any(axis=0))[0]))
        back = -np.diff(elbow[1:held + 1])                                   # in the first picture his back is farther back than the elbow
        self.assertGreaterEqual(int(back.min()), 1, "back all the way")
        self.assertLessEqual(int(np.abs(np.diff(back)).max()), 7, "no jerk")
        self.assertLessEqual(int(back[-1]), 4, "it comes to rest")

    def test_the_head_turns_with_ease(self):
        for act in sa.ACTS:
            if not any(act.up):
                continue
            with self.subTest(act.pack):
                turn = np.diff(act.up)
                self.assertLessEqual(float(np.abs(turn).max()), 5.0, "no jump")
                moving = [up for up in act.up if up]
                if act.on != "sleep":
                    self.assertGreaterEqual(abs(moving[0]), 1.5, "the first picture of the turn is one that is seen")
                    self.assertGreaterEqual(abs(moving[-1]), 1.5)
                self.assertLessEqual(float(np.abs(np.diff(turn)).max()), 5.0, "no jerk")

    def test_in_the_walk_an_act_lasts_whole_rounds(self):
        def check(act, _, build):
            if act.on != "walk":
                self.assertEqual(sum(build["footTravelPxPerFrame"]), 0)
                return
            walk = sa.table().clips[f"{act.age}.walk"]
            self.assertEqual(act.frames % walk.frames, 0)
            if act.ground:
                return
            road = [round(px / life.PACK_PX_PER_UNIT, 1) for px in build["footTravelPxPerFrame"]]
            self.assertTrue(np.allclose(road, walk.road * (act.frames // walk.frames), atol=0.06))
        self.packs(check)

    @staticmethod
    def middle(x, y):
        """Measures where the middle of what stands in some rows of a picture is, between two columns (px from his ground point, which is at x, y)."""
        def measure(picture, rows, left, right):
            cover = picture[y + rows[0]:y + rows[1], x + left:x + right, 3].sum(axis=0)
            return float((cover * np.arange(left, right)).sum() / cover.sum())
        return measure

    @staticmethod
    def vest(y):
        """Measures how wide the older man's vest is in a row."""
        def measure(picture, row):
            r, g, b, cover = (picture[y + row, :, c] for c in range(4))
            there = np.flatnonzero((cover > 250) & (r > 200) & (g > 140) & (b < 110))
            return int(there[-1] - there[0])
        return measure

    def test_the_older_man_leans_on_his_cane(self):
        """He goes forward and down over his hand with open eyes and comes to rest softly, his lids down for nine tenths of a second in which his shoulders rise and
        sink once. Then his eyes open while he leans on for four tenths, and only then he straightens up, as softly. His cane, its foot and his shoes stay where they
        are, his vest grows no wider, his knees give only a little."""
        folder = sa.PACKS / "old-cane-rest"
        build = json.loads((folder / "build.json").read_text(encoding="utf-8"))
        take, (x, y) = build["take"], (int(v) for v in build["originPx"])
        pictures = [np.asarray(Image.open(folder / f"frame-{i:03d}.webp").convert("RGBA")).astype(int) for i in range(max(take) + 1)]
        lids = ["open", *(on_his_cane.LEANING[k].lids for k in dict.fromkeys(on_his_cane.SHOWN))]
        self.assertEqual(set(on_his_cane.SHOWN), set(range(len(on_his_cane.LEANING))), "every picture that is made is shown")
        down = [k for k, i in enumerate(take) if lids[i] == "shut"]
        self.assertTrue(34 <= len(take) - 1 <= 36 and len(down) == 9 and down == list(range(down[0], down[-1] + 1)))
        self.assertEqual([name for name, _ in itertools.groupby(lids[i] for i in take)], ["open", "half", "shut", "half", "open"])
        self.assertLessEqual(max(len(list(same)) for _, same in itertools.groupby(take)), 4, "no picture stands")
        self.assertNotEqual(take[-2], 0, "the last picture shown is not yet the one in which he stands")
        self.assertTrue(all((pictures[take[k]][y - 335:] == pictures[take[down[0]]][y - 335:]).all() for k in down), "from his hand down nothing stirs while he rests")

        middle, vest = self.middle(x, y), self.vest(y)
        head, high = [], []
        for i in take:
            for rows, left, right in (((-250, -200), 92, 130), ((-40, 0), 92, 130), ((-12, 0), -50, 60)):
                self.assertLess(abs(middle(pictures[i], rows, left, right) - middle(pictures[0], rows, left, right)), 1.2, f"picture {i}: the cane, its foot, the shoe")
            self.assertLessEqual(max(vest(pictures[i], row) - vest(pictures[0], row) for row in range(-470, -400, 10)), 1, f"picture {i}: he swells")
            solid = pictures[i][..., 3] > 128
            self.assertEqual(int(np.flatnonzero(solid.any(axis=1))[-1]) - y, -1, "on the ground")
            self.assertLessEqual(int(np.flatnonzero(solid[y - 150, :x + 80])[-1]) - x, 37, "where he stands it is 23, where he begins to sit 49")
            high.append(int(np.flatnonzero(solid.sum(axis=1) > 12)[0]))
            head.append(int(np.flatnonzero(solid[high[-1] + 45])[0]))
        for way in (np.diff(head[:down[0] + 1]), -np.diff(head[down[-1]:])):
            self.assertTrue(way.min() >= 0 and way.max() <= 9 and np.abs(np.diff(way)).max() <= 5 and 50 <= way.sum() <= 65, way)
            self.assertTrue(way[0] <= 3 and way[-1] <= 5, way)
        breath = np.sign(np.diff([high[k] for k in down]))
        self.assertEqual([int(step) for step, _ in itertools.groupby(breath[breath != 0])], [-1, 1], "one breath: his shoulders rise and sink")
        rested = [head[down[-1]] - at_ for at_ in head[down[-1] + 1:]]
        self.assertTrue(max(rested[:5]) <= 4 and lids[take[down[-1] + 2]] == "open" and rested[6] > 8, "he leans on with open eyes, and only then comes up")

    def test_the_older_man_takes_a_deep_breath(self):
        """In for a second, back from the hips, his chin up and his lids down at the end; out for a second, over the cane, with open eyes; and up. One sees it at the size
        of the widget, nowhere he stands for more than three tenths, and nothing jerks. It is his posture: his vest grows no wider, his hand, the cane and his shoes stay."""
        folder = sa.PACKS / "old-deep-breath"
        build = json.loads((folder / "build.json").read_text(encoding="utf-8"))
        take, (x, y) = build["take"], (int(v) for v in build["originPx"])
        pictures = [np.asarray(Image.open(folder / f"frame-{i:03d}.webp").convert("RGBA")).astype(int) for i in range(max(take) + 1)]
        lids = ["open", *(breath.lids for breath in on_his_cane.BREATHS)]
        shut = [k for k, i in enumerate(take) if lids[i] == "shut"]
        self.assertEqual([name for name, _ in itertools.groupby(lids[i] for i in take)], ["open", "half", "shut", "half", "open"])
        self.assertTrue(len(take) - 1 == 30 and len(shut) == 5, (len(take), len(shut)))
        self.assertLessEqual(max(len(list(same)) for _, same in itertools.groupby(take)), 3, "no picture stands")
        middle, vest = self.middle(x, y), self.vest(y)
        nose, crown = [], []
        for i in take:
            for rows, left, right in (((-300, -270), 66, 130), ((-250, -200), 92, 130), ((-40, 0), 92, 130), ((-12, 0), -50, 60)):        # hand, cane, its foot, shoe
                self.assertLess(abs(middle(pictures[i], rows, left, right) - middle(pictures[0], rows, left, right)), 0.6, f"picture {i}: {rows}")
            self.assertLessEqual(max(vest(pictures[i], row) - vest(pictures[0], row) for row in range(-430, -345, 10)), 2, f"picture {i}: he swells")
            solid = pictures[i][..., 3] > 128
            self.assertEqual(int(np.flatnonzero(solid.any(axis=1))[-1]) - y, -1, "on the ground")
            crown.append(int(np.flatnonzero(solid.any(axis=1))[0]))
            nose.append(int(np.flatnonzero(solid[crown[-1]:crown[-1] + 130].any(axis=0))[-1]))
        there, high = (np.array(line) - line[0] for line in (nose, crown))
        back, over_ = int(there.argmin()), int(there.argmax())
        self.assertTrue(shut[0] <= back <= shut[-1] < over_, "his lids are down where he is farthest back")
        self.assertTrue(there[back] <= -26 and high[back] <= -9 and there[over_] >= 38 and high[over_] >= 10, (there, high))
        for way in (-np.diff(there[:back + 1]), np.diff(there[back:over_ + 1]), -np.diff(there[over_:])):
            self.assertTrue(way.min() >= 0 and way.max() <= 14 and np.abs(np.diff(way)).max() <= 8, way)
        self.assertTrue(abs(there[1]) <= 5 and abs(there[-2]) <= 4, "softly out of the picture he stands in, and into it")

    def test_the_table_is_the_scripts_and_its_rows_are_clips(self):
        text = sa.TABLE.read_text(encoding="utf-8")
        self.assertEqual(text, sa.acts_table())
        table = json.loads(text)
        self.assertEqual(table["fps"], life.FPS)
        whole = json.loads(life.LIFE.read_text(encoding="utf-8"))
        for name, row in table["clips"].items():
            with self.subTest(name):
                if name not in {f"{clip.age}.{clip.name}" for clip in sa.ANSWERS + sa.MENDED + sa.TAKEN}:     # they stand in for the ones there
                    self.assertNotIn(name, whole["clips"], "life.json has a clip of that name")
                # A rest of the film stands in for life.json's rest of its posture.
                self.assertEqual(life.check_row(name if row["kind"] == "act" else f"{row['age']}.{row['from']}", row, whole), [])
                self.assertEqual(name, f"{row['age']}.{row['name']}")
                for k in row["take"]:
                    self.assertIsNotNone(sa.drawn(life.Picture(row["pack"], k)))

    def test_a_pack_is_made_again_bit_for_bit(self):
        for age in life.AGES:
            act = min((act for act in sa.ACTS if act.age == age and any(act.up)), key=lambda act: act.frames)
            with self.subTest(act.pack):
                for name, data in sa.pack_of(act).items():
                    self.assertEqual((sa.PACKS / act.pack / name).read_bytes(), data, name)


if __name__ == "__main__":
    unittest.main()
