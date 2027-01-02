#!/usr/bin/env python3
"""What he does, how often and why: the list of his scenes (`ROTA`), and the rules every page of the score keeps.

    P=<bake.sh's python: Pillow, numpy>
    $P -I -B tools/widget-film/rules.py              # every page: what is in it beside what is wanted, and its faults (exit 1)

An act is understood when its cause stands just before it (three critics and a blind reader, 1 January 2027). So the unit is a scene: he runs a few
steps, stops and holds his knees; he has sat, gets up and stretches; the older man leans on his cane and sits down. A stop at which nothing happens looks
like the stutter Roger saw on the phone, and a look, a nod or a scratch out of nothing has no reason one can see: none of them is in any page. By
himself nobody turns to us; that is what a finger brings.

Just before it is meant to the tenth: with one round of plain walk between the run and the stop, and a long stand before the bend, the reader had lost the run.
So he goes from the run straight into the stop, and from there, three tenths later, into what the run has brought; and a finger has its answer as soon as he
stands.
"""
from __future__ import annotations

import sys
from collections import Counter
from dataclasses import dataclass
from pathlib import Path

HERE = Path(__file__).resolve().parent
sys.path.insert(0, str(HERE))
import score  # noqa: E402

#: The steps run in the walk, short and long: the child's dash, the grown-up's jog.
RUNS = ("dashWalk", "dashLongWalk", "jogWalk", "jogLongWalk")
#: And the runs of the workouts, which are in no page's list.
WORKOUTS = ("runWalk", "runs")
#: How often in ten minutes each scene is wanted, by channel and age, the one against the other (the lead's lists of 1 January 2027). A scene is its acts in
#: their order: a run stands in the walk, everything else at a stop, and after `sit` he sits a while and gets up again. Two runs are one scene: he runs,
#: walks a round or two, and runs again. On a fine day there are but three or four things to do, so a run has three lengths and ends in three ways: with one of each
#: the child had a pulse, and the same dash was in four scenes of five.
ROTA = {
    "walk": {
        "child": {"dashWalk": 4, "dashLongWalk": 4, "dashWalk dashWalk": 3, "dashWalk kneesRestUp": 1, "dashLongWalk kneesRestUp": 3, "dashWalk dashWalk kneesRestUp": 2,
                  "dashLongWalk sit": 1, "dashWalk dashWalk sit": 1, "sit stretch": 2, "sit": 1},
        "middle": {"jogWalk": 3, "jogLongWalk": 4, "jogWalk jogWalk": 2, "jogWalk kneesRest waist": 2, "jogLongWalk kneesRest waist": 1, "jogLongWalk kneesRest": 2,
                   "jogWalk jogWalk kneesRest": 1, "jogWalk sit": 1, "sit stretch": 3, "sit": 1},
        "old": {"deepBreath": 3, "sit": 2, "sit deepBreath": 2},
    },
    "walkTired": {
        "child": {"yawn sit": 3, "sit": 3, "yawn": 2, "dashWalk kneesRestUp": 3},
        "middle": {"yawn sit": 3, "sit waist": 2, "yawn": 2, "jogWalk kneesRest": 3, "sit": 1},
        "old": {"caneRest": 4, "sit": 3, "yawn sit": 3},
    },
}
#: How long he sits, in tenths of a second. On a good day not for long: nothing moves there but his lids, and after a quarter of a minute of that one thinks the picture
#: has stopped again. On a low day the rest is longer, for that is what there is to see. The older man sits for a shorter while than one would think of him: sitting down and getting up
#: take him eleven seconds, and with a longer seat he would be stopped for more than 55 % of the time, or something would happen too seldom.
SEATS = {"walk": {"child": (80, 120), "middle": (100, 150), "old": (80, 120)},
         "walkTired": {"child": (160, 280), "middle": (160, 280), "old": (150, 220)}}
#: So long he rests between two things on the spot, at the least and at the most: whoever stops does something at once. With rests of up to 0.7 s, and the still pictures
#: at the end of a stop and the beginning of an act beside them, nothing moved for up to 1.1 s, and a reader without words takes a second of that for a picture that
#: has stuck; now it is 0.8 at the most (check.hushed). Where a run has made him stop he stands for three tenths, no more and no less: it is the shortest rest
#: out of which the widget can take him up for an answer (`rests` in DrawnFilmTouch.swift), and in the run itself there is none. When he bent down without it, a finger at the
#: run's first step found the next such place after 7 to 11 s; now it does after 4 to 6, and one sees him bend 1.4 s after the run. These three tenths are nearly all there is between
#: the last step and the bend: nobody out of breath stands like a post first (check.posted). Where a finger has made him stop he answers without any rest.
QUICK, AT_ONCE = (3, 5), 3
STOPS = ("stop", "stopShort")
#: What he does without any rest after another thing, and only after that, or once he has got up: he straightens up, and his hand goes to his waist. By itself nothing causes it: the
#: second reader without words (1 January 2027) took the grown-up who stopped and held his waist for a picture that had stuck.
JOINED = {"waist": "kneesRest"}
#: So many rounds he walks at the most between two runs of one scene.
ROUNDS = 2


@dataclass(frozen=True)
class Pace:
    """How much happens on a page on which he walks. `plain`: the plain walk between two scenes, in which he neither runs nor stops, at least and at most;
    `again`: the same act at a stop comes no sooner, and no run sooner than `run_again` after another, from beginning to beginning; `stopped`: for so
    much of the page he stands or sits at the most, from the stop's first tenth to the end of the setting-off."""
    plain: tuple[int, int]
    again: int
    run_again: int
    stopped: float


#: The fine day; the tired one, on which he sits for more of the time; the older man's own, slower in both (on his good day he has but two things to do, a breath and a
#: seat, and at some stops he does both: so he may sit down again a little sooner); and a quieter fine day, drafted only to be shown beside the child's (pace.py). Roger said of the widget in use that too little happens, and too seldom; and by the table of 23 November 2026, which holds for every age,
#: nobody stands still for more than about 55 % of the time.
FINE, TIRED, SLOW, QUIET = Pace((60, 140), 450, 140, 0.45), Pace((50, 200), 400, 200, 0.55), Pace((60, 280), 360, 250, 0.55), Pace((60, 280), 600, 250, 0.45)
#: An act that comes again no sooner than so, though its page would let it. With half a minute between two breaths he got up, drew a breath, walked on, stopped and drew
#: a breath again, and a reader without words had said of one a minute already (1 January 2027) that it "would soon look like clockwork".
SELDOM = {"deepBreath": 500}
#: The longest way from one stop to the next if he runs in it.
STRETCH = 600
#: A beat: three times running as long from one scene to the next, or the same plain walk between them, to so many tenths.
BEAT, SAME = 25, 10
#: Nor does he go to and fro between two things at more stops than so: sits, holds his knee, sits, holds his knee ...
TO_AND_FRO = 7
#: A rest in which an entry of the day may change (section 5 of the plan): this long at the least; and the longest way from one to the next (the seats, while he walks).
DOOR, NO_DOOR = 15, 1800
#: The pages on which he sits by the road (until he has got over a workout, late in the evening, on a very low morning), and what he does there; so long he sits at the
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
#: long a rest behind it, in which the day takes over. It does so after three or four seconds, and the rest of the quarter of a minute nobody sees; it is there for a phone that is
#: late, on which he went through all his answers again though nobody had touched him (the engine's review of 1 January 2027).
#: So many touches of a row, at least, have an answer of their own out of each posture; the last one answers those that come after it, too. Before the next person comes nobody is there for a while, and then walks plainly for so long at the least, and stops: the day
#: goes on in that stand, and anywhere else in a seat or asleep, because nobody stands for three seconds and does nothing.
LEAD, CALM = (3, 20), 150
NOBODY, COMES = 80, 80
ENDS = {"arrive": ("stand",)}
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


def pace_of(age: str, channel: str) -> Pace:
    return SLOW if age == "old" else TIRED if channel == "walkTired" else FINE


def comes(age: str, ran: bool) -> tuple[str, int, int]:
    """How he comes to what he does at a stop: with which stop, and for how many tenths he stands before it, at the least and at the most. Who has run stops short, and so does
    the older man always, because his whole stop ends in half a second in which nothing moves, and a reader without words thought the picture had stuck."""
    return ("stopShort", AT_ONCE, AT_ONCE) if ran or age == "old" else ("stop", *QUICK)


def rests(age: str) -> tuple[int, int]:
    """And for how many he stands after it, before he does another thing or sets off: the older man for the three in which a finger finds him, and no longer."""
    return (AT_ONCE, AT_ONCE) if age == "old" else QUICK


def acts(scene: str) -> tuple[list[str], list[str]]:
    """The runs of a scene, and what he does at the stop after them: nothing where he walks on."""
    words = scene.split()
    runs = [word for word in words if word in RUNS]
    return runs, words[len(runs):]


def to_and_fro(names: list[str]) -> bool:
    """Whether of the last stops each one is like the last but one, and not like the last, for longer than he may."""
    what = [acts(name)[1][0] for name in names if acts(name)[1]][-TO_AND_FRO - 1:]
    return len(what) > TO_AND_FRO and all(c == a != b for a, b, c in zip(what, what[1:], what[2:]))


def done(made: score.Film) -> list[tuple[str, int]]:
    """What he does on his feet and where he sits down, and when."""
    return [(part.name, part.at) for part in made.parts if part.name == "sit" or part.kind == "act" and not score.small(part.name) and part.name not in (*RUNS, *WORKOUTS)]


def alike(names: list[str], lengths: int) -> bool:
    """Whether the last run is as long as the one before it, where there are three lengths and more; or as the two before it, where there are two."""
    runs, many = [acts(name)[0] for name in names if acts(name)[0]], {1: 99, 2: 3}.get(lengths, 2)
    return len(runs) >= many and all(run == runs[-1] for run in runs[-many:])


def lengths(channel: str, age: str) -> int:
    """How many lengths a run has on a page."""
    return len({" ".join(acts(scene)[0]) for scene in ROTA[channel][age]} - {""})


def beats(rows: list[int], near: int) -> bool:
    """Whether the last three are as good as the same."""
    return len(rows) >= 3 and max(rows[-3:]) - min(rows[-3:]) <= near


def scenes(made: score.Film) -> list[Scene]:
    """The scenes of a page on which he walks, from the first setting-off on; the last ones may begin after the page's end."""
    begin = next(n for n, part in enumerate(made.parts) if part.name == "start")
    parts = [(part, part.at + (len(made) if n < begin else 0)) for n, part in enumerate(made.parts)]
    parts = [*parts[begin:], *parts[:begin], (made.parts[begin], made.parts[begin].at + len(made))]
    soon = ROUNDS * len(score.library(made.age).clip("walk").shots)
    found: list[Scene] = []
    plain = before = long = 0                                           # the walk since the last thing, and the one before the run that waits
    run, begun, does = None, None, []
    for part, at in parts:
        if part.name == "start":
            if begun is not None:
                first = begun if run is None else run
                does = does if acts(" ".join(does))[1] else [*does, "a bare stop"]
                found.append(Scene(first, at + part.long - first, " ".join(does), before, at + part.long - begun))
            plain, run, begun, does = 0, None, None, []
        elif part.name in RUNS:
            if run is not None and plain <= soon:                       # he runs again, and that is one thing
                long, does, plain = at + part.long - run, [*does, part.name], 0
                continue
            if run is not None:
                found.append(Scene(run, long, " ".join(does), before))
            run, long, does, before, plain = at, part.long, [part.name], plain, 0
        elif part.name in STOPS:
            begun = at
            if run is not None and plain:                               # he ran before, and went on: that was a scene of its own
                found.append(Scene(run, long, " ".join(does), before))
                run, does = None, []
            if run is None:
                before = plain
        elif begun is None:
            plain += part.long
        elif part.kind == "act" and not score.small(part.name) or part.name == "sit":
            does.append(part.name)
    return found


def faults(made: score.Film, pace: Pace | None = None) -> list[str]:
    """What in a film is against the rules, one sentence each. `pace`: another one than the page's own."""
    who, whole, minutes = f"{made.age}.{made.channel}", len(made), score.MINUTES.get(made.channel)
    wrong = []
    if minutes and whole != minutes * 600:
        wrong.append(f"{who}: {whole} tenths, not {minutes} minutes")
    for tenth in range(whole):
        if tenth not in made.ends and (made.places[tenth] + made.speeds[tenth]) % score.library(made.age).foot.strip != made.places[(tenth + 1) % whole]:
            wrong.append(f"{who}: the ground jumps at {score.at(tenth)}")
    wrong += _at_once(made, who)
    if made.stretches:
        return wrong + _apart(made, who)
    wrong += [f"{who}: he rests at {score.at(part.at)} with the ground at {part.place}" for part in made.parts if part.kind == "rest" and part.place]
    wrong += [f"{who}: {part.name} follows {other.name} at once ({score.at(part.at)})" for other, part in zip(made.parts, made.parts[1:])
              if part.kind == other.kind == "act" and not score.small(part.name) and not score.small(other.name) and JOINED.get(part.name) != other.name]
    if made.channel in ROTA:
        wrong += _walking(made, who, pace or pace_of(made.age, made.channel))
    if made.channel in SEATED:
        wrong += _seated(made, who)
    if made.channel == "sleep":
        wrong += _asleep(made, who)
    return wrong


def _at_once(made: score.Film, who: str) -> list[str]:
    """From a run he goes straight into the stop, stands just long enough for a finger to find him, and does what the run has brought: nobody holds his knee who has not just run.
    The older man stops like that for everything. And where a finger makes him stop he answers as soon as he stands."""
    wrong, parts = [], made.parts
    answers = {one.act for one in made.stretches if one.order and one.posture == "walk"}
    for n, part in enumerate(parts):
        if part.name not in STOPS:
            continue
        before, rest = parts[n - 1], parts[(n + 1) % len(parts)]
        then, stands = (parts[(n + 2) % len(parts)], rest.long) if rest.kind == "rest" else (rest, 0)
        ran, name = before.name in (*RUNS, *WORKOUTS), f"{who}: {then.name} at {score.at(then.at)}"
        if then.name.startswith("kneesRest") and not ran:
            wrong.append(f"{name}, and he has not just run")
        if then.name in JOINED:
            wrong.append(f"{name}, and nothing has made him")
        if ran and (part.name != "stopShort" or stands > AT_ONCE):
            wrong.append(f"{name} comes too long after the run ({score.at(before.at)})")
        if part.at in answers and (part.name != "stopShort" or stands):
            wrong.append(f"{name} comes too late after the finger")
        if part.name == "stopShort" and stands > comes(made.age, True)[2]:
            wrong.append(f"{name}: he stops short, and then stands for {stands / 10:.1f} s")
        if (ran or made.age == "old") and part.at not in answers and stands < AT_ONCE:
            wrong.append(f"{name}: he stands for {stands / 10:.1f} s after the stop, and no finger finds him there")
        if part.name != comes(made.age, ran)[0] and made.age == "old":
            wrong.append(f"{name}: his stop ends in half a second in which nothing moves")
    wrong += [f"{who}: {then.name} at {score.at(then.at)} waits after {part.name}" for part, rest, then in zip(parts, parts[1:], parts[2:])
              if JOINED.get(then.name) == part.name and rest.kind == "rest"]
    if made.age == "old":
        wrong += [f"{who}: he stands for {part.long / 10:.1f} s at {score.at(part.at)}" for part in parts
                  if part.kind == "rest" and part.name == "stand" and part.long < DOOR and not rests("old")[0] <= part.long <= rests("old")[1]]
    return wrong


def _walking(made: score.Film, who: str, pace: Pace) -> list[str]:
    """A page on which he walks: its scenes, one after the other and round the page's end."""
    wrong, found, whole = [], scenes(made), len(made)
    listed, several = ROTA[made.channel][made.age], lengths(made.channel, made.age)
    for scene in found:
        if scene.does not in listed:
            wrong.append(f"{who}: {scene.does} at {score.at(scene.at % whole)} is not on the list")
        if not pace.plain[0] <= scene.before <= pace.plain[1]:
            wrong.append(f"{who}: {scene.before / 10:.1f} s of plain walk before {scene.does} at {score.at(scene.at % whole)}")
    what = done(made)
    for n, (act, at) in enumerate(what):
        apart = next(then for other, then in [*what[n + 1:], *((other, then + whole) for other, then in what)] if other == act) - at
        if apart < max(pace.again, SELDOM.get(act, 0)):
            wrong.append(f"{who}: {act} at {score.at(at)}, and again after {apart / 10:.1f} s")
    round_ = [*found, *(Scene(one.at + whole, one.long, one.does, one.before, one.stopped) for one in found)]
    for n, one in enumerate(found):
        name = f"{one.does} at {score.at(one.at % whole)}"
        for other in round_[n + 1:n + 1 + len(found)]:
            apart = other.at - one.at
            if acts(one.does)[0] and acts(other.does)[0] and apart < pace.run_again:
                wrong.append(f"{who}: {name}, and {other.does} after {apart / 10:.1f} s")
        if len(found) > 1 and round_[n + 1].does == one.does:
            wrong.append(f"{who}: {name}, and the same again at the next stop")
        four = [scene.does for scene in round_[n:n + 4]]
        if len(found) > 4 and four[:2] == four[2:]:
            wrong.append(f"{who}: {' - '.join(four)} from {score.at(one.at % whole)} on")
        gaps = [b.at - a.at for a, b in zip(round_[n:n + 3], round_[n + 1:n + 4])]
        if beats(gaps, BEAT):
            wrong.append(f"{who}: {', '.join(f'{gap / 10:.1f}' for gap in gaps)} s from scene to scene: a beat from {score.at(one.at % whole)} on")
        plain = [scene.before for scene in round_[n:n + 3]]
        if beats(plain, SAME):
            wrong.append(f"{who}: {', '.join(f'{walk / 10:.1f}' for walk in plain)} s of plain walk one after the other, from {score.at(one.at % whole)} on")
    names = [scene.does for scene in round_]
    for n, one in enumerate(found):
        until = names[n + 1:len(found) + n + 1]
        if acts(one.does)[1] and to_and_fro(until):
            wrong.append(f"{who}: {TO_AND_FRO} stops to and fro between two things, until {score.at(one.at % whole)}")
        if acts(one.does)[0] and alike(until, several):
            wrong.append(f"{who}: {' '.join(acts(one.does)[0])} at {score.at(one.at % whole)}, as the last time he ran")
    sets_off = None
    for part in [*made.parts, *made.parts]:
        sets_off = part.at if part.name == "start" else sets_off
        if part.name in STOPS and sets_off is not None and (part.at - sets_off) % whole > STRETCH:
            wrong.append(f"{who}: {(part.at - sets_off) % whole / 10:.1f} s from one stop to the next ({score.at(sets_off)})")
    if not 0 < doors(made) <= NO_DOOR:
        wrong.append(f"{who}: the day cannot change for {doors(made) / 10:.0f} s")
    share = stopped(made)
    if share > pace.stopped:
        wrong.append(f"{who}: he is stopped for {share:.0%} of the page")
    least, most = SEATS[made.channel][made.age]
    wrong += [f"{who}: he sits for {long / 10:.1f} s at {score.at(at)}" for at, long in seats(made) if not least <= long <= most]
    wrong += [f"{who}: he stands for {part.long / 10:.1f} s at {score.at(part.at)}" for before, part in zip([made.parts[-1], *made.parts], made.parts)
              if part.kind == "rest" and part.name == "stand" and before.name != "stopShort" and not rests(made.age)[0] <= part.long <= rests(made.age)[1]]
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
        if beats(three, SAME - 1):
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
        if parts[-1].kind != "rest" or parts[-1].name not in ENDS.get(made.channel, ("seat", "sleep")) or parts[-1].long < CALM or parts[-1].place:
            wrong.append(f"{name}: ends with {parts[-1].name} for {parts[-1].long / 10:.1f} s, the ground at {parts[-1].place}")
        plain = 0
        for part in parts:
            if part.kind == "rest" and part.name == "stand" and part.at > one.act and part.long > max(QUICK[1], DOOR) and (part.at != one.calm or made.channel not in ENDS):
                wrong.append(f"{name}: he stands for {part.long / 10:.1f} s")
            plain = plain + part.long if part.kind == "walk" or part.walks and score.small(part.name) else 0
            if plain > SLOW.plain[1]:
                wrong.append(f"{name}: {plain / 10:.1f} s of plain walk")
        does = ["stop" if part.name in STOPS else part.name for part in parts if part.name in STOPS or part.name == "sit" or part.kind == "act"]
        if any(a == "stop" and b == "stop" for a, b in zip(does, [*does[1:], "the day" if made.channel in ENDS else "stop"])):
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


def still(made: score.Film) -> int:
    """The longest time in which nothing moves but his lids, in tenths."""
    rests = [part.long if part.kind == "rest" or score.small(part.name) and not part.walks else 0 for part in made.parts]
    longest = now = 0
    for long in [*rests, *rests]:
        now = now + long if long else 0
        longest = max(longest, now)
    return longest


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
