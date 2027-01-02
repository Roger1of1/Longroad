#!/usr/bin/env python3
"""What he does, how often and why: the list of his scenes (`ROTA`), and the rules every page of the score keeps.

    P=<bake.sh's python: Pillow, numpy>
    $P -I -B tools/widget-film/rules.py              # every page: what is in it beside what is wanted, and its faults (exit 1)

An act is understood when its cause stands just before it (three critics and a blind reader, 1 January 2027). So the unit is a scene: he runs a few
steps, stops and holds his knees; he has sat, gets up and stretches; the older man leans on his cane and sits down. A stop at which nothing happens looks
like the stutter Roger saw on the phone, and a look, a nod or a scratch out of nothing has no reason one can see: none of them is in any page. By
himself nobody turns to us; that is what a finger brings.
"""
from __future__ import annotations

import sys
from collections import Counter
from dataclasses import dataclass
from pathlib import Path

HERE = Path(__file__).resolve().parent
sys.path.insert(0, str(HERE))
import score  # noqa: E402

#: A few steps run in the walk: the child's dash, the grown-up's jog.
RUNS = ("dashWalk", "jogWalk")
#: How often in ten minutes each scene is wanted, by channel and age (the lead's list of 1 January 2027). A scene is its acts in their order: a run stands
#: in the walk, everything else at a stop, and after `sit` he sits a while and gets up again. A run with something behind it ends at a stop a round or
#: two later.
ROTA = {
    "walk": {
        "child": {"dashWalk": 12, "dashWalk kneesRestUp": 4, "sit stretch": 3, "sit": 1},
        "middle": {"jogWalk": 6, "jogWalk waist": 5, "sit stretch": 4, "sit": 1},
        "old": {"caneRest sit": 2, "sit caneRest": 2, "caneRest sit caneRest": 1, "sit": 1, "caneRest": 3},
    },
    "walkTired": {
        "child": {"yawn sit": 3, "sit": 3, "yawn": 2, "dashWalk kneesRestUp": 3},
        "middle": {"yawn sit": 3, "sit waist": 3, "waist": 3, "yawn": 2},
        "old": {"caneRest sit": 3, "sit": 2, "yawn sit": 2, "caneRest": 2},
    },
}
#: How long he sits, in tenths of a second.
SEATS = {"walk": {"child": (100, 180), "middle": (100, 180), "old": (120, 220)},
         "walkTired": {"child": (160, 280), "middle": (160, 280), "old": (180, 300)}}
#: So long he rests between two things on the spot: whoever stops does something at once.
QUICK = (3, 8)
#: Out of breath is who began to run no longer ago than so.
SOON = 150


@dataclass(frozen=True)
class Pace:
    """How much happens on a page on which he walks. `plain`: the longest plain walk, in which he neither runs nor stops; `again`: the same scene comes no
    sooner, and no run sooner than `run_again` after another, from beginning to beginning."""
    plain: int
    again: int
    run_again: int


#: The pages' own, and a livelier one, drafted only to be shown beside it (chapters.py, `pace.mp4`).
PAGES, LIVELIER = Pace(280, 900, 250), Pace(140, 450, 140)
#: The longest way from one stop to the next if he runs in it.
STRETCH = 600
#: The share of a page he is stopped for, from the stop's first tenth to the end of the setting-off.
STOPPED = {"child": 0.45, "middle": 0.45, "old": 0.55}
#: A beat: three times running as long from one scene to the next, to so many tenths.
BEAT = 10
#: Nor does he go to and fro between two things at more stops than so: sits, holds his knee, sits, holds his knee ...
TO_AND_FRO = 7
#: A rest in which an entry of the day may change (section 5 of the plan): this long at the least.
DOOR = 15
#: The pages on which he sits by the road (in the evening, after a workout, where his energy is not shown), and what he does there; so long he sits at the
#: most, and at the least, before the next thing. By day he gets up, stretches, or goes a few steps along the road, and sits down again. On the tired page,
#: which is the evening's too, his head sinks and comes up again, and now and then he gets up and yawns.
SEATED = {"seat": {"child": ("stretch", "walk"), "middle": ("stretch", "walk"), "old": ("walk",)},
          "seatTired": {age: ("nodOff", "yawn") for age in score.AGES}}
SITS = {"seat": (180, 300), "seatTired": (200, 400)}
#: On these pages he stands for a second and a half at least so often: there another person may come.
STANDS = 2400
#: Asleep: from one time his head comes up to the next, and by how much two of these times differ at the least.
STIRS, NO_RHYTHM = (600, 1200), 50
#: An answer to a finger, or a moment of the day: so many rounds of his walk or so long a rest before it, in which the system takes the entry up, and so
#: long a rest behind it, in which the day takes over. So many touches of a row, at least, have an answer of their own out of each posture; the last
#: one answers those that come after it, too. Before the next person comes nobody is there for a while, and then walks plainly for so long at the least.
LEAD, CALM = (3, 20), 30
NOBODY, COMES = 80, 80
TOUCHES = {"walk": 3, "stand": 3, "seat": 3, "sleep": 1}


@dataclass(frozen=True)
class Scene:
    """What he does and why it comes: its first tenth (the run's, or the stop's), how long it takes (to the end of the setting-off), the plain walk before
    it, and for how many tenths of it he is stopped."""
    at: int
    long: int
    does: str
    before: int
    stopped: int = 0


def to_and_fro(names: list[str]) -> bool:
    """Whether of the last stops each one is like the last but one, and not like the last, for longer than he may."""
    what = [next(act for act in name.split() if act not in RUNS) for name in names if name not in RUNS and name][-TO_AND_FRO - 1:]
    return len(what) > TO_AND_FRO and all(c == a != b for a, b, c in zip(what, what[1:], what[2:]))


def scenes(made: score.Film) -> list[Scene]:
    """The scenes of a page on which he walks, from the first setting-off on; the last ones may begin after the page's end."""
    begin = next(n for n, part in enumerate(made.parts) if part.name == "start")
    parts = [(part, part.at + (len(made) if n < begin else 0)) for n, part in enumerate(made.parts)]
    parts = [*parts[begin:], *parts[:begin], (made.parts[begin], made.parts[begin].at + len(made))]
    soon = 2 * len(score.library(made.age).clip("walk").shots)
    found: list[Scene] = []
    plain = before = 0                                                  # the walk since the last thing, and the one before the run that waits
    run, begun, does = None, None, []
    for part, at in parts:
        if part.name == "start":
            if begun is not None:
                first = run if run is not None and len(does) > 1 and does[0] in RUNS else begun
                found.append(Scene(first, at + part.long - first, " ".join(does), before, at + part.long - begun))
            plain, run, begun, does = 0, None, None, []
        elif part.name in RUNS:
            if run is not None:
                found.append(Scene(run, long, does[0], before))
            run, long, does, before, plain = at, part.long, [part.name], plain, 0
        elif part.name == "stop":
            begun = at
            if run is not None and plain > soon:                        # he ran long before: that was a scene of its own
                found.append(Scene(run, long, does[0], before))
                run, does = None, []
            if run is None:
                before = plain
        elif begun is None:
            plain += part.long
        elif part.kind == "act" and not score.small(part.name) or part.name == "sit":
            does.append(part.name)
    return found


def faults(made: score.Film, pace: Pace = PAGES) -> list[str]:
    """What in a film is against the rules, one sentence each."""
    who, whole, minutes = f"{made.age}.{made.channel}", len(made), score.MINUTES.get(made.channel)
    wrong = []
    if minutes and whole != minutes * 600:
        wrong.append(f"{who}: {whole} tenths, not {minutes} minutes")
    for tenth in range(whole):
        if tenth not in made.ends and (made.places[tenth] + made.speeds[tenth]) % score.library(made.age).foot.strip != made.places[(tenth + 1) % whole]:
            wrong.append(f"{who}: the ground jumps at {score.at(tenth)}")
    if made.stretches:
        return wrong + _apart(made, who)
    wrong += [f"{who}: he rests at {score.at(part.at)} with the ground at {part.place}" for part in made.parts if part.kind == "rest" and part.place]
    wrong += [f"{who}: {part.name} follows {other.name} at once ({score.at(part.at)})" for other, part in zip(made.parts, made.parts[1:])
              if part.kind == other.kind == "act" and not score.small(part.name) and not score.small(other.name)]
    if made.channel in ROTA:
        wrong += _walking(made, who, pace)
    if made.channel in SEATED:
        wrong += _seated(made, who)
    if made.channel == "sleep":
        wrong += _asleep(made, who)
    return wrong


def _walking(made: score.Film, who: str, pace: Pace) -> list[str]:
    """A page on which he walks: its scenes, one after the other and round the page's end."""
    wrong, found, whole = [], scenes(made), len(made)
    listed = ROTA[made.channel][made.age]
    for scene in found:
        if scene.does not in listed:
            wrong.append(f"{who}: {scene.does or 'a bare stop'} at {score.at(scene.at % whole)} is not on the list")
        if scene.before > pace.plain:
            wrong.append(f"{who}: {scene.before / 10:.1f} s of plain walk before {scene.does} at {score.at(scene.at % whole)}")
    round_ = [*found, *(Scene(one.at + whole, one.long, one.does, one.before, one.stopped) for one in found)]
    for n, one in enumerate(found):
        name = f"{one.does} at {score.at(one.at % whole)}"
        for other in round_[n + 1:n + 1 + len(found)]:
            apart = other.at - one.at
            if one.does == other.does and one.does not in RUNS and apart < pace.again:
                wrong.append(f"{who}: {name} and again after {apart / 10:.1f} s")
            if one.does.startswith(RUNS) and other.does.startswith(RUNS) and apart < pace.run_again:
                wrong.append(f"{who}: {name}, and {other.does} after {apart / 10:.1f} s")
        four = [scene.does for scene in round_[n:n + 4]]
        if len(found) > 4 and four[:2] == four[2:]:
            wrong.append(f"{who}: {' - '.join(four)} from {score.at(one.at % whole)} on")
        gaps = [b.at - a.at for a, b in zip(round_[n:n + 3], round_[n + 1:n + 4])]
        if max(gaps) - min(gaps) < BEAT:
            wrong.append(f"{who}: {', '.join(f'{gap / 10:.1f}' for gap in gaps)} s from scene to scene: a beat from {score.at(one.at % whole)} on")
    names = [scene.does for scene in round_]
    wrong += [f"{who}: {TO_AND_FRO} stops to and fro between two things, until {score.at(found[n].at % whole)}"
              for n in range(len(found)) if names[len(found) + n] not in RUNS and to_and_fro(names[n + 1:len(found) + n + 1])]
    sets_off = None
    for part in [*made.parts, *made.parts]:
        sets_off = part.at if part.name == "start" else sets_off
        if part.name == "stop" and sets_off is not None and (part.at - sets_off) % whole > STRETCH:
            wrong.append(f"{who}: {(part.at - sets_off) % whole / 10:.1f} s from one stop to the next ({score.at(sets_off)})")
    share = stopped(made)
    if share > STOPPED[made.age]:
        wrong.append(f"{who}: he is stopped for {share:.0%} of the page")
    least, most = SEATS[made.channel][made.age]
    wrong += [f"{who}: he sits for {long / 10:.1f} s at {score.at(at)}" for at, long in seats(made) if not least <= long <= most]
    wrong += [f"{who}: he stands for {part.long / 10:.1f} s at {score.at(part.at)}" for part in made.parts
              if part.kind == "rest" and part.name == "stand" and not QUICK[0] <= part.long <= QUICK[1]]
    return list(dict.fromkeys(wrong))


def things(made: score.Film) -> list[tuple[int, int, str]]:
    """What he does on a page on which he sits: from when, how long, and what. The walk is one of these things, from getting up to sitting down."""
    found, up = [], None
    for part in [*made.parts, *made.parts]:
        if part.name == "rise":
            up, does = part.at, []
        elif part.name == "sit" and up is not None:
            found.append((up, (part.at + part.long - up) % len(made), " ".join(does)))
            up = None
        elif up is not None:
            does += [part.name] * (part.kind == "act" and not score.small(part.name) or part.name == "walk" and part.kind == "walk" and "walk" not in does)
        elif part.kind == "act" and not score.small(part.name):
            found.append((part.at, part.long, part.name))
    return sorted(dict.fromkeys(found))


def _seated(made: score.Film, who: str) -> list[str]:
    """A page on which he sits."""
    found, whole, wrong = things(made), len(made), []
    listed, (least, most) = SEATED[made.channel][made.age], SITS[made.channel]
    wrong += [f"{who}: {does or 'getting up for nothing'} at {score.at(at)} is not on the list" for at, _, does in found if does not in listed]
    gaps = [(then - at - long) % whole for (at, long, _), (then, _, _) in zip(found, [*found[1:], *found[:1]])]
    wrong += [f"{who}: {gap / 10:.1f} s on the seat after {does} at {score.at(at)}" for gap, (at, _, does) in zip(gaps, found) if not least <= gap <= most]
    for n in range(len(gaps)):
        three = [gaps[(n + k) % len(gaps)] for k in range(3)]
        if max(three) - min(three) < BEAT:
            wrong.append(f"{who}: a beat from {score.at(found[n][0])} on")
    stands = [part.at for part in made.parts if part.kind == "rest" and part.name == "stand" and part.long >= DOOR]
    if not stands:
        wrong.append(f"{who}: he never stands, and nobody can come")
    apart = [(b - a) % whole or whole for a, b in zip(stands, [*stands[1:], *stands[:1]])]
    return wrong + [f"{who}: he does not stand for {long / 10:.0f} s, and nobody can come" for long in apart if long > STANDS]


def _apart(made: score.Film, who: str) -> list[str]:
    """Answers and moments: each for itself."""
    foot, wrong = score.library(made.age).foot, []
    steps = len(score.library(made.age).clip("walk").shots)
    for n, one in enumerate(made.stretches):
        name, end = f"{who}, {one.name} at {score.at(one.at)}", made.stretches[n + 1].at if n + 1 < len(made.stretches) else len(made)
        parts = [part for part in made.parts if one.at <= part.at < end]
        if one.act - one.at < {"walk": LEAD[0] * steps, "nobody": NOBODY}.get(one.posture, LEAD[1]):
            wrong.append(f"{name}: a lead-in of {(one.act - one.at) / 10:.1f} s")
        if one.posture == "nobody" and sum(part.long for part in parts if part.kind == "walk") < COMES:
            wrong.append(f"{name}: less than {COMES / 10:.0f} s of walk")
        if parts[-1].kind != "rest" or parts[-1].name not in ("seat", "sleep") or parts[-1].long < CALM or parts[-1].place:
            wrong.append(f"{name}: ends with {parts[-1].name} for {parts[-1].long / 10:.1f} s, the ground at {parts[-1].place}")
        for part, then in zip(parts, parts[1:]):
            if part.kind == "rest" and part.name == "stand" and part.at > one.act and part.long > max(QUICK[1], DOOR):
                wrong.append(f"{name}: he stands for {part.long / 10:.1f} s")
            if part.name == "start" and then.kind == "walk" and then.long > PAGES.plain:
                wrong.append(f"{name}: {then.long / 10:.1f} s of plain walk")
            if then.name.startswith("kneesRest") and not any(other.name in (*RUNS, "runWalk") and part.at - other.at < SOON for other in parts):
                wrong.append(f"{name}: he holds his knee at {score.at(then.at)}, and has not run")
        does = [part.name for part in parts if part.name == "stop" or part.name == "sit" or part.kind == "act"]
        if any(a == "stop" and b == "stop" for a, b in zip(does, [*does[1:], "stop"])):
            wrong.append(f"{name}: a bare stop")
    given = Counter((one.posture, one.order) for one in {(one.posture, one.order, one.place): one for one in made.stretches if one.order}.values())
    for posture in {posture for posture, _ in given}:
        places, last = foot.strip // foot.round if posture == "walk" else 1, max(order for where, order in given if where == posture)
        wrong += [f"{who}: out of the {posture} touch {order} is answered over {given[posture, order]} places of the ground, not {places}"
                  for order in range(1, max(last, TOUCHES[posture]) + 1) if given[posture, order] != places]
    return wrong


def _asleep(made: score.Film, who: str) -> list[str]:
    """Asleep: nothing but his head, which comes up a little and sinks again, now and then."""
    wrong = [f"{who}: {part.name} at {score.at(part.at)}, and he sleeps" for part in made.parts if part.kind != "rest" and part.name != "stir"]
    stirs = [part.at for part in made.parts if part.name == "stir"]
    gaps = [(b - a) % len(made) for a, b in zip(stirs, [*stirs[1:], *stirs[:1]])]
    wrong += [f"{who}: his head comes up again after {gap / 10:.1f} s" for gap in gaps if not STIRS[0] <= gap <= STIRS[1]]
    return wrong + [f"{who}: his head comes up in a rhythm ({one / 10:.1f} s, {other / 10:.1f} s)" for one, other in zip(gaps, [*gaps[1:], *gaps[:1]])
                    if abs(one - other) < NO_RHYTHM]


def seats(made: score.Film) -> list[tuple[int, int]]:
    """Each time he sits: from when, and how long."""
    found, since = [], None
    for part in [*made.parts, *made.parts]:
        if part.name == "sit":
            since = part.at + part.long
        elif part.name == "rise" and since is not None:
            found.append((since % len(made), (part.at - since) % len(made)))
    return list(dict.fromkeys(found))


def stopped(made: score.Film) -> float:
    """The share of the page he is stopped for."""
    return sum(scene.stopped for scene in scenes(made)) / len(made)


def looks(made: score.Film, long: int = 100, seen: int = 10) -> list[bool]:
    """For a look at the film from each tenth on that lasts `long` tenths: whether one sees something else than plain walking for `seen` tenths at the least."""
    something = [0] * len(made)
    for part in made.parts:
        if part.kind != "walk" and not (part.walks and score.small(part.name)):
            something[part.at:part.at + part.long] = [1] * part.long
    now = sum(something[:long])
    found = []
    for n in range(len(made)):
        found.append(now >= seen)
        now += something[(n + long) % len(made)] - something[n]
    return found


def glances(made: score.Film) -> float:
    """The share of these looks."""
    return sum(looks(made)) / len(made)


def doors(made: score.Film) -> int:
    """The longest time from one rest in which the day may change to the next, in tenths."""
    rests = [part.at for part in made.parts if part.kind == "rest" and part.long >= DOOR and not part.place]
    return max((b - a) % len(made) or len(made) for a, b in zip(rests, [*rests[1:], *rests[:1]])) if rests else 0


def main() -> int:
    wrong = []
    for age in score.AGES:
        for channel in score.channels(age):
            made = score.read(age, channel)
            found = faults(made)
            wrong += found
            print(f"{age}.{channel}: {len(made) / 600:g} min, {len({shot.name for shot in made.shots})} pictures, {len(found)} faults")
            if channel in SEATED:
                counted = Counter(does for _, _, does in things(made))
                print("  " + ", ".join(f"{does} {times}" for does, times in counted.items()) + f"; the day can change after {doors(made) / 10:.0f} s at the latest")
            if channel not in ROTA:
                continue
            per, done = 6000 / len(made), scenes(made)
            counted = Counter(scene.does for scene in done)
            print("  in ten minutes (wanted): " + ", ".join(f"{does.replace(' ', ' + ')} {counted[does] * per:g} ({times})" for does, times in ROTA[channel][age].items()))
            plain = [scene.before for scene in done]
            print(f"  plain walk {sum(plain) / len(plain) / 10:.1f} s on average, {max(plain) / 10:.1f} at the most; stopped for {stopped(made):.0%}; "
                  f"{len(done) * per:g} scenes in ten minutes; {glances(made):.0%} of all looks of ten seconds see something else than plain walking; "
                  f"the day can change after {doors(made) / 10:.0f} s at the latest")
    for one in wrong[:80]:
        print("FAIL:", one)
    return 1 if wrong else 0


if __name__ == "__main__":
    sys.exit(main())
