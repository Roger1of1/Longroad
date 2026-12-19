"""Extract a clip's frames and matte each one off the outfit's key (blue for the November child).

    extract.py --work DIR --lane LANE CLIP_NAME [--keep-near F]   (reads W/clips/CLIP_NAME.mp4; W = DIR/LANE)
--keep-near F: matte.py's keep_near (default 0.04 of the figure's height): pieces of paint within F of the figure stay. Raise
it (0.2) for a prop that lies apart from the body, such as the older man's stick on the ground beside him (ages lane); the
default leaves every November frame as it was.
Writes W/work/CLIP_NAME/raw/NNNN.png (every frame, as decoded) and W/work/CLIP_NAME/matte/NNNN.png (RGBA, matte.py
--background KEY with its defaults: the key colour sampled from the frame's border), plus W/work/CLIP_NAME/info.json (size,
fps, frame count, the first frames' matte reports). Needs ffmpeg and ffprobe on the PATH.
The matte is tools/figure-frames/ingest/matte.py (with fflib.py), copied unchanged from branch claude/v3-figure-frames
(commit 4dfb3765) to the same path: the version every November frame was matted with.
Exit codes: 0 done, 1 an input is missing or ffmpeg failed, 2 usage.
"""
import json, os, shutil, subprocess, sys
from multiprocessing import Pool
import numpy as np
from PIL import Image

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import workdir  # noqa: E402
import outfit  # noqa: E402
sys.path.insert(0, os.path.join(workdir.REPO, 'tools', 'figure-frames', 'ingest'))
import matte as M  # noqa: E402
import fflib  # noqa: E402

def one(args):
    src, dst, background, extra = args
    rgb = np.asarray(Image.open(src).convert('RGB'))
    out, rep = M.matte(rgb, background=background, **extra)
    fflib.save_png(fflib.to_image(out), __import__("pathlib").Path(dst))
    return {k: (v if isinstance(v, (int, float, str, list, type(None))) else str(v)) for k, v in rep.items() if k != 'params'}


def main(name, keep_near=None):
    W = workdir.init(None)
    for tool in ('ffmpeg', 'ffprobe'):
        if shutil.which(tool) is None:
            workdir.fail(f'{tool} is not on the PATH (install ffmpeg)')
    clip = workdir.need(os.path.join(W, 'clips', name + '.mp4'), f'clip {name}')
    base = os.path.join(W, 'work', name)
    raw, mat = os.path.join(base, 'raw'), os.path.join(base, 'matte')
    os.makedirs(raw, exist_ok=True); os.makedirs(mat, exist_ok=True)
    probe = json.loads(subprocess.check_output(['ffprobe', '-v', 'error', '-select_streams', 'v:0', '-show_entries',
                                                'stream=width,height,r_frame_rate,nb_frames', '-of', 'json', clip]))['streams'][0]
    if not os.listdir(raw):
        subprocess.check_call(['ffmpeg', '-v', 'error', '-i', clip, '-vsync', '0', os.path.join(raw, '%04d.png')])
    frames = sorted(os.listdir(raw))
    background = outfit.key_background()
    extra = {'keep_near': keep_near} if keep_near is not None else {}
    jobs = [(os.path.join(raw, f), os.path.join(mat, f), background, extra) for f in frames]
    with Pool(4) as pool:
        reps = pool.map(one, jobs)
    num, den = probe['r_frame_rate'].split('/')
    info = {'clip': os.path.relpath(clip, workdir.root()), 'size': [probe['width'], probe['height']], 'fps': int(num) / int(den), 'frames': len(frames),
            'matte': reps[:3], 'keepNear': keep_near}
    json.dump(info, open(os.path.join(base, 'info.json'), 'w'), indent=1)
    print(json.dumps({k: v for k, v in info.items() if k != 'matte'}))


if __name__ == '__main__':
    workdir.init(None)
    kn = workdir._take('--keep-near')
    main(workdir.positional(__doc__, 1, 1)[0], float(kn) if kn is not None else None)
