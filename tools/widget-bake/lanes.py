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


def picture_digest(data: bytes) -> str:
    return hashlib.sha256(data).hexdigest()[:16]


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
            for gid in range(start, end + 1):
                pictures[order[gid]] = picture_digest(data)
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
