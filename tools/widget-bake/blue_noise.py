#!/usr/bin/env python3
"""The drawn widget's dither matrix (23 November 2026; Roger, TestFlight 2062.2: "会有轻微闪烁"): a 64 x 64 blue-noise threshold
map made by Ulichney's void-and-cluster method, committed as `blue-noise-64.txt` beside this file, which the bake reads
(drawn_bake.py, `dither`).

Why a committed file: the bake must give the same font bytes on Linux and on the Mac, and a matrix made at bake time from floating
point (the Gaussian's exp, an FFT) could rank two pixels differently on another machine. This generator uses integers only
(the kernel's weights are rounded once to whole numbers, the energies are sums of them, ties go to the lowest index), so it makes
the same matrix anywhere; the bake's tests run it and compare it with the committed file.

    python3 -I tools/widget-bake/blue_noise.py            # write blue-noise-64.txt
    python3 -I tools/widget-bake/blue_noise.py --check    # exit 1 if the committed file is not what this makes

The file: 64 lines of 64 ranks 0..4095 separated by spaces; a pixel (x, y) of a tile is kept where its alpha a (0..1) is above
(rank[y mod 64][x mod 64] + 0.5) / 4096. Needs numpy.
"""
from __future__ import annotations

import argparse
import sys
from pathlib import Path

import numpy as np

HERE = Path(__file__).resolve().parent
MATRIX = HERE / "blue-noise-64.txt"
SIZE = 64
SIGMA = 1.5            # Ulichney's: the kernel's width in pixels
SEED = 20261124        # the initial pattern's
INITIAL_SHARE = 10     # per cent of the pixels set in the initial pattern
WEIGHT = 1 << 20       # the kernel's peak, the scale its weights are rounded at


def kernel(size: int = SIZE, sigma: float = SIGMA) -> np.ndarray:
    """The toroidal Gaussian, rounded to whole numbers once (the only floating point in the method)."""
    d = np.minimum(np.arange(size), size - np.arange(size))
    d2 = d[:, None] ** 2 + d[None, :] ** 2
    return np.rint(WEIGHT * np.exp(-d2 / (2.0 * sigma * sigma))).astype(np.int64)


def make(size: int = SIZE, sigma: float = SIGMA, seed: int = SEED) -> np.ndarray:
    """The ranks (size x size, 0 .. size² - 1): void-and-cluster on a torus, integer energies, ties to the lowest index."""
    n = size * size
    tiled = np.tile(kernel(size, sigma), (2, 2))

    def around(index: int) -> np.ndarray:
        y, x = divmod(int(index), size)
        return tiled[size - y:2 * size - y, size - x:2 * size - x].reshape(-1)

    def tightest(energy: np.ndarray, ones: np.ndarray) -> int:
        where = np.flatnonzero(ones)
        return int(where[np.argmax(energy[where])])

    def largest_void(energy: np.ndarray, ones: np.ndarray) -> int:
        where = np.flatnonzero(~ones)
        return int(where[np.argmin(energy[where])])

    ones = np.zeros(n, bool)
    ones[np.random.default_rng(seed).permutation(n)[: n * INITIAL_SHARE // 100]] = True
    energy = np.zeros(n, np.int64)
    for index in np.flatnonzero(ones):
        energy += around(index)
    # The initial pattern relaxed: the tightest cluster moved to the largest void until it is the void itself.
    while True:
        cluster = tightest(energy, ones)
        ones[cluster] = False
        energy -= around(cluster)
        void = largest_void(energy, ones)
        ones[void] = True
        energy += around(void)
        if void == cluster:
            break
    rank = np.full(n, -1, np.int64)
    count = int(ones.sum())
    # Phase 1: the initial pattern's pixels, ranked from the last down, the tightest cluster first.
    p, e = ones.copy(), energy.copy()
    for r in range(count - 1, -1, -1):
        cluster = tightest(e, p)
        p[cluster] = False
        e -= around(cluster)
        rank[cluster] = r
    # Phase 2: up to half, each the largest void.
    p, e = ones.copy(), energy.copy()
    for r in range(count, n // 2):
        void = largest_void(e, p)
        p[void] = True
        e += around(void)
        rank[void] = r
    # Phase 3: the rest, each the tightest cluster of the pixels not yet set (their energy: the whole kernel's less the set ones').
    zeros_energy = int(kernel(size, sigma).sum()) - e
    for r in range(n // 2, n):
        cluster = tightest(zeros_energy, ~p)
        p[cluster] = True
        zeros_energy -= around(cluster)
        rank[cluster] = r
    if sorted(rank.tolist()) != list(range(n)):
        raise AssertionError("void-and-cluster did not rank every pixel once")
    return rank.reshape(size, size)


def write(ranks: np.ndarray, path: Path = MATRIX) -> None:
    path.write_text("".join(" ".join(str(int(v)) for v in row) + "\n" for row in ranks))


def read(path: Path = MATRIX) -> np.ndarray:
    """The committed ranks (SIZE x SIZE)."""
    rows = [[int(v) for v in line.split()] for line in Path(path).read_text().splitlines() if line.strip()]
    ranks = np.array(rows, np.int64)
    if ranks.shape != (SIZE, SIZE) or sorted(ranks.reshape(-1).tolist()) != list(range(SIZE * SIZE)):
        raise ValueError(f"{path}: not {SIZE} x {SIZE} ranks 0..{SIZE * SIZE - 1}, each once")
    return ranks


def thresholds(path: Path = MATRIX) -> np.ndarray:
    """The dither's thresholds (SIZE x SIZE, float64 in (0, 1)): (rank + 0.5) / SIZE²."""
    return (read(path).astype(np.float64) + 0.5) / (SIZE * SIZE)


def main() -> int:
    parser = argparse.ArgumentParser(description=__doc__.split("\n")[0])
    parser.add_argument("--check", action="store_true", help="compare with the committed file instead of writing it")
    args = parser.parse_args()
    ranks = make()
    if args.check:
        same = MATRIX.is_file() and np.array_equal(read(), ranks)
        print(f"blue-noise: {MATRIX.name} {'is' if same else 'is NOT'} what void-and-cluster makes")
        return 0 if same else 1
    write(ranks)
    print(f"blue-noise: {MATRIX.name} written ({SIZE} x {SIZE}, sigma {SIGMA}, seed {SEED})")
    return 0


if __name__ == "__main__":
    sys.exit(main())
