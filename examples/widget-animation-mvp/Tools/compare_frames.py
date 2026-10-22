#!/usr/bin/env python3
"""Compare two directories of PNG frames pixel by pixel (decoded RGBA, not file bytes).

Used to confirm that the shared renderer still reproduces the checked-in fixed-runner frames
after the scene rig was added:

    python3 Tools/compare_frames.py Resources/Frames /path/to/fresh/export

Exit status 1 if any frame differs or is missing. Requires Pillow.
"""
import sys
from pathlib import Path

from PIL import Image, ImageChops


def main(expected_dir, actual_dir):
    expected = sorted(Path(expected_dir).glob('*.png'))
    if not expected:
        print(f'no PNG frames in {expected_dir}')
        return 1
    worst = 0
    failures = []
    for path in expected:
        other = Path(actual_dir) / path.name
        if not other.exists():
            failures.append(f'{path.name}: missing')
            continue
        a = Image.open(path).convert('RGBA')
        b = Image.open(other).convert('RGBA')
        if a.size != b.size:
            failures.append(f'{path.name}: size {a.size} vs {b.size}')
            continue
        diff = ImageChops.difference(a, b)
        extrema = max(high for _, high in diff.getextrema())
        channels = diff.split()
        combined = channels[0]
        for channel in channels[1:]:
            combined = ImageChops.lighter(combined, channel)
        changed = combined.point(lambda v: 255 if v else 0).histogram()[255]
        worst = max(worst, extrema)
        if changed:
            failures.append(f'{path.name}: {changed} pixels differ, max channel delta {extrema}')
    for line in failures:
        print(line)
    print(f'{len(expected) - len(failures)}/{len(expected)} frames identical; max channel delta {worst}')
    return 1 if failures else 0


if __name__ == '__main__':
    if len(sys.argv) != 3:
        print(__doc__)
        sys.exit(2)
    sys.exit(main(sys.argv[1], sys.argv[2]))
