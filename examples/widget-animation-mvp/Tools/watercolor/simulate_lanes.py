#!/usr/bin/env python3
"""Simulates the timer-text arithmetic of three lane schemes at 1 ms steps, without iOS (research, 2 November 2026).

A timer `Text(date, style: .timer)` for a past date shows floor(now - date) seconds; a font's `liga` rule turns the seconds pair
(that value mod 60) into a glyph. This script evaluates, for every millisecond of two minutes, which lanes are visible and which
frame the top-most visible lane draws, and checks the claims of docs/research/2026-11-02-widget-animation-limits.md:

  stack L      the MVP's stack (RunnerAnimation): lanes 0..59, lane i's picture timer at R + 1 + i/30, its shutter at R + i/30,
               lanes 30..59 under the extra gate at R - 1, lane 0 unmasked. Opaque pictures; the top-most open lane shows.
               L = 1 is the MVP (30 fonts, font i % 30). For an even L > 1, lane i uses font i (60 fonts) holding L / 2 glyphs,
               chosen by the seconds value s as ((s + 1) mod L) / 2: the frame shown is (30 (s + 1) + i) mod 30 L.
  exclusive    each lane open exactly 1/30 s in every 2 s: lane i masked by the shutter at R + i/30 and by the same shutter at
               R + (i + 1)/30 - 1 (open on the other parity). Exactly one lane is visible, so pictures may be transparent.
  oneshot D    the stack (L = 1) with every timer stopped at the same moment (`Text(timerInterval:pauseTime:)`): the picture
               freezes on one known frame (a still) instead of looping.

It also delays one lane by a display frame to show how each scheme fails: the stack shows a neighbouring frame for that time,
the exclusive scheme shows two lanes (a double figure) or none (the figure blinks out).
Pure arithmetic: iOS's rounding, display refresh and render passes are not modelled (the device test checks them).
Needs numpy.
"""
from __future__ import annotations

import json
import sys

import numpy as np

FPS = 30
TICK = 6000              # ticks per second: exact for 1/30 s lanes, 1/60 s display frames and 1 ms samples
LANE = TICK // FPS       # 200 ticks


def shown(now, date, pause=None):
    """The seconds a counting-up timer shows (floor), stopped at `pause` (arrays of ticks)."""
    t = np.minimum(now, pause) if pause is not None else now
    return ((t - date) // TICK) % 60


def blink_open(now, date, pause=None):
    return shown(now, date, pause) % 2 == 0


def stack_frame(now, R, L, late=None, pause=None):
    """The frame the MVP stack shows (lane 0 is the unmasked base; lanes 30..59 sit under the gate at R - 1)."""
    late = late or {}
    gate = blink_open(now, R - TICK, pause)
    top = np.zeros(now.shape, dtype=np.int64)
    for i in range(1, 60):
        n = now - late.get(i, 0)
        open_ = blink_open(n, R + i * LANE, pause)
        if i >= 30:
            open_ &= gate
        top = np.where(open_, i, top)
    lag = np.zeros(now.shape, dtype=np.int64)
    for i, d in late.items():
        lag = np.where(top == i, d, lag)
    s = shown(now - lag, R + TICK + top * LANE, pause)
    if L == 1:
        return top % 30
    glyph = ((s + 1) % L) // 2          # the font's glyph for seconds value s
    return (60 * glyph + top) % (30 * L)


def exclusive_counts(now, R, late=None):
    """How many lanes are visible, and the lowest visible lane (-1 for none)."""
    late = late or {}
    count = np.zeros(now.shape, dtype=np.int64)
    first = np.full(now.shape, -1, dtype=np.int64)
    for i in range(59, -1, -1):
        n = now - late.get(i, 0)
        v = blink_open(n, R + i * LANE) & blink_open(n, R + (i + 1) * LANE - TICK)
        count += v
        first = np.where(v, i, first)
    return count, first


def expected(now, R, period_frames):
    return ((now - R) * FPS // TICK) % period_frames


def main() -> int:
    R = 1_800_000_000 * TICK                                    # a whole minute (RunnerTiming: the current minute - 60 s)
    ms = R + 60 * TICK + np.arange(120_000) * (TICK // 1000)    # every ms of two minutes, from a minute after R
    report = {}

    for L in (1, 2, 4, 6):
        f = stack_frame(ms, R, L)
        report[f"stack L={L}"] = {"fonts": 30 if L == 1 else 60, "glyphsPerFont": max(1, L // 2), "framesStored": 30 * L,
                                  "msWithWrongFrame": int((f != expected(ms, R, 30 * L)).sum()),
                                  "frameChangesPerSecond": float((np.diff(f) != 0).sum() / 120)}

    count, first = exclusive_counts(ms, R)
    report["exclusive"] = {"msWithNoLane": int((count == 0).sum()), "msWithTwoOrMore": int((count > 1).sum()),
                           "msWithWrongLane": int(((count == 1) & (first != expected(ms, R, 60))).sum()),
                           "views": "60 picture texts + 120 shutter texts (masks), no gate, no base"}

    # One lane a display frame (1/60 s) late, over 2 s.
    late = {17: TICK // 60}
    window = ms[:2000]
    f = stack_frame(window, R, 1, late)
    c, _ = exclusive_counts(window, R, late)
    report["one lane 1/60 s late (per 2 s)"] = {
        "stack: ms showing another frame": int((f != expected(window, R, 30)).sum()),
        "exclusive: ms with no lane": int((c == 0).sum()), "exclusive: ms with two lanes": int((c > 1).sum())}

    # One-shot: every timer stops at start + D; afterwards the picture must hold the frame of the stop time.
    start = R + 60 * TICK + 437 * (TICK // 1000)    # a tap at an arbitrary millisecond; lanes keep R as reference
    for D in (2, 3):
        pause = start + D * TICK
        after = ms[ms > pause]
        f = stack_frame(after, R, 1, pause=pause)
        report[f"oneshot D={D}s"] = {"framesAfterStop": sorted(set(int(x) for x in f)),
                                     "frameOfStopTime": int(expected(np.array([pause]), R, 30)[0])}

    print(json.dumps(report, indent=2))
    ok = all(v["msWithWrongFrame"] == 0 for k, v in report.items() if k.startswith("stack"))
    ok &= report["exclusive"]["msWithNoLane"] == 0 and report["exclusive"]["msWithTwoOrMore"] == 0
    ok &= report["exclusive"]["msWithWrongLane"] == 0
    ok &= all(v["framesAfterStop"] == [v["frameOfStopTime"]] for k, v in report.items() if k.startswith("oneshot"))
    print("all claims hold" if ok else "A CLAIM FAILS")
    return 0 if ok else 1


if __name__ == "__main__":
    sys.exit(main())
