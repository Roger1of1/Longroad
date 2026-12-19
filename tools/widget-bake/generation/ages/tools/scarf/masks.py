"""The scarf's red paint in every frame of a loop (scarfmask2.scarf_mask), saved for finetrack.py, which leaves the
swinging tail out of its fit. Measurement only: no frame is ever cut with these.

Usage: masks.py <loop>   (writes scarf-work/track/<loop>-scarfmasks.npy)
"""
import os
import sys

import numpy as np

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from common import LOOPS, WORK, frames_of, build_of
from config import LOOPCFG
from scarfmask2 import scarf_mask

name = sys.argv[1]
fr, _ = frames_of(LOOPS[name])
origin = build_of(LOOPS[name])['originPx']
ms = np.stack([scarf_mask(f, origin, LOOPCFG[name]) for f in fr])
os.makedirs(os.path.join(WORK, 'track'), exist_ok=True)
np.save(os.path.join(WORK, 'track', f'{name}-scarfmasks.npy'), ms)
print(name, 'scarf paint per frame', int(ms.sum(axis=(1, 2)).min()), '..', int(ms.sum(axis=(1, 2)).max()), 'px')
