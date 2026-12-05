"""Share of held (near-duplicate) frames in a clip: holds.py CLIP.mp4 ... (decodes at 1/4 size, grey; needs ffmpeg).
Takes paths, no work folder. Exit codes: 0 done, 2 usage."""
import os
import subprocess, sys
import numpy as np
if len(sys.argv) < 2 or sys.argv[1] in ('-h', '--help'):
    print(__doc__)
    raise SystemExit(0 if len(sys.argv) > 1 else 2)
for clip in sys.argv[1:]:
    probe = subprocess.check_output(['ffprobe', '-v', 'error', '-select_streams', 'v:0', '-show_entries', 'stream=width,height', '-of', 'csv=p=0', clip]).decode().strip().split(',')
    w, h = int(probe[0]) // 4, int(probe[1]) // 4
    raw = subprocess.check_output(['ffmpeg', '-v', 'error', '-i', clip, '-vf', f'scale={w}:{h}', '-f', 'rawvideo', '-pix_fmt', 'gray', '-'])
    f = np.frombuffer(raw, np.uint8).reshape(-1, h, w).astype(np.float32)
    d = np.abs(np.diff(f, axis=0)).mean((1, 2))
    med = np.median(d[d > np.percentile(d, 60)])
    held = (d < 0.15 * med).mean()
    print(f'{clip.split("/")[-1]}: {len(f)} frames, held share {held:.2f}, steps', np.round(d[:24], 2).tolist())
