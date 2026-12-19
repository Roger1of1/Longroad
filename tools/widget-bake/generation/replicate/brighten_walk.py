"""Bring the illustrator's walking child (drawn-walking.png) to the generated drawings' colour (Roger, 17 November 2026:
the generated ones are brighter and more vivid, and he prefers them), with the outfit's walkColourMatch (lib/outfit.py
colour_match; the November numbers: per pixel in HSV, value x1.05; yellows (hue 25-60 degrees) turned 4 degrees towards
yellow and saturation x1.12; every other hue saturation x1.25). Alpha untouched.

    brighten_walk.py [--outfit FILE] IN.png OUT.png       (paths; no work folder)
Exit codes: 0 done, 1 the input is missing, 2 usage.
"""
import os
import sys

sys.path.insert(0, os.path.join(os.path.dirname(os.path.dirname(os.path.abspath(__file__))), 'lib'))
import workdir  # noqa: E402

workdir._state['outfit'] = workdir._take('--outfit', 'LONGROAD_GEN_OUTFIT')
import outfit  # noqa: E402
from PIL import Image  # noqa: E402

if __name__ == '__main__':
    src, dst = workdir.positional(__doc__, 2, 2)
    outfit.colour_match(Image.open(workdir.need(src, 'the input')).convert('RGBA')).save(dst, optimize=True)
