#!/usr/bin/env python3
"""matte_clip.py CLIP.mp4 WORK_DIR [KEEP_NEAR]: every frame off the blue (the bake's own matte, tools/figure-frames/ingest):
WORK_DIR/raw/NNNN.png and WORK_DIR/matte/NNNN.png."""
import os, subprocess, sys, pathlib
from multiprocessing import Pool
import numpy as np
from PIL import Image
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__))); import la
sys.path.insert(0, os.path.join(la.REPO, 'tools', 'figure-frames', 'ingest')); import matte as M, fflib
def one(j):
    out, _ = M.matte(np.asarray(Image.open(j[0]).convert('RGB')), background='blue', **j[2]); fflib.save_png(fflib.to_image(out), pathlib.Path(j[1]))
if __name__ == '__main__':
    clip, w = sys.argv[1:3]; kw = dict(keep_near=float(sys.argv[3])) if len(sys.argv) > 3 else {}
    r, m = w + '/raw', w + '/matte'; os.makedirs(r, exist_ok=True); os.makedirs(m, exist_ok=True)
    subprocess.check_call(['ffmpeg', '-v', 'error', '-y', '-i', clip, '-fps_mode', 'passthrough', r + '/%04d.png'])
    with Pool(4) as p: p.map(one, [(f'{r}/{f}', f'{m}/{f}', kw) for f in sorted(os.listdir(r))])
    print(len(os.listdir(m)), 'frames')
