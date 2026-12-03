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
- relay sequence (the drawn prototype's sequences, since TestFlight 1975.2 flickered on Roger's iPhone 17 Pro, 19 November
  2026: "MVP闪的很严重", "proto其实打哈欠也会闪"; and its loops since 20 November 2026, each its drawn second twice over two
  seconds, drawn_bake.bake_loop): L seconds at F frames a second (L dividing 60, at least 2; F at least 3 and dividing 6000
  ticks; F L lanes, at most 100). Lane i (one per frame) is open [(i - 1)/F, (i + 1)/F) of every L seconds, two
  frames long, by two pulse shutters (a font with the em square for seconds values s = 0 mod L and nothing otherwise,
  `pulse_seconds`) counting from R + (i - 1)/F and R + (i + 1)/F - 1. Its picture timer counts from R + i/F, so its value
  turns from L - 1 to 0 (mod L) at i/F, inside the window: its font holds two pictures, frame i - 1 for s = L - 1 and frame i
  for s = 0 (mod L), and nothing for any other value (`sequence_glyph_for_seconds`). So exactly two lanes are open at every
  moment, both drawing the frame due (F t mod F L): lane i from i/F on and lane i + 1 until (i + 1)/F; and each frame change
  is one timer's change of glyph (lane i's at i/F), never two shutters meeting. Every timer may change up to one frame (1/F
  s) late, each change independently of all the others, and still no moment is without a lane and no frame shows but the one
  due or the one before it (`simulate_sequence` checks it at 1 ms with per-change lags). The pictures' alpha is binary and
  dithered (drawn_bake.py, `resample(..., dither=True)`, since 23 November 2026), so one, two or three copies laid on each other
  give the same pixels (`copies_alike`); until then they were baked so that two gave the drawn frame. The timer's seconds field wraps
  at 60 and L divides 60, so the wrap is seamless; the minutes field is never in the slot (`check_timer_tail`).
  Before that a sequence ran on 2F lanes over the two-second shutter cycle, each lane's font holding the L/2 frames
  2 s apart, chosen by the picture timer's seconds value: a picture timer that changed late (on the phone, not on the
  simulator) could show a pose from two seconds away, and every frame change was two shutters meeting, a blank or a double
  whenever one of them was late.

The drawn prototype played its loops on the exclusive lanes until 20 November 2026; the rig's banks (widget_bake.py) still do,
so `simulate` stays for them.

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


# F L lanes at most, three timers each (the review's W-7, 20 November 2026: 120 until then): sequence A's 100 lanes and 300
# timers, the most any build has drawn on a phone (TestFlight 1980.2), so nothing longer is baked before a phone has shown that
# WidgetKit draws it (WidgetCore's `DrawnFigureSequenceLanes.maxLanes`).
SEQUENCE_MAX_LANES = 100


def check_sequence_plan(fps: int, seconds: int) -> None:
    """A relay sequence's plan is playable: L at least 2 and dividing 60 (the seconds field wraps at 60; one second is no
    pulse), F at least 3 (a window, 2/F s, inside one second) and a whole number of the simulation's ticks a frame, at most
    `SEQUENCE_MAX_LANES` lanes (F L)."""
    if not isinstance(seconds, int) or seconds < 2 or 60 % seconds:
        raise ValueError(f"a sequence of {seconds} s: L must divide 60 and be at least 2 (2, 3, 4, 5, 6, 10, 12, 15, 20, 30, 60)")
    if not isinstance(fps, int) or fps < 3 or TICK % fps:
        raise ValueError(f"a sequence at {fps} fps: F must be at least 3 and divide {TICK}")
    if fps * seconds > SEQUENCE_MAX_LANES:
        raise ValueError(f"a sequence of {seconds} s at {fps} fps needs {fps * seconds} lanes; at most {SEQUENCE_MAX_LANES}")


def sequence_frames_of_font(lane: int, fps: int, seconds: int) -> list[int]:
    """The two frames lane `lane`'s font holds: the one before its own (drawn until its picture timer turns, at lane / F) and
    its own (drawn from then on)."""
    check_sequence_plan(fps, seconds)
    return [(lane - 1) % (fps * seconds), lane]


def sequence_glyph_for_seconds(seconds_value: int, seconds: int) -> int | None:
    """The picture (index into sequence_frames_of_font) a lane's font shows for its timer's seconds value: 0 (the frame before
    the lane's own) for L - 1 mod L, 1 (its own) for 0 mod L, None (nothing) for every other value."""
    rest = seconds_value % seconds
    return 1 if rest == 0 else 0 if rest == seconds - 1 else None


def pulse_seconds(seconds_value: int, seconds: int) -> bool:
    """The pulse shutter of period L: the em square for seconds values 0 mod L, nothing otherwise."""
    return seconds_value % seconds == 0


def sequence_dates(lane: int, fps: int) -> tuple[int, int, int]:
    """Lane `lane`'s three timer dates after R, in ticks: its picture (lane / F), the shutter that opens it ((lane - 1) / F)
    and the shutter that closes it ((lane + 1) / F - 1 s)."""
    step = TICK // fps
    return lane * step, (lane - 1) * step, (lane + 1) * step - TICK


def picture_digest(data: bytes) -> str:
    return hashlib.sha256(data).hexdigest()[:16]


def placed_picture_digest(data: bytes, x: int, y: int) -> str:
    """A picture's digest with its place in the glyph: the PNG's alone at the corner (every loop's, the rig bake's), the PNG's
    and its place otherwise (a sequence's pictures are cropped to their ink, drawn_bake.crop_picture)."""
    return picture_digest(data) if (x, y) == (0, 0) else picture_digest(data + f"@{x},{y}".encode())


IMAGE = re.compile(r'<image x="([0-9.]+)" y="([0-9.]+)" width="([0-9.]+)" height="([0-9.]+)"')
# The digits' glyph names (font_builder's DIGIT_NAMES), 0 to 9.
DIGITS = ("zero", "one", "two", "three", "four", "five", "six", "seven", "eight", "nine")


def ligatures(font) -> dict[tuple[str, str], str]:
    """A timer font's `liga` rules (fontTools TTFont): (first glyph, second glyph) -> the ligature's glyph."""
    found = {}
    for subtable in (s for lookup in font["GSUB"].table.LookupList.Lookup for s in lookup.SubTable):
        for first, ligs in subtable.ligatures.items():
            for lig in ligs:
                found[(first, lig.Component[0])] = lig.LigGlyph
    return found


def seconds_ligatures(font) -> dict[int, str]:
    """A timer font's ligatures for the seconds pairs: value (tens and ones digits, 00 to 99) -> the ligature's glyph."""
    return {DIGITS.index(a) * 10 + DIGITS.index(b): glyph for (a, b), glyph in ligatures(font).items()
            if a in DIGITS and b in DIGITS}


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
    table = {value: pictures.get(glyph) for value, glyph in seconds_ligatures(font).items()}
    if sorted(table) != list(range(60)):
        raise ValueError(f"{path.name}: the ligatures cover {len(table)} of the 60 seconds pairs")
    return {"seconds": [table[s] for s in range(60)], "postScriptName": font["name"].getDebugName(6)}


def read_pictures(path: Path) -> dict:
    """A picture font's pictures as the widget draws them: placed digest (read_font's) -> the tile-sized RGBA array (uint8) with
    the glyph's PNG at its place, the rest clear. Needs Pillow."""
    import io

    from fontTools.ttLib import TTFont
    from PIL import Image
    font = TTFont(path)
    width = font["hmtx"][font.getGlyphOrder()[0]][0]
    height = font["head"].unitsPerEm
    pictures = {}
    if "SVG " in font:
        for document, _, _ in font["SVG "].docList:
            if isinstance(document, bytes):
                document = document.decode("utf-8")
            data = base64.b64decode(re.search(r"base64,([A-Za-z0-9+/=]+)", document).group(1))
            place = IMAGE.search(document)
            x, y = (int(float(place.group(1))), int(float(place.group(2)))) if place else (0, 0)
            picture = Image.open(io.BytesIO(data)).convert("RGBA")
            tile = Image.new("RGBA", (max(width, x + picture.width), max(height, y + picture.height)), (0, 0, 0, 0))
            tile.paste(picture, (x, y))
            pictures[placed_picture_digest(data, x, y)] = np.asarray(tile, np.uint8)
    return pictures


# The skies a picture is laid on to compare copies (drawn_bake.py's SKIES: the widget's light and dark skies).
COPY_SKIES = ((0xDC, 0xE6, 0xEE), (0x1E, 0x2A, 0x3C))


def laid(picture: np.ndarray, sky, copies: int) -> np.ndarray:
    """`copies` copies of `picture` (RGBA uint8) laid on a sky of colour `sky`, composited in float with one rounding."""
    rgba = picture.astype(np.float32) / 255
    colour, alpha = rgba[..., :3], rgba[..., 3:4]
    out = np.broadcast_to(np.asarray(sky, np.float32) / 255, colour.shape).copy()
    for _ in range(copies):
        out = colour * alpha + out * (1 - alpha)
    return np.clip(np.rint(out * 255), 0, 255).astype(np.int16)


def copies_alike(pictures: dict) -> dict:
    """Whether one, two and three copies of every picture give the same pixels (23 November 2026: the pictures' alpha is binary
    and dithered, drawn_bake.py `dither`): a moment when a late timer leaves one lane drawing the frame due, or three, then
    looks exactly like the moments when two do. Until then the pictures were baked for two copies, and one or three flashed
    lighter or darker at every partly transparent pixel."""
    worst = 0
    for picture in pictures.values():
        for sky in COPY_SKIES:
            two = laid(picture, sky, 2)
            worst = max(worst, int(np.abs(laid(picture, sky, 1) - two).max()), int(np.abs(laid(picture, sky, 3) - two).max()))
    return {"pictures": len(pictures), "oneOrThreeVsTwoMaxDelta": worst, "identical": worst == 0}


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


# The lags a relay sequence is played with (`simulate_sequence`): every timer's every change of value (at its date plus a whole
# number of seconds) comes late by up to the bound, each change on its own. Random ones (uniform in [0, bound], or each change
# either on time or a whole bound late), and patterns aimed at each way the lanes could fail: the shutters that open a lane
# late and those that close one on time (a moment with no lane), the closing ones late (a frame lingering), the pictures late
# or on time against late shutters (a lane's frame change), and every timer of every other lane late.
LAG_PATTERNS = ("opensLate", "closesLate", "picturesLate", "shuttersLate", "alternateLanes")
LAG_RANDOM = ("uniform", "extreme")
# Early changes (the review's B-11, 20 November 2026): every change of every timer up to EARLY_MS early (the system rounding a
# date, floating-point error), alone and mixed with lateness up to the bound less those EARLY_MS (a lane closing early and the
# next opening late share the one frame the windows overlap by). A frame shown that early is the next one, for at
# most that long: counted (`msWithNextFrame`), not a failure; a moment with no lane, or any other frame, is one.
EARLY_MS = 5
LAG_EARLY = ("early", "earlyOrLate")
# What the simulation does not model (said in its result): iOS's own rounding of a timer's date, the display's refresh and
# render passes, a timer that stops for longer than a frame (the widget off screen, the system throttling it), and the change
# from one timeline entry to the next (the lanes' dates do not change within a day, DrawnFigureSequenceLanes.reference, so
# every timer goes on as it was; whether WidgetKit redraws them all at once is the phone's to show).
NOT_MODELLED = ("iOS's rounding of a timer's date", "display refresh and render passes",
                "a timer stopped for longer than a frame (off screen, throttled)",
                "the change from one timeline entry to the next")


def lag_table(mode: str, role: str, lane: int, size: int, bound: int, rng) -> np.ndarray:
    """The lateness (ticks) of `size` successive changes of one timer (`role`: picture, opens or closes) of lane `lane`."""
    if mode == "uniform":
        return rng.integers(0, bound + 1, size)
    if mode == "extreme":
        return rng.choice(np.array([0, bound]), size)
    early = EARLY_MS * TICK // 1000
    if mode == "early":
        return -rng.integers(0, early + 1, size)
    if mode == "earlyOrLate":
        return rng.integers(-early, bound - early + 1, size)      # a frame in all: late at most the bound less that
    late = {"opensLate": role == "opens", "closesLate": role == "closes", "picturesLate": role == "picture",
            "shuttersLate": role != "picture", "alternateLanes": lane % 2 == 0}[mode]
    return np.full(size, bound if late else 0, dtype=np.int64)


def simulate_sequence(fonts: list[dict], frame_digests: list[str], fps: int, seconds: int, pulse: list[bool],
                      play_seconds: int | None = None, lag_ms: float | None = None, seeds: int = 3,
                      pictures: dict | None = None) -> dict:
    """Plays a relay sequence's F L fonts (read_font(), lane order) and its pulse shutter (`pulse`: for each seconds value 0..59,
    whether the font draws its square; `read_pulse`) at 1 ms steps: every lane's two shutters and its picture timer.

    On time, from a minute after R (a whole minute) for `play_seconds` (by default two whole sequences and at least 64 s, so the
    seconds field's wrap at 60 is crossed): the milliseconds with anything but the frame due, with no lane, how many lanes draw
    at once (two at every moment), how long each frame shows (1/F s, to the millisecond), whether the frames come in order, and
    what happens in the first 2 ms after every frame change and every minute.

    Late, across a minute's wrap, two sequences and two seconds long: every change of every timer late by up to the bound
    (`lag_ms`, by default one frame, 1000 / F ms), each on its own (`LAG_RANDOM` with `seeds` seeds each, and `LAG_PATTERNS`):
    the milliseconds with no lane, with a frame other than the one due or the one before it, and with two different pictures
    (the frame due and the one before it, both). Then once more at one and a half times the bound, to show it is the bound.

    `pictures` (read_pictures() of the fonts, 23 November 2026): the copies a moment lays on each other then give the same pixels
    whatever their number (`copies_alike`): the late runs' moments with one lane drawing, or three, look like those with two
    (their share is reported), and the result is not ok unless they do."""
    check_sequence_plan(fps, seconds)
    count_frames = fps * seconds
    if len(fonts) != count_frames:
        raise ValueError(f"{len(fonts)} fonts for {count_frames} lanes")
    if len(pulse) != 60:
        raise ValueError(f"a pulse of {len(pulse)} seconds values")
    R = 1_800_000_000 * TICK
    codes = {d: n for n, d in enumerate(dict.fromkeys(frame_digests))}
    frame_code = np.array([codes[d] for d in frame_digests])
    tables = [np.array([codes.get(d, -1) if d is not None else -2 for d in font["seconds"]]) for font in fonts]
    square = np.array([bool(p) for p in pulse])
    bound = TICK // fps if lag_ms is None else int(round(lag_ms * TICK / 1000))

    def play(ms, mode=None, late_bound=0, rng=None):
        due = ((ms - R) * fps // TICK) % count_frames
        due_code, before_code = frame_code[due], frame_code[(due - 1) % count_frames]
        next_code = frame_code[(due + 1) % count_frames]
        drawing = np.zeros(ms.shape, dtype=np.int64)
        any_due = np.zeros(ms.shape, dtype=bool)
        any_other = np.zeros(ms.shape, dtype=bool)
        wrong = np.zeros(ms.shape, dtype=bool)
        ahead = np.zeros(ms.shape, dtype=bool)
        for lane in range(count_frames):
            def value(offset, role):
                elapsed = ms - (R + offset)
                k = elapsed // TICK
                if mode is None:
                    return k % 60
                # A positive lag: the change at k seconds comes that late; a negative one, that early.
                lag = lag_table(mode, role, lane, int(k[-1] - k[0]) + 2, late_bound, rng)
                into = elapsed - k * TICK
                late = lag[k - k[0]]
                early = lag[k - k[0] + 1]
                return (k - ((late > 0) & (into < late)) + ((early < 0) & (into >= TICK + early))) % 60
            picture, opens, closes = sequence_dates(lane, fps)
            code = tables[lane][value(picture, "picture")]
            shows = square[value(opens, "opens")] & square[value(closes, "closes")] & (code != -2)
            drawing += shows
            any_due |= shows & (code == due_code)
            any_other |= shows & (code != due_code)
            is_next = (code == next_code) & (code != due_code) & (code != before_code)
            ahead |= shows & is_next
            wrong |= shows & (code != due_code) & (code != before_code) & ~is_next
        if mode not in LAG_EARLY:
            wrong |= ahead                     # only an early change may show the next frame
        return drawing, any_due, any_other, wrong, due, ahead

    play_for = play_seconds or max(2 * seconds, 64)
    ms = R + 60 * TICK + np.arange(play_for * 1000) * (TICK // 1000)
    drawing, any_due, any_other, _, frame_index, _ = play(ms)
    off = any_other | ~any_due
    bounds = np.concatenate([[0], np.flatnonzero(np.diff(frame_index)) + 1, [len(ms)]])
    lengths = np.diff(bounds)[1:-1]
    order = frame_index[bounds[:-1]]
    whole = 1000 / fps
    edge = (TICK // 1000) * 2
    change = ((ms - R) % (TICK // fps)) < edge
    wrap = ((ms - R) % (60 * TICK)) < edge
    result = {
        "scheme": "relay-sequence", "fps": fps, "seconds": seconds, "lanes": count_frames, "playedSeconds": play_for,
        "msWithWrongFrame": int(off.sum()), "msWithNoLane": int((drawing == 0).sum()),
        "lanesDrawing": [int(drawing.min()), int(drawing.max())],
        "framesSeen": len(set(int(x) for x in np.unique(frame_index[~off]))), "framesInSequence": count_frames,
        "runMs": [int(lengths.min()), int(lengths.max())] if len(lengths) else None, "runMsExpected": round(whole, 3),
        "framesInOrder": bool((np.diff(order) % count_frames == 1).all()),
        "atFrameChanges": {"ms": int(change.sum()), "wrongOrNotTwoLanes": int((off[change] | (drawing[change] != 2)).sum())},
        "atSixtySecondWrap": {"ms": int(wrap.sum()), "wrongOrNotTwoLanes": int((off[wrap] | (drawing[wrap] != 2)).sum())},
    }
    runs_ok = result["runMs"] is not None and math.floor(whole) <= result["runMs"][0] <= result["runMs"][1] <= math.ceil(whole)
    on_time_ok = (result["msWithWrongFrame"] == 0 and result["msWithNoLane"] == 0 and result["lanesDrawing"] == [2, 2]
                  and result["framesSeen"] == count_frames and runs_ok and result["framesInOrder"]
                  and result["atSixtySecondWrap"]["ms"] > 0 and result["atSixtySecondWrap"]["wrongOrNotTwoLanes"] == 0
                  and result["atFrameChanges"]["wrongOrNotTwoLanes"] == 0)

    start = R + 120 * TICK - (seconds + 1) * TICK
    late_ms = start + np.arange((2 * seconds + 2) * 1000) * (TICK // 1000)

    def late_run(mode, seed, late_bound):
        drawing, any_due, any_other, wrong, _, ahead = play(late_ms, mode, late_bound, np.random.default_rng(seed))
        return {"mode": mode, "seed": seed, "msWithNoLane": int((drawing == 0).sum()), "msWithWrongFrame": int(wrong.sum()),
                "msWithTwoPictures": int((any_due & any_other).sum()), "lanesDrawing": [int(drawing.min()), int(drawing.max())],
                "msWithOneLane": int((drawing == 1).sum()), "msWithThreeOrMore": int((drawing >= 3).sum()),
                "msWithNextFrame": int(ahead.sum())}

    runs = [late_run(mode, seed, bound) for mode in LAG_RANDOM for seed in range(seeds)]
    runs += [late_run(mode, None, bound) for mode in LAG_PATTERNS]
    early_runs = [late_run(mode, seed, bound) for mode in LAG_EARLY for seed in range(seeds)]
    beyond = [late_run(mode, 0, bound * 3 // 2) for mode in ("extreme", "opensLate", "closesLate")]
    samples = len(late_ms)
    # One lane drawing (a picture alone) and three are reported; with `pictures` they are shown to look like two (`copies_alike`:
    # the dithered pictures since 23 November 2026; before, a lone copy was lighter at the edges and three darker, the review's
    # B-10); more than three lanes, or none, fails.
    result["late"] = {
        "boundMs": round(bound * 1000 / TICK, 3), "msPerRun": samples, "runs": runs,
        "msWithNoLane": sum(r["msWithNoLane"] for r in runs), "msWithWrongFrame": sum(r["msWithWrongFrame"] for r in runs),
        "twoPicturesShareMax": round(max(r["msWithTwoPictures"] for r in runs) / samples, 4),
        "oneLaneShareMax": round(max(r["msWithOneLane"] for r in runs) / samples, 4),
        "threeLanesShareMax": round(max(r["msWithThreeOrMore"] for r in runs) / samples, 4),
        "lanesDrawing": [min(r["lanesDrawing"][0] for r in runs), max(r["lanesDrawing"][1] for r in runs)],
        "early": {"earlyMs": EARLY_MS, "runs": early_runs,
                  "msWithNoLane": sum(r["msWithNoLane"] for r in early_runs),
                  "msWithWrongFrame": sum(r["msWithWrongFrame"] for r in early_runs),
                  "msWithNextFrameMax": max(r["msWithNextFrame"] for r in early_runs)},
        "notModelled": list(NOT_MODELLED),
        "beyondBound": {"boundMs": round((bound * 3 // 2) * 1000 / TICK, 3),
                        "msWithNoLaneOrWrongFrame": sum(r["msWithNoLane"] + r["msWithWrongFrame"] for r in beyond),
                        "runs": beyond},
    }
    late = result["late"]
    copies_ok = True
    if pictures is not None:
        result["copies"] = dict(copies_alike(pictures), note="one, two or three copies of a picture laid on the light and the "
                                "dark sky: the moments a late timer leaves one lane or three drawing the same frame look as two do")
        copies_ok = result["copies"]["identical"] and result["copies"]["pictures"] > 0
    result["ok"] = bool(on_time_ok and late["msWithNoLane"] == 0 and late["msWithWrongFrame"] == 0 and late["lanesDrawing"][1] <= 3
                        and late["early"]["msWithNoLane"] == 0 and late["early"]["msWithWrongFrame"] == 0 and copies_ok)
    return result


def read_pulse(path: Path) -> list[bool]:
    """A shutter font's table: for each seconds value 0..59, whether its ligature draws a picture or an outline (the square)."""
    from fontTools.ttLib import TTFont
    font = TTFont(path)
    glyf = font["glyf"]
    table = {value: getattr(glyf[glyph], "numberOfContours", 0) not in (0, None)
             for value, glyph in seconds_ligatures(font).items()}
    if sorted(table) != list(range(60)):
        raise ValueError(f"{path.name}: the ligatures cover {len(table)} of the 60 seconds pairs")
    return [table[s] for s in range(60)]


def timer_text(elapsed: int) -> str:
    """What `Text(date, style: .timer)` draws for a date `elapsed` whole seconds past: M:SS under an hour, H:MM:SS from then."""
    hours, rest = divmod(elapsed, 3600)
    minutes, secs = divmod(rest, 60)
    return f"{hours}:{minutes:02d}:{secs:02d}" if hours else f"{minutes}:{secs:02d}"


def check_timer_tail(path: Path, hours: int = 3, sampled_hours: int = 50) -> dict:
    """The minutes field never reaches the widget's slot (the box of the line's last glyph): every glyph of the font advances
    the same width and has no outline, every picture lies inside its glyph's advance and is one em high, no digit, colon or
    space draws a picture, and for every timer value from 0 to `hours` hours (then every 7 s to `sampled_hours` and every 997 s
    to 1,000 hours: the lanes count from the start of the day, and a widget may stay on screen for days without a reload) the
    line's last glyph after the font's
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
    rules = ligatures(font)
    cmap = font.getBestCmap()
    wrong = longest = 0
    values = list(range(hours * 3600 + 1)) + list(range(hours * 3600 + 7, sampled_hours * 3600 + 1, 7))
    # Sparsely on to 1,000 hours (20 November 2026, the review's W-20): an entry the widget keeps on screen (a placeholder's
    # timeline is never reloaded) counts on from its day's start; three-digit hours still end in the seconds pair.
    values += list(range(sampled_hours * 3600 + 997, 1000 * 3600 + 1, 997))
    for elapsed in values:
        glyphs = [cmap[ord(c)] for c in timer_text(elapsed)]
        run, i = [], 0
        while i < len(glyphs):                   # the liga lookup: left to right, a digit pair at a time
            pair = tuple(glyphs[i:i + 2])
            if pair in rules:
                run.append(rules[pair])
                i += 2
            else:
                run.append(glyphs[i])
                i += 1
        secs = elapsed % 60
        if run[-1] != rules.get((DIGITS[secs // 10], DIGITS[secs % 10])):
            wrong += 1
        longest = max(longest, len(run))
    if wrong:
        problems.append(f"{wrong} timer value(s) whose last glyph is not their seconds pair's picture")
    if longest > 9:
        problems.append(f"a timer line of {longest} glyphs: the widget lays it out in 9 slots")
    return {"advanceUnits": advance, "unitsPerEm": upem, "timerValuesChecked": len(values), "longestLineGlyphs": longest,
            "problems": problems, "ok": not problems}


# MARK: - Cycles: a minute that rests and acts (2 December 2026)
#
# Roger, 2 December 2026 ("主要是现在把微静的很僵硬的动态问题改掉"): sitting or standing, the figure played a one- or two-second
# loop for hours, which looks stiff. A cycle is a whole minute at F frames a second (600 frames at 10): the figure holds one
# picture most of the minute and acts now and then. On relay lanes alone that is 600 lanes, six times the most a phone has drawn
# (SEQUENCE_MAX_LANES). So a run of frames that all show one picture (a hold) is played on hold lanes, and only the frames
# around a change on relay lanes:
#
# - A hold lane draws one picture, a plain text in a picture font (no timer: nothing for the system to redraw), over a window
#   [o/F, c/F) of every minute: its two shutters are window fonts, a square for the WINDOW_SECONDS seconds values 0 ..
#   WINDOW_SECONDS - 1 (`window_seconds`) and nothing for the others, counting from R + o/F (the square appears at o/F) and
#   R + c/F - WINDOW_SECONDS (it disappears at c/F). Their squares overlap exactly on [o/F, c/F); every other edge of either
#   lies at least HOLD_MARGIN_SECONDS away from the window (the window is at most WINDOW_SECONDS - HOLD_MARGIN_SECONDS long and
#   at least HOLD_MARGIN_SECONDS), so only the window's own two edges depend on a timer being on time, as a relay lane's do.
# - A hold [a, b) (frames a .. b - 1 one picture P, a run of at least HOLD_MIN_SECONDS) keeps the relay lanes a (the frame
#   before, then P: its picture turns at a/F) and b (P, then the frame after: it turns at b/F) and drops the relay lanes
#   a + 1 .. b - 1, whose two frames are both P. Two layers of hold lanes take their place: layer A over [a, b - 1) and
#   layer B over [a + 1, b), each cut where it is longer than a hold lane's window may be, the two layers' cuts half a piece
#   apart (`hold_windows`). So every moment of the hold has exactly two lanes drawing P on time, as every moment of a relay
#   sequence has two lanes drawing the frame due; at the hold's first frame lane a and layer A, at its last layer B and lane
#   b; and every change of lane within a layer happens while the other layer spans it.
# - The relay lanes are ordinary relay lanes of period 60 (the pulse of period 60: a square for the seconds value 0), their
#   pictures packed in chain fonts (`cycle_plan`). A relay lane at value v reads v - 1 (the frame before its own) and v (its
#   own), its picture timer counting from R + i/F - v, so it turns from v - 1 to v at i/F; its font draws v + 1 as its own
#   too, so a lane's timer shows only its two frames from a second before its window to a second after it (a picture not
#   redrawn while hidden is still the right one). Consecutive lanes share one font, the next lane at v + 2 reading v + 1 as
#   its frame before (the previous lane's own, across a hold too: lane b's frame before is P, lane a's own), so lane c of a
#   chain reads 2c and 2c + 1 and each picture is stored once a font, not twice as one font a lane stores it. Lanes with the
#   same two pictures share one place (3 December 2026): a move played twice in a cycle is stored once. A lane whose
#   frame before is not the previous place's own starts after a gap (its frame before at v - 1, a value no lane reads as its
#   own). CHAIN_LANES places a font of a minute when every one chains (values 0 .. 2n at most 59).
# The relay invariant holds everywhere, the hold's edges included: at every moment two lanes draw the frame due on time, and
# with every timer change up to one frame late (or EARLY_MS early), each on its own, no moment is without a lane and none shows
# a picture but the one due or the one before it (`simulate_cycle`).
#
# A cycle's period (the night of 2 to 3 December 2026; Roger: the figure should change every few seconds,
# "动作每隔几秒都要变两下"): any of CYCLE_PERIODS, not only the minute. Every lane opens once a period, so a shorter period plays
# the same lanes more often: the about 9 s of motion that 100 lanes allow is 45 % of a 20 s cycle and 15 % of a minute.
# Everything above holds with "the period" for "the minute": the pulse is of the period (a square for the seconds values 0 mod
# P), the window shutter's square is half the period (`window_square`: values s with s mod P < P/2), a chain font's pattern is P
# values long and repeats over the 60 (`chain_lanes` lanes a font), and the cycle starts at second 0 of every minute, so at
# every multiple of P.

CYCLE_SECONDS = 60
# The periods a cycle may have: divisors of 60 (a lane's timer meets its window at the same seconds values every period) whose
# window shutter's square, half the period, leaves windows of several seconds.
CYCLE_PERIODS = (20, 30, 60)
# The hold lanes' window shutter of a minute: a square for this many consecutive seconds values (0 .. WINDOW_SECONDS - 1).
WINDOW_SECONDS = 30
# Every shutter edge but a window's own two lies at least this far (seconds) from it: a hold lane's window is at least this long
# and at most the window shutter's square less this.
HOLD_MARGIN_SECONDS = 1
# A minute's chain font's places when every one chains: place c reads 2c and 2c + 1, and 2c + 2 is its own frame again, so n
# places read 0 .. 2n <= 59.
CHAIN_LANES = 29


def window_square(seconds: int = CYCLE_SECONDS) -> int:
    """The window shutter's square for a cycle of `seconds`: half the period (30 for a minute, 10 for 20 s). The opening and the
    closing shutter of a window w then never both show outside it (2 k <= P + w), and every edge but the window's own lies at
    least HOLD_MARGIN_SECONDS from it."""
    return seconds // 2


def chain_lanes(seconds: int = CYCLE_SECONDS) -> int:
    """A chain font's places in a cycle of `seconds` when every one chains: n places read the values 0 .. 2n of its pattern of
    `seconds` values (fewer after a gap; every lane with the same two pictures shares one place)."""
    return (seconds - 1) // 2


def window_seconds(seconds_value: int, square: int = WINDOW_SECONDS, period: int = CYCLE_SECONDS) -> bool:
    """A window shutter: the em square for the seconds values s with s mod `period` in 0 .. square - 1, nothing otherwise (a
    pulse of period P is the window of one second)."""
    return seconds_value % period < square


def hold_window_frames(fps: int, seconds: int = CYCLE_SECONDS) -> tuple[int, int]:
    """The shortest and the longest window a hold lane may have in a cycle of `seconds`, in frames at `fps`."""
    return HOLD_MARGIN_SECONDS * fps, (window_square(seconds) - HOLD_MARGIN_SECONDS) * fps


def hold_min_frames(fps: int) -> int:
    """The shortest run of one picture played on hold lanes: its two layers are one frame shorter than the run."""
    return hold_window_frames(fps)[0] + 1


def cycle_holds(codes: list, fps: int) -> list[tuple[int, int]]:
    """The holds of a cycle whose frame f shows picture codes[f]: every maximal run of one picture at least `hold_min_frames`
    long, as (a, b), 0 <= a < N, b - a its length (b past N for a run across the minute's end). A cycle of one picture is no
    cycle (a still is drawn as a still)."""
    count = len(codes)
    starts = [f for f in range(count) if codes[f] != codes[f - 1]]
    if not starts:
        raise ValueError("a cycle of one picture: nothing changes, so nothing plays")
    runs = [(start, starts[(j + 1) % len(starts)] + (count if j + 1 == len(starts) else 0)) for j, start in enumerate(starts)]
    return [(a, b) for a, b in runs if b - a >= hold_min_frames(fps)]


def hold_windows(a: int, b: int, fps: int, seconds: int = CYCLE_SECONDS) -> tuple[list, list]:
    """The hold [a, b)'s hold lanes in a cycle of `seconds`: layer A over [a, b - 1) and layer B over [a + 1, b), each a list
    of windows (opens, closes) in frames. A layer longer than a hold lane's window may be is cut into n pieces of about its length
    over n; layer B's cuts lie half a piece from layer A's, so a change of lane in one layer always happens while the other spans
    it."""
    span = b - a - 1
    shortest, longest = hold_window_frames(fps, seconds)
    pieces = -(-span // longest)
    if pieces <= 1:
        layer_a, layer_b = [(a, b - 1)], [(a + 1, b)]
    else:
        cuts_a = [a + (2 * j * span + pieces) // (2 * pieces) for j in range(1, pieces)]
        cuts_b = [a + 1 + ((2 * j - 1) * span + pieces) // (2 * pieces) for j in range(1, pieces + 1)]
        layer_a = list(zip([a] + cuts_a, cuts_a + [b - 1]))
        layer_b = list(zip([a + 1] + cuts_b, cuts_b + [b]))
    for opens, closes in layer_a + layer_b:
        if not shortest <= closes - opens <= longest:
            raise ValueError(f"a hold lane over frames [{opens}, {closes}): {closes - opens} frames, not {shortest} to {longest}")
    return layer_a, layer_b


def cycle_plan(codes: list, fps: int, max_lanes: int = SEQUENCE_MAX_LANES, seconds: int = CYCLE_SECONDS) -> dict:
    """The lanes of a cycle of `seconds` (one of CYCLE_PERIODS) at `fps` whose frame f shows picture codes[f] (any hashable
    picture keys): its holds (`cycle_holds`), their hold lanes (`hold_windows`), the relay lanes of every other frame, and the
    chain fonts (lists of 60 entries: the picture each seconds value draws, None for nothing; a pattern of `seconds` values
    repeated). A relay lane is {"frame": i, "font": f, "value": v}: open [(i - 1)/F, (i + 1)/F) of every period, its picture
    turning from font f's value v - 1 to v at i/F, and f's value v + 1 its own picture too; a hold lane is {"opens": o,
    "closes": c, "font": f, "value": v}: open [o/F, c/F) of every period (c past N for a window across the period's end),
    drawing font f's value v. The relay lanes take their places in order from the end of the longest hold, so a hold's picture
    is the own frame of the relay lane at its first frame; a lane whose two pictures (the frame before, its own) an earlier
    lane has already takes that lane's place, so a move played twice is stored once. Raises ValueError for a plan the lanes
    cannot play (more than `max_lanes` lanes)."""
    if seconds not in CYCLE_PERIODS:
        raise ValueError(f"a cycle of {seconds} s: its period is one of {CYCLE_PERIODS}")
    count = seconds * fps
    if len(codes) != count:
        raise ValueError(f"{len(codes)} frames, not {count} ({seconds} s at {fps} fps)")
    if not isinstance(fps, int) or fps < 3 or TICK % fps:
        raise ValueError(f"a cycle at {fps} fps: F must be at least 3 and divide {TICK}")
    holds = cycle_holds(codes, fps)
    inside = {f % count for a, b in holds for f in range(a + 1, b)}
    start = max(holds, key=lambda hold: (hold[1] - hold[0], -hold[0]))[1] % count if holds else 0
    order = sorted((f for f in range(count) if f not in inside), key=lambda f: (f - start) % count)
    patterns, relays, places, end = [], [], {}, None
    for frame in order:
        pair = (codes[(frame - 1) % count], codes[frame])
        if pair not in places:
            # The next value of this font: chained (its frame before the last place's own, at `end`), else after a gap; the
            # first of a new font where its own's second value would pass the pattern.
            value = None if end is None else end + (1 if patterns[-1][end] == pair[0] else 2)
            if value is None or value + 1 >= seconds:
                patterns.append([None] * seconds)
                value = 1
            patterns[-1][value - 1] = pair[0]
            patterns[-1][value] = patterns[-1][value + 1] = pair[1]
            places[pair], end = (len(patterns) - 1, value), value + 1
        font, value = places[pair]
        relays.append({"frame": frame, "font": font, "value": value})
    fonts = [[pattern[s % seconds] for s in range(60)] for pattern in patterns]
    own = {relay["frame"]: relay for relay in relays}
    hold_lanes = []
    for a, b in holds:
        first = own[a % count]
        for layer in hold_windows(a, b, fps, seconds):
            for opens, closes in layer:
                base = opens - opens % count
                hold_lanes.append({"opens": opens - base, "closes": closes - base, "font": first["font"], "value": first["value"]})
    lanes_count = len(relays) + len(hold_lanes)
    if lanes_count > max_lanes:
        raise ValueError(f"{len(relays)} relay and {len(hold_lanes)} hold lanes: more than {max_lanes}")
    return {"fps": fps, "seconds": seconds, "frames": count, "score": list(codes), "holdRuns": holds, "fonts": fonts,
            "relays": sorted(relays, key=lambda r: r["frame"]), "holds": hold_lanes, "lanes": lanes_count}


def cycle_dates(plan: dict) -> list[dict]:
    """Every lane's timers, in ticks after R: a relay lane's picture timer (i/F - v s: it turns from v - 1 to v at i/F) and its
    pulse shutters ((i - 1)/F and (i + 1)/F - 1 s); a hold lane's static value and its window shutters (o/F and c/F - k s, k
    the window shutter's square, `window_square` of the period). The relay lanes first, in frame order, then the hold lanes."""
    step = TICK // plan["fps"]
    square = window_square(plan.get("seconds", CYCLE_SECONDS))
    dates = [{"kind": "relay", "font": r["font"], "picture": r["frame"] * step - r["value"] * TICK,
              "opens": (r["frame"] - 1) * step, "closes": (r["frame"] + 1) * step - TICK, "square": 1}
             for r in plan["relays"]]
    dates += [{"kind": "hold", "font": h["font"], "value": h["value"], "opens": h["opens"] * step,
               "closes": h["closes"] * step - square * TICK, "square": square} for h in plan["holds"]]
    return dates


def simulate_cycle(plan: dict, fonts: list[dict], digests: list[str], pulse: list[bool], window: list[bool],
                   lag_ms: float | None = None, seeds: int = 3, pictures: dict | None = None) -> dict:
    """Plays a cycle's lanes (`cycle_plan`) on its fonts (read_font() of each chain font, the plan's order), its pulse of its
    period (`pulse`: for each seconds value, the square or not; read_pulse) and its window shutter (`window`), at 1 ms steps:
    `digests[k]` is the picture of code k, the plan's score the code of each frame.

    On time, two whole minutes from a minute after R (so the minute's wrap is crossed twice, and every period of it): the
    milliseconds with anything but the picture due, with no lane, how many lanes draw at once (two at every moment), and what
    happens in the first 2 ms after every frame change and at every hold lane's two edges.

    Late, over a whole minute and two seconds across the minute's wrap: every change of every timer late by up to the bound
    (`lag_ms`, by default one frame), each on its own (`LAG_RANDOM` with `seeds` seeds each, and `LAG_PATTERNS`), and up to
    EARLY_MS early: the milliseconds with no lane and with a picture other than the one due or the one before it; then once more
    at one and a half times the bound, where the relay lanes fail. `pictures` (read_pictures() of the fonts): one, two or three
    copies of every picture give the same pixels (`copies_alike`)."""
    fps, count = plan["fps"], plan["frames"]
    if len(pulse) != 60 or len(window) != 60:
        raise ValueError("a shutter of 60 seconds values each")
    R = 1_800_000_000 * TICK
    codes = {d: n for n, d in enumerate(digests)}
    score = np.array([int(c) for c in plan["score"]])
    tables = [np.array([codes.get(d, -1) if d is not None else -2 for d in font["seconds"]]) for font in fonts]
    squares = {1: np.array([bool(p) for p in pulse]),
               window_square(plan.get("seconds", CYCLE_SECONDS)): np.array([bool(w) for w in window])}
    timers = cycle_dates(plan)
    bound = TICK // fps if lag_ms is None else int(round(lag_ms * TICK / 1000))

    def play(ms, mode=None, late_bound=0, rng=None):
        due = ((ms - R) * fps // TICK) % count
        due_code, before_code, next_code = score[due], score[(due - 1) % count], score[(due + 1) % count]
        drawing = np.zeros(ms.shape, dtype=np.int64)
        any_due = np.zeros(ms.shape, dtype=bool)
        any_other = np.zeros(ms.shape, dtype=bool)
        wrong = np.zeros(ms.shape, dtype=bool)
        ahead = np.zeros(ms.shape, dtype=bool)
        for lane, timer in enumerate(timers):
            def value(offset, role):
                elapsed = ms - (R + offset)
                k = elapsed // TICK
                if mode is None:
                    return k % 60
                lag = lag_table(mode, role, lane, int(k[-1] - k[0]) + 2, late_bound, rng)
                into = elapsed - k * TICK
                late = lag[k - k[0]]
                early = lag[k - k[0] + 1]
                return (k - ((late > 0) & (into < late)) + ((early < 0) & (into >= TICK + early))) % 60
            table = tables[timer["font"]]
            code = table[value(timer["picture"], "picture")] if timer["kind"] == "relay" else np.full(ms.shape, table[timer["value"]])
            square = squares[timer["square"]]
            shows = square[value(timer["opens"], "opens")] & square[value(timer["closes"], "closes")] & (code != -2)
            drawing += shows
            any_due |= shows & (code == due_code)
            any_other |= shows & (code != due_code)
            is_next = (code == next_code) & (code != due_code) & (code != before_code)
            ahead |= shows & is_next
            wrong |= shows & (code != due_code) & (code != before_code) & ~is_next
        if mode not in LAG_EARLY:
            wrong |= ahead
        return drawing, any_due, any_other, wrong, ahead

    seconds = count // fps
    ms = R + 60 * TICK + np.arange(2 * CYCLE_SECONDS * 1000) * (TICK // 1000)
    drawing, any_due, any_other, _, _ = play(ms)
    off = any_other | ~any_due
    edge = (TICK // 1000) * 2
    change = ((ms - R) % (TICK // fps)) < edge
    hold_edges = np.zeros(ms.shape, dtype=bool)
    step = TICK // fps
    for hold in plan["holds"]:
        for frame in (hold["opens"], hold["closes"]):
            hold_edges |= ((ms - R - frame * step) % (seconds * TICK)) < edge
    shown = score[((ms - R) * fps // TICK) % count]
    result = {
        "scheme": "cycle", "fps": fps, "seconds": seconds, "frames": count, "relayLanes": len(plan["relays"]),
        "holdLanes": len(plan["holds"]), "timers": 3 * len(plan["relays"]) + 2 * len(plan["holds"]),
        "playedSeconds": 2 * CYCLE_SECONDS, "msWithWrongFrame": int(off.sum()), "msWithNoLane": int((drawing == 0).sum()),
        "lanesDrawing": [int(drawing.min()), int(drawing.max())],
        "picturesSeen": len(set(int(x) for x in np.unique(shown[~off]))), "pictures": len(set(score.tolist())),
        "atFrameChanges": {"ms": int(change.sum()), "wrongOrNotTwoLanes": int((off[change] | (drawing[change] != 2)).sum())},
        "atHoldEdges": {"ms": int(hold_edges.sum()), "wrongOrNotTwoLanes": int((off[hold_edges] | (drawing[hold_edges] != 2)).sum())},
    }
    on_time_ok = (result["msWithWrongFrame"] == 0 and result["msWithNoLane"] == 0 and result["lanesDrawing"] == [2, 2]
                  and result["picturesSeen"] == result["pictures"] and result["atFrameChanges"]["wrongOrNotTwoLanes"] == 0
                  and result["atHoldEdges"]["wrongOrNotTwoLanes"] == 0 and (result["atHoldEdges"]["ms"] > 0) == bool(plan["holds"]))

    late_ms = R + 120 * TICK - TICK + np.arange((CYCLE_SECONDS + 2) * 1000) * (TICK // 1000)

    def late_run(mode, seed, late_bound):
        drawing, any_due, any_other, wrong, ahead = play(late_ms, mode, late_bound, np.random.default_rng(seed))
        return {"mode": mode, "seed": seed, "msWithNoLane": int((drawing == 0).sum()), "msWithWrongFrame": int(wrong.sum()),
                "msWithTwoPictures": int((any_due & any_other).sum()), "lanesDrawing": [int(drawing.min()), int(drawing.max())],
                "msWithOneLane": int((drawing == 1).sum()), "msWithThreeOrMore": int((drawing >= 3).sum()),
                "msWithNextFrame": int(ahead.sum())}

    runs = [late_run(mode, seed, bound) for mode in LAG_RANDOM for seed in range(seeds)]
    runs += [late_run(mode, None, bound) for mode in LAG_PATTERNS]
    early_runs = [late_run(mode, seed, bound) for mode in LAG_EARLY for seed in range(seeds)]
    beyond = [late_run(mode, 0, bound * 3 // 2) for mode in ("extreme", "opensLate", "closesLate")]
    samples = len(late_ms)
    result["late"] = {
        "boundMs": round(bound * 1000 / TICK, 3), "msPerRun": samples, "runs": runs,
        "msWithNoLane": sum(r["msWithNoLane"] for r in runs), "msWithWrongFrame": sum(r["msWithWrongFrame"] for r in runs),
        "twoPicturesShareMax": round(max(r["msWithTwoPictures"] for r in runs) / samples, 4),
        "oneLaneShareMax": round(max(r["msWithOneLane"] for r in runs) / samples, 4),
        "threeLanesShareMax": round(max(r["msWithThreeOrMore"] for r in runs) / samples, 4),
        "lanesDrawing": [min(r["lanesDrawing"][0] for r in runs), max(r["lanesDrawing"][1] for r in runs)],
        "early": {"earlyMs": EARLY_MS, "runs": early_runs,
                  "msWithNoLane": sum(r["msWithNoLane"] for r in early_runs),
                  "msWithWrongFrame": sum(r["msWithWrongFrame"] for r in early_runs),
                  "msWithNextFrameMax": max(r["msWithNextFrame"] for r in early_runs)},
        "notModelled": list(NOT_MODELLED),
        "beyondBound": {"boundMs": round((bound * 3 // 2) * 1000 / TICK, 3),
                        "msWithNoLaneOrWrongFrame": sum(r["msWithNoLane"] + r["msWithWrongFrame"] for r in beyond),
                        "runs": beyond},
    }
    late = result["late"]
    copies_ok = True
    if pictures is not None:
        result["copies"] = dict(copies_alike(pictures), note="one, two or three copies of a picture laid on the light and the "
                                "dark sky: the moments a late timer leaves one lane or three drawing the same picture look as two do")
        copies_ok = result["copies"]["identical"] and result["copies"]["pictures"] > 0
    result["ok"] = bool(on_time_ok and late["msWithNoLane"] == 0 and late["msWithWrongFrame"] == 0 and late["lanesDrawing"][1] <= 3
                        and late["early"]["msWithNoLane"] == 0 and late["early"]["msWithWrongFrame"] == 0 and copies_ok)
    return result
