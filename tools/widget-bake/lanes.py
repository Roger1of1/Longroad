"""The widget bake's glyph plans and its per-bank lane simulation (a module; tools/widget-bake/widget_bake.py uses it).

A bank's fonts hold its frames as picture glyphs; which glyph a timer shows is the font's `liga` rule for the seconds pair the
timer draws. The plans:

- exclusive loop (plan A walk, L = 1): 30 fonts of one picture glyph each, every seconds pair 00..59 folded into it; lane
  i (60 lanes over two seconds) uses font i mod 30 and is open exactly [i/30, (i + 1)/30) of every two seconds (two blink
  shutters on opposite parities, `Shared/FigureOverlayAnimation.swift`).
- exclusive one-shot (plan A burst, frames 0..K, L = 2G seconds with G = ceil((K + 1) / 60)): 60 fonts; font i holds the
  frames i, 60 + i, ... up to K, chosen by the seconds value s as n = ((s + 1) mod L) / 2 (the 2 November research's longer-loop
  rule, section 4.2); a window past K maps to the lane's last frame. Every timer counts from R = the burst's start minus 60 s
  (a date in the past, so no timer counts down) and stops at the pause, start + (K + 1/2) / 30: frame K holds from then on.
- stack loop (plan B, L = 1): the MVP's stack (`Shared/RunnerAnimation.swift`): fonts as the exclusive loop's, lane 0
  unmasked underneath, lanes 30..59 under the extra gate; the top-most open lane shows.
- exclusive sequence (the drawn prototype's sequences, 19 November 2026: L seconds at F frames a second, L even and dividing
  60, F dividing 6000 ticks): 2F lanes over two seconds, lane i open exactly [i/F, (i + 1)/F) of every two seconds (the same
  two shutters, at R + i/F and R + (i + 1)/F - 1); its picture timer counts from R + 1/2 + i/F, so the seconds value it shows
  stays the same for half a second either side of its window (s = 2n - 1 in the n-th two seconds after R), and its font holds
  the L/2 frames 2F m + i (m = 0 .. L/2 - 1), glyph m for s = (((s | 1) + 1) mod L) / 2 (`sequence_glyph_for_seconds`). The
  frame shown t seconds after R is F t mod F L. The timer's seconds field wraps at 60 and L divides 60, so the wrap is
  seamless; the minutes field is never in the slot (`check_timer_tail`). `simulate_sequence` plays it.

`simulate(bank)` reads the bank's own fonts (the GSUB ligatures and the pictures the SVG glyphs carry, matched to the frames
by digest), plays the timers at 1 ms steps with simulate_lanes.py's arithmetic (examples/widget-animation-mvp/Tools/watercolor),
and returns what it found: wrong frames, milliseconds with no lane or two lanes, frame changes per second, and the frame held
after a pause. Pure arithmetic: iOS's rounding, display refresh and render passes are not modelled (the device test checks
them). Needs numpy and fontTools.
"""
from __future__ import annotations

import base64
import hashlib
import math
import re
import sys
from pathlib import Path

import numpy as np

ROOT = Path(__file__).resolve().parents[2]
sys.path.insert(0, str(ROOT / "examples" / "widget-animation-mvp" / "Tools" / "watercolor"))
import simulate_lanes as sim  # noqa: E402

FPS = sim.FPS
TICK = sim.TICK
LANE = sim.LANE
LANES = 60


def burst_windows(last_frame: int) -> int:
    """G: the two-second windows a one-shot of frames 0..K spans; L = 2G must divide 60."""
    windows = math.ceil((last_frame + 1) / LANES)
    if 60 % (2 * windows):
        raise ValueError(f"a one-shot of {last_frame + 1} frames needs {windows} windows; 2 x {windows} s does not divide 60 s")
    return windows


def burst_frames_of_font(lane: int, last_frame: int) -> list[int]:
    """The frames font `lane` of a one-shot holds, window by window."""
    return [60 * n + lane for n in range(burst_windows(last_frame)) if 60 * n + lane <= last_frame]


def burst_glyph_for_seconds(lane: int, last_frame: int, seconds: int) -> int:
    """The index (into burst_frames_of_font) of the glyph font `lane` shows for the seconds value `seconds`."""
    windows = burst_windows(last_frame)
    n = ((seconds + 1) % (2 * windows)) // 2
    return min(n, len(burst_frames_of_font(lane, last_frame)) - 1)


def check_sequence_plan(fps: int, seconds: int) -> None:
    """A sequence's plan is playable: L even and dividing 60 (the seconds field wraps at 60), at most 60 lanes (2F) and a lane
    a whole number of the simulation's ticks."""
    if seconds <= 0 or seconds % 2 or 60 % seconds:
        raise ValueError(f"a sequence of {seconds} s: L must be even and divide 60 (2, 4, 6, 10, 12, 20, 30, 60)")
    if fps <= 0 or 2 * fps > LANES or TICK % fps:
        raise ValueError(f"a sequence at {fps} fps: 2F lanes must be at most {LANES} and F divide {TICK}")


def sequence_frames_of_font(lane: int, fps: int, seconds: int) -> list[int]:
    """The frames lane `lane`'s font holds, glyph by glyph: 2F m + lane for m = 0 .. L/2 - 1."""
    check_sequence_plan(fps, seconds)
    return [2 * fps * m + lane for m in range(seconds // 2)]


def sequence_glyph_for_seconds(seconds_value: int, seconds: int) -> int:
    """The glyph (index into sequence_frames_of_font) a lane's font shows for the timer's seconds value: the value rounded up
    to odd (a lane's picture timer shows an odd value through its window), plus one, mod L, halved."""
    return (((seconds_value | 1) + 1) % seconds) // 2


def sequence_picture_ticks(lane: int, fps: int) -> int:
    """Lane `lane`'s picture timer date after R, in ticks: 1/2 s + lane / F."""
    return TICK // 2 + lane * (TICK // fps)


def picture_digest(data: bytes) -> str:
    return hashlib.sha256(data).hexdigest()[:16]


def placed_picture_digest(data: bytes, x: int, y: int) -> str:
    """A picture's digest with its place in the glyph: the PNG's alone at the corner (every loop's, the rig bake's), the PNG's
    and its place otherwise (a sequence's pictures are cropped to their ink, drawn_bake.crop_picture)."""
    return picture_digest(data) if (x, y) == (0, 0) else picture_digest(data + f"@{x},{y}".encode())


IMAGE = re.compile(r'<image x="([0-9.]+)" y="([0-9.]+)" width="([0-9.]+)" height="([0-9.]+)"')


def read_font(path: Path) -> dict:
    """A picture font's table: seconds value 0..59 -> the digest of the picture its ligature draws (None for an empty glyph)."""
    from fontTools.ttLib import TTFont
    font = TTFont(path)
    order = font.getGlyphOrder()
    pictures = {}
    if "SVG " in font:
        for document, start, end in font["SVG "].docList:
            if isinstance(document, bytes):
                document = document.decode("utf-8")
            data = base64.b64decode(re.search(r"base64,([A-Za-z0-9+/=]+)", document).group(1))
            place = IMAGE.search(document)
            x, y = (int(float(place.group(1))), int(float(place.group(2)))) if place else (0, 0)
            for gid in range(start, end + 1):
                pictures[order[gid]] = placed_picture_digest(data, x, y)
    digits = ["zero", "one", "two", "three", "four", "five", "six", "seven", "eight", "nine"]
    table = {}
    for subtable in (s for lookup in font["GSUB"].table.LookupList.Lookup for s in lookup.SubTable):
        for first, ligatures in subtable.ligatures.items():
            for ligature in ligatures:
                tens, ones = digits.index(first), digits.index(ligature.Component[0])
                table[tens * 10 + ones] = pictures.get(ligature.LigGlyph)
    if sorted(table) != list(range(60)):
        raise ValueError(f"{path.name}: the ligatures cover {len(table)} of the 60 seconds pairs")
    return {"seconds": [table[s] for s in range(60)], "postScriptName": font["name"].getDebugName(6)}


def _visible(now, date, pause=None):
    return sim.blink_open(now, date, pause)


def simulate(scheme: str, fonts: list[dict], frame_digests: list[str], last_frame: int | None = None,
             pause_frames: int | None = None, seconds: int = 120) -> dict:
    """Plays a bank's fonts. `fonts`: read_font() of each font in lane order (font f for lane i: f = i mod len(fonts));
    `frame_digests`: picture_digest() of each frame's picture, in frame order (two frames may share a picture).
    `scheme`: "exclusive-loop", "exclusive-oneshot" or "stack-loop". For a loop, `seconds` of play from a minute after R; with
    `pause_frames` P, also a burst: every timer stops at start + (P + 1/2)/30 and the frame shown must hold. For a one-shot,
    from its start to two seconds after its pause."""
    R = 1_800_000_000 * TICK
    result: dict = {"scheme": scheme}
    codes = {d: n for n, d in enumerate(dict.fromkeys(frame_digests))}
    expected_code = np.array([codes[d] for d in frame_digests])

    def frame_shown(lane, now, pause=None):
        """The frame lane `lane`'s picture timer draws at `now` (array of ticks)."""
        s = sim.shown(now, R + TICK + lane * LANE, pause)
        table = np.array([codes.get(d, -1) if d is not None else -2 for d in fonts[lane % len(fonts)]["seconds"]])
        return table[s]

    def exclusive(now, pause=None):
        count = np.zeros(now.shape, dtype=np.int64)
        frame = np.full(now.shape, -1, dtype=np.int64)
        for i in range(LANES):
            open_ = _visible(now, R + i * LANE, pause) & _visible(now, R + (i + 1) * LANE - TICK, pause)
            count += open_
            frame = np.where(open_, frame_shown(i, now, pause), frame)
        return count, frame

    def stack(now, pause=None):
        gate = _visible(now, R - TICK, pause)
        top = np.zeros(now.shape, dtype=np.int64)
        for i in range(1, LANES):
            open_ = _visible(now, R + i * LANE, pause)
            if i >= 30:
                open_ &= gate
            top = np.where(open_, i, top)
        frame = np.full(now.shape, -1, dtype=np.int64)
        for i in range(LANES):
            frame = np.where(top == i, frame_shown(i, now, pause), frame)
        return np.ones(now.shape, dtype=np.int64), frame

    play = exclusive if scheme.startswith("exclusive") else stack
    if scheme.endswith("loop"):
        frames = len(frame_digests)
        start = R + 60 * TICK
        ms = start + np.arange(seconds * 1000) * (TICK // 1000)
        count, frame = play(ms)
        expected = expected_code[((ms - R) * FPS // TICK) % frames]
        result.update({
            "msWithWrongFrame": int((frame != expected).sum()),
            "msWithNoLane": int((count == 0).sum()), "msWithTwoOrMore": int((count > 1).sum()),
            "frameChangesPerSecond": round(float((np.diff(frame) != 0).sum() / seconds), 3),
            "picturesSeen": len(set(int(x) for x in np.unique(frame))),
        })
        if pause_frames is not None:
            # A burst of the loop: play from a whole minute (frame 0) and stop mid-frame after `pause_frames` frames.
            pause = start + pause_frames * LANE + LANE // 2
            ms = start + np.arange((pause_frames // FPS + 3) * 1000) * (TICK // 1000)
            count, frame = play(ms, pause)
            before = ms < pause
            expected = expected_code[((ms - R) * FPS // TICK) % frames]
            held = sorted(set(int(x) for x in frame[~before]))
            result["burst"] = {"pauseAfterFrames": pause_frames, "msWithWrongFrameBefore": int((frame[before] != expected[before]).sum()),
                               "picturesAfterPause": len(held), "holdsTheRightPicture": held == [int(expected_code[pause_frames % frames])],
                               "msWithNoLaneOrTwo": int((count != 1).sum())}
    else:
        # The one-shot: R is the start minus 60 s, so the start is frame 0 of the plan and every timer's date is past.
        start = R + 60 * TICK
        pause = start + last_frame * LANE + LANE // 2
        ms = start + np.arange((last_frame // FPS + 3) * 1000) * (TICK // 1000)
        count, frame = play(ms, pause)
        before = ms < pause
        expected = expected_code[np.minimum((ms - start) * FPS // TICK, last_frame)]
        held = sorted(set(int(x) for x in frame[~before]))
        result.update({
            "lastFrame": last_frame, "pauseAfterSeconds": round((last_frame + 0.5) / FPS, 4),
            "msWithWrongFrame": int((frame != expected).sum()),
            "msWithNoLane": int((count == 0).sum()), "msWithTwoOrMore": int((count > 1).sum()),
            "picturesAfterPause": len(held), "holdsTheRightPicture": held == [int(expected_code[last_frame])],
            "picturesSeen": len(set(int(x) for x in np.unique(frame))),
        })
    ok = result["msWithWrongFrame"] == 0 and result["msWithNoLane"] == 0 and result["msWithTwoOrMore"] == 0
    if "burst" in result:
        b = result["burst"]
        ok &= b["msWithWrongFrameBefore"] == 0 and b["holdsTheRightPicture"] and b["msWithNoLaneOrTwo"] == 0
    if scheme == "exclusive-oneshot":
        ok &= result["holdsTheRightPicture"]
    result["ok"] = bool(ok)
    return result


def simulate_sequence(fonts: list[dict], frame_digests: list[str], fps: int, seconds: int, play_seconds: int | None = None) -> dict:
    """Plays a sequence's 2F fonts (read_font(), in lane order) at 1 ms steps: every lane's two shutters and its picture timer,
    from a minute after R (a whole minute) for `play_seconds` (by default two whole sequences and at least 64 s, so the seconds
    field's wrap at 60 is crossed). Returns the milliseconds with a wrong frame, with no lane or with two, how long each frame
    shows each time (every whole run 1/F s, to the millisecond), whether the frames came in order, and what happened in the
    first 2 ms of every two-second cycle and of every minute (the seconds field's wrap)."""
    check_sequence_plan(fps, seconds)
    lanes_count = 2 * fps
    lane_ticks = TICK // fps
    if len(fonts) != lanes_count:
        raise ValueError(f"{len(fonts)} fonts for {lanes_count} lanes")
    play = play_seconds or max(2 * seconds, 64)
    R = 1_800_000_000 * TICK
    ms = R + 60 * TICK + np.arange(play * 1000) * (TICK // 1000)
    codes = {d: n for n, d in enumerate(dict.fromkeys(frame_digests))}
    expected_code = np.array([codes[d] for d in frame_digests])
    count = np.zeros(ms.shape, dtype=np.int64)
    shown = np.full(ms.shape, -1, dtype=np.int64)
    for i in range(lanes_count):
        open_ = _visible(ms, R + i * lane_ticks) & _visible(ms, R + (i + 1) * lane_ticks - TICK)
        count += open_
        s = sim.shown(ms, R + sequence_picture_ticks(i, fps))
        table = np.array([codes.get(d, -1) if d is not None else -2 for d in fonts[i]["seconds"]])
        shown = np.where(open_, table[s], shown)
    frame_index = ((ms - R) * fps // TICK) % (fps * seconds)
    wrong = shown != expected_code[frame_index]
    # The expected timeline's runs: each whole one must last 1000 / F ms (to the millisecond), the frames in order.
    bounds = np.concatenate([[0], np.flatnonzero(np.diff(frame_index)) + 1, [len(ms)]])
    lengths = np.diff(bounds)[1:-1]
    order = frame_index[bounds[:-1]]
    whole = 1000 / fps
    edge = (TICK // 1000) * 2
    cycle = ((ms - R) % (2 * TICK)) < edge
    wrap = ((ms - R) % (60 * TICK)) < edge
    result = {
        "scheme": "exclusive-sequence", "fps": fps, "seconds": seconds, "lanes": lanes_count, "playedSeconds": play,
        "msWithWrongFrame": int(wrong.sum()), "msWithNoLane": int((count == 0).sum()), "msWithTwoOrMore": int((count > 1).sum()),
        "framesSeen": len(set(int(x) for x in np.unique(frame_index[~wrong]))), "framesInSequence": fps * seconds,
        "runMs": [int(lengths.min()), int(lengths.max())] if len(lengths) else None, "runMsExpected": round(whole, 3),
        "framesInOrder": bool((np.diff(order) % (fps * seconds) == 1).all()),
        "atTwoSecondCycle": {"ms": int(cycle.sum()), "wrongOrNoLane": int((wrong[cycle] | (count[cycle] != 1)).sum())},
        "atSixtySecondWrap": {"ms": int(wrap.sum()), "wrongOrNoLane": int((wrong[wrap] | (count[wrap] != 1)).sum())},
    }
    runs_ok = result["runMs"] is not None and math.floor(whole) <= result["runMs"][0] <= result["runMs"][1] <= math.ceil(whole)
    result["ok"] = bool(
        result["msWithWrongFrame"] == 0 and result["msWithNoLane"] == 0 and result["msWithTwoOrMore"] == 0
        and result["framesSeen"] == fps * seconds and runs_ok and result["framesInOrder"]
        and result["atSixtySecondWrap"]["ms"] > 0 and result["atSixtySecondWrap"]["wrongOrNoLane"] == 0
        and result["atTwoSecondCycle"]["wrongOrNoLane"] == 0)
    return result


DIGITS = ("zero", "one", "two", "three", "four", "five", "six", "seven", "eight", "nine")


def timer_text(elapsed: int) -> str:
    """What `Text(date, style: .timer)` draws for a date `elapsed` whole seconds past: M:SS under an hour, H:MM:SS from then."""
    hours, rest = divmod(elapsed, 3600)
    minutes, secs = divmod(rest, 60)
    return f"{hours}:{minutes:02d}:{secs:02d}" if hours else f"{minutes}:{secs:02d}"


def check_timer_tail(path: Path, hours: int = 3, sampled_hours: int = 50) -> dict:
    """The minutes field never reaches the widget's slot (the box of the line's last glyph): every glyph of the font advances
    the same width and has no outline, every picture lies inside its glyph's advance and is one em high, no digit, colon or
    space draws a picture, and for every timer value from 0 to `hours` hours (then every 7 s to `sampled_hours`: the lanes
    count from the start of the hour, and a widget may stay on screen for a day without a reload) the line's last glyph after the font's
    ligatures is its seconds pair's ligature, so whatever comes before it (a minutes or hours pair the ligatures turn into a
    picture too, the colon, a lone digit) lies wholly left of the slot, which the widget clips to; and the line stays within
    the nine slots the widget lays it out in."""
    from fontTools.ttLib import TTFont
    font = TTFont(path)
    upem = font["head"].unitsPerEm
    order = font.getGlyphOrder()
    advances = {font["hmtx"][g][0] for g in order}
    problems = []
    if len(advances) != 1:
        problems.append(f"glyphs {sorted(advances)} units wide: the slot holds one glyph")
    advance = max(advances)
    inked = [g for g in order if getattr(font["glyf"][g], "numberOfContours", 0) not in (0, None)]
    if inked:
        problems.append(f"glyphs with an outline: {inked[:4]}")
    pictured = set()
    if "SVG " in font:
        for document, start, end in font["SVG "].docList:
            if isinstance(document, bytes):
                document = document.decode("utf-8")
            place = IMAGE.search(document)
            x, y, w, h = (float(v) for v in place.groups()) if place else (0, 0, math.inf, math.inf)
            if x < 0 or y < 0 or x + w > advance or y + h > upem:
                problems.append(f"glyph {order[start]}: its picture is not inside its advance and its one em")
            pictured.update(order[g] for g in range(start, end + 1))
    drawn = sorted(pictured & {"space", "colon", ".notdef", *DIGITS})
    if drawn:
        problems.append(f"{drawn} draw a picture")
    ligatures = {}
    for subtable in (s for lookup in font["GSUB"].table.LookupList.Lookup for s in lookup.SubTable):
        for first, ligs in subtable.ligatures.items():
            for lig in ligs:
                ligatures[(first, lig.Component[0])] = lig.LigGlyph
    cmap = font.getBestCmap()
    wrong = longest = 0
    values = list(range(hours * 3600 + 1)) + list(range(hours * 3600 + 7, sampled_hours * 3600 + 1, 7))
    for elapsed in values:
        glyphs = [cmap[ord(c)] for c in timer_text(elapsed)]
        run, i = [], 0
        while i < len(glyphs):                   # the liga lookup: left to right, a digit pair at a time
            pair = tuple(glyphs[i:i + 2])
            if pair in ligatures:
                run.append(ligatures[pair])
                i += 2
            else:
                run.append(glyphs[i])
                i += 1
        secs = elapsed % 60
        if run[-1] != ligatures.get((DIGITS[secs // 10], DIGITS[secs % 10])):
            wrong += 1
        longest = max(longest, len(run))
    if wrong:
        problems.append(f"{wrong} timer value(s) whose last glyph is not their seconds pair's picture")
    if longest > 9:
        problems.append(f"a timer line of {longest} glyphs: the widget lays it out in 9 slots")
    return {"advanceUnits": advance, "unitsPerEm": upem, "timerValuesChecked": len(values), "longestLineGlyphs": longest,
            "problems": problems, "ok": not problems}
