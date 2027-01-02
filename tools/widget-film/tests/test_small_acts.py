#!/usr/bin/env python3
"""Tests for the small acts made from the drawings (tools/widget-film/small_acts.py): an act begins and ends on the very pictures its
neighbours show, from the collar down he is the picture that was there, the head turns with ease and never jumps, in the walk the acts last
whole rounds over the walk's own road, and acts.json and the packs are what the script makes. Needs numpy and Pillow (the environment of
tools/widget-bake/bake.sh).

    python -I -B tools/widget-film/tests/test_small_acts.py
    python -I -B tools/widget-film/small_acts.py --check          # every pack made again and compared, bit for bit (minutes)
"""
from __future__ import annotations

import json
import sys
import unittest
from pathlib import Path

import numpy as np
from PIL import Image

HERE = Path(__file__).resolve().parent
sys.path.insert(0, str(HERE.parent))
import small_acts as sa  # noqa: E402
import life  # noqa: E402  (tools/widget-bake, which small_acts puts on the path)


def in_place(pack: Path, i: int, build: dict, origin: tuple[float, float], shape: tuple[int, int]) -> np.ndarray:
    """Picture i of a pack laid where the picture it was made from lies, its ground point on `origin`."""
    picture = Image.open(pack / f"frame-{i:03d}.webp").convert("RGBA")
    x, y = (origin[axis] - build["originPx"][axis] for axis in (0, 1))
    assert abs(x - round(x)) < 0.02 and abs(y - round(y)) < 0.02, "between two pixels"
    whole = Image.new("RGBA", (shape[1], shape[0]))
    whole.paste(picture, (round(x), round(y)))
    return np.asarray(whole)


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
            where = sa.posture(act.age, act.on)
            shown = {k: act.shows(k) for k in range(act.frames + 1) if not act.up[k] and act.lid(k) == "open"}
            neighbours = {k: sa.posture(act.age, name).own(i) for k, (name, i) in shown.items() if name != "run"}
            neighbours |= {0: sa.posture(act.age, act.begins).own(0), act.frames: sa.posture(act.age, act.ends).own(act.frames)}
            for i, k in {build["take"][k]: k for k in neighbours}.items():
                own = neighbours[k]
                shown = in_place(folder, i, build, where.origin, own.shape[:2])
                self.assertTrue(np.array_equal(shown, own), f"picture {i} is not the neighbour's own")
        self.packs(check)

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
                self.assertTrue(np.array_equal(laid[..., 3], drawn[..., 3]), "his outline")
                head = np.s_[:round(y) - 500]
                solid = drawn[head][..., 3] > 0
                self.assertTrue(np.array_equal(laid[head][solid], drawn[head][solid]), "his face and his hair")

        def sole(name, k):
            """The back and the front edge of the shoe that is planted, from his place."""
            row = sa.posture("child", name).own(k)[round(walk.origin[1]) - 6, :, 3]
            inked = np.flatnonzero(row > 128)
            return np.array([inked.min(), inked.max()]) - walk.origin[0]
        back = (sole("run", 16) - sole("walk", 0)) * sa.clip_bake.PX_PER_UNIT / life.PACK_PX_PER_UNIT
        self.assertLessEqual(float(np.abs(back - act.ground[-1]).max()), 2, "the shoe planted as the run ends stays where it is")
        self.assertEqual((len(act.ground), sum(act.ground) % (act.ground[0] * 10)), (act.frames, 0), "whole rounds of the walk's road")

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
            if act.on == "walk":
                return
            where = sa.posture(act.age, act.on)
            own, low = where.own(0), int(where.at["collar"][-1][1]) + sa.ROOM + 40
            for i in range(len(set(build["take"]))):
                shown = in_place(folder, i, build, where.origin, own.shape[:2])
                self.assertTrue(np.array_equal(shown[low:], own[low:]), f"picture {i}")
        self.packs(check)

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

    def test_the_table_is_the_scripts_and_its_rows_are_clips(self):
        text = sa.TABLE.read_text(encoding="utf-8")
        self.assertEqual(text, sa.acts_table())
        table = json.loads(text)
        self.assertEqual(table["fps"], life.FPS)
        whole = json.loads(life.LIFE.read_text(encoding="utf-8"))
        for name, row in table["clips"].items():
            with self.subTest(name):
                self.assertNotIn(name, whole["clips"], "life.json has a clip of that name")
                # A rest of the film stands in for life.json's rest of its posture.
                self.assertEqual(life.check_row(name if row["kind"] == "act" else f"{row['age']}.{row['from']}", row, whole), [])
                self.assertEqual(name, f"{row['age']}.{row['name']}")
                for k in row["take"]:
                    self.assertIsNotNone(life.frame_file(sa.BAKE / row["pack"], k))

    def test_a_pack_is_made_again_bit_for_bit(self):
        for age in life.AGES:
            act = min((act for act in sa.ACTS if act.age == age and any(act.up)), key=lambda act: act.frames)
            with self.subTest(act.pack):
                for name, data in sa.pack_of(act).items():
                    self.assertEqual((sa.PACKS / act.pack / name).read_bytes(), data, name)


if __name__ == "__main__":
    unittest.main()
