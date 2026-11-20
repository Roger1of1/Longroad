"""Extract a clip's frames and matte each one off the blue key.

    extract.py CLIP_NAME        (reads W/clips/CLIP_NAME.mp4)
Writes W/work/CLIP_NAME/raw/NNNN.png (every frame, as decoded) and W/work/CLIP_NAME/matte/NNNN.png (RGBA, matte.py
--background blue with its defaults), plus W/work/CLIP_NAME/info.json (size, fps, frame count, per-frame matte reports).
"""
import json, os, subprocess, sys
from multiprocessing import Pool
import numpy as np
from PIL import Image

W = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
SCR = os.path.dirname(W)
sys.path.insert(0, os.path.join(SCR, 'wt-frames/tools/figure-frames/ingest'))
import matte as M  # noqa: E402
import fflib  # noqa: E402


def one(args):
    src, dst = args
    rgb = np.asarray(Image.open(src).convert('RGB'))
    out, rep = M.matte(rgb, background='blue')
    fflib.save_png(fflib.to_image(out), __import__("pathlib").Path(dst))
    return {k: (v if isinstance(v, (int, float, str, list, type(None))) else str(v)) for k, v in rep.items() if k != 'params'}


def main(name):
    clip = os.path.join(W, 'clips', name + '.mp4')
    base = os.path.join(W, 'work', name)
    raw, mat = os.path.join(base, 'raw'), os.path.join(base, 'matte')
    os.makedirs(raw, exist_ok=True); os.makedirs(mat, exist_ok=True)
    probe = json.loads(subprocess.check_output(['ffprobe', '-v', 'error', '-select_streams', 'v:0', '-show_entries',
                                                'stream=width,height,r_frame_rate,nb_frames', '-of', 'json', clip]))['streams'][0]
    if not os.listdir(raw):
        subprocess.check_call(['ffmpeg', '-v', 'error', '-i', clip, '-vsync', '0', os.path.join(raw, '%04d.png')])
    frames = sorted(os.listdir(raw))
    jobs = [(os.path.join(raw, f), os.path.join(mat, f)) for f in frames]
    with Pool(4) as pool:
        reps = pool.map(one, jobs)
    num, den = probe['r_frame_rate'].split('/')
    info = {'clip': clip, 'size': [probe['width'], probe['height']], 'fps': int(num) / int(den), 'frames': len(frames),
            'matte': reps[:3]}
    json.dump(info, open(os.path.join(base, 'info.json'), 'w'), indent=1)
    print(json.dumps({k: v for k, v in info.items() if k != 'matte'}))


if __name__ == '__main__':
    main(sys.argv[1])
