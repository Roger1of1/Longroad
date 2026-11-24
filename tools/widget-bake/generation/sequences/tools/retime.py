"""Retime a drawn sequence to the rate the widget plays it, by optical flow (23 November 2026; the outside review's B-39, and
Roger on TestFlight 2062.2: "卡顿感"). Sequences A and B are drawn at 12 fps and played at 10; until then each played frame was
the drawn frame nearest its time, so one drawn frame in six was skipped, a hitch twice a second.

    retime.py SEQ --out DIR [--fps 10] [--flow-sigma 8] [--min-piece 40] [--install]

SEQ is a sequence of tools/widget-bake/drawn-sequences (its sequences.json entry and SEQ/frame-NNN.png, the committed drawn
frames). Played frame k shows drawn time t = k x drawn fps / fps; it is the nearer drawn frame n (half up, as drawn_bake.py's
`nearest_frame`) moved by d = t - n of a frame (0, 0.2 or 0.4 either way at 12 to 10) along its own optical flow towards
its neighbour on that side (OpenCV DIS on the frames composited on grey, lib/build_loop.py's `flow`, the flow smoothed with
an alpha-weighted Gaussian of FLOW_SIGMA px), as loops2/tools/build2.py makes its loops and the walk loop was made: one
picture moved, never two laid together. Laying the two nearest together instead (tried first, in drawn_bake.py, on the same
day) left two half-transparent legs at every stride, sharp only every fifth frame, a pulse twice a second
(docs/reviews/2026-11-24-widget-black-and-flutter/); the walk loop's lane had found the same (drawn-frames/NOTES.md, "Blending
two warped neighbours ... left double feet and ghost legs"). Specks the warp tears off (under MIN_PIECE px, not joined to the
figure) are removed. The canvas, pxPerUnit and originPx are the drawn frames'; the sequence wraps (its last frame flows into
frame 0), so the neighbour of the last frame is the first.

Writes DIR/SEQ/frame-NNN.png (fps x seconds frames, RGBA) and DIR/SEQ/retime.json (each frame's drawn time, the frame moved
and by how much, the settings and the tools' versions). --install then copies the frames that moved into
tools/widget-bake/drawn-sequences/SEQ-played/ (with retime.json) and records the played list in sequences.json ("played": the
moved frames there, the others the drawn frames themselves); drawn_bake.py bakes the played frames as they are. Run with the
generation environment (requirements.txt: OpenCV, numpy, Pillow, SciPy) and `python3 -I`; OpenCV's flow is not bit-identical
across machines, so the committed frames, not a new run, are what the bake reads. Exit codes: 0 done, 1 an input is missing or
a check failed, 2 usage.
"""
import argparse
import json
import os
import sys

import numpy as np

HERE = os.path.dirname(os.path.abspath(__file__))
GEN = os.path.dirname(os.path.dirname(HERE))
REPO = os.path.dirname(os.path.dirname(os.path.dirname(GEN)))
SEQUENCES = os.path.join(REPO, 'tools', 'widget-bake', 'drawn-sequences')
sys.path.insert(0, os.path.join(GEN, 'lib'))
import build_loop as B  # noqa: E402
import cv2  # noqa: E402
from PIL import Image  # noqa: E402


def smooth_flow(fl, alpha, sigma):
    """The flow averaged over the figure (loops2/tools/build2.py's): weighted by its alpha, so the sky's flow does not pull the
    edges and nothing tears where the legs cross."""
    if sigma <= 0:
        return fl
    wgt = cv2.GaussianBlur(alpha, (0, 0), 1.5) + 1e-3
    num = cv2.GaussianBlur(fl * wgt[..., None], (0, 0), sigma)
    den = cv2.GaussianBlur(wgt, (0, 0), sigma)
    return (num / den[..., None]).astype(np.float32)


def nearest(k, drawn_fps, fps):
    """drawn_bake.py's `nearest_frame`: the drawn frame nearest played frame k's time, half up."""
    return (2 * k * drawn_fps + fps) // (2 * fps)


def without_specks(pm, min_piece):
    """Pieces of alpha not joined to the figure and smaller than min_piece px removed (lib/build_loop.py's cleanup, without
    the despill: the drawn frames carry none, and a warp makes no new colour)."""
    from scipy import ndimage
    lab, n = ndimage.label(pm[..., 3] > 0.03)
    if n > 1:
        sizes = ndimage.sum(np.ones_like(lab), lab, index=np.arange(1, n + 1))
        keep = int(np.argmax(sizes)) + 1
        for i, size in enumerate(sizes, start=1):
            if i != keep and size < min_piece:
                pm[lab == i] = 0
    return pm


def main():
    ap = argparse.ArgumentParser(description=__doc__.split('\n\n')[0])
    ap.add_argument('sequence')
    ap.add_argument('--out', required=True)
    ap.add_argument('--fps', type=int, default=10)
    ap.add_argument('--flow-sigma', type=float, default=8.0)
    ap.add_argument('--min-piece', type=int, default=40)
    ap.add_argument('--install', action='store_true', help='copy the moved frames into the repository and record them')
    a = ap.parse_args()
    out = os.path.abspath(a.out)
    if out == REPO or out.startswith(REPO + os.sep):
        print('retime: --out must be outside the repository (copy the result in by hand)', file=sys.stderr)
        return 2
    table = json.load(open(os.path.join(SEQUENCES, 'sequences.json')))
    entry = table.get('sequences', table).get(a.sequence)
    if not entry:
        print(f'retime: sequences.json has no {a.sequence}', file=sys.stderr)
        return 1
    drawn_fps, seconds = int(entry['fps']), int(entry['seconds'])
    folder = os.path.join(SEQUENCES, a.sequence)
    files = sorted(f for f in os.listdir(folder) if f.startswith('frame-') and f.endswith('.png'))
    if len(files) != drawn_fps * seconds:
        print(f'retime: {len(files)} drawn frames, not {drawn_fps * seconds}', file=sys.stderr)
        return 1
    if (seconds * a.fps) % 1 or a.fps > drawn_fps:
        print(f'retime: {a.fps} fps from {drawn_fps}: only a lower rate', file=sys.stderr)
        return 2
    pms = [B.load_pm(os.path.join(folder, f)) for f in files]
    gray = [B.gray_for_flow(pm) for pm in pms]
    count = len(pms)
    flows = {}

    def fl(i, j):
        if (i, j) not in flows:
            flows[(i, j)] = smooth_flow(B.flow(gray[i], gray[j]), pms[i][..., 3], a.flow_sigma)
        return flows[(i, j)]

    target = os.path.join(out, a.sequence)
    os.makedirs(target, exist_ok=True)
    for old in os.listdir(target):
        if old.startswith('frame-'):
            os.remove(os.path.join(target, old))
    record = []
    for k in range(a.fps * seconds):
        t = k * drawn_fps / a.fps
        n = nearest(k, drawn_fps, a.fps) % count
        d = round(t - nearest(k, drawn_fps, a.fps), 6)
        if d == 0:
            pm = pms[n].copy()
            other = None
        else:
            other = (n + (1 if d > 0 else -1)) % count
            pm = B.warp(pms[n], -abs(d) * fl(n, other))
            pm = np.clip(pm, 0, 1)
            pm[..., :3] = np.minimum(pm[..., :3], pm[..., 3:])
            pm = without_specks(pm, a.min_piece)
        Image.fromarray(B.to_rgba8(pm), 'RGBA').save(os.path.join(target, f'frame-{k:03d}.png'), optimize=True)
        record.append({'frame': k, 'drawnTime': round(t, 4), 'moved': n, 'towards': other, 'by': abs(d)})
    info = {
        'sequence': a.sequence, 'fps': a.fps, 'seconds': seconds, 'frames': a.fps * seconds, 'drawnFps': drawn_fps,
        'method': 'the nearer drawn frame moved to the played time along its own optical flow (OpenCV DIS, medium preset, '
                  'lib/build_loop.py), the flow smoothed with an alpha-weighted Gaussian; no two pictures laid together',
        'flowSigmaPx': a.flow_sigma, 'minPiecePx': a.min_piece, 'canvas': entry.get('canvas'), 'pxPerUnit': entry['pxPerUnit'],
        'originPx': entry['originPx'],
        'tools': {'python': sys.version.split()[0], 'opencv': cv2.__version__, 'numpy': np.__version__,
                  'pillow': Image.__version__},
        'played': record,
    }
    json.dump(info, open(os.path.join(target, 'retime.json'), 'w'), indent=1)
    moved = sum(1 for r in record if r['by'])
    print(f'retime: {a.sequence}: {len(record)} frames at {a.fps} fps from {count} at {drawn_fps}, {moved} moved by flow '
          f'(at most {max(r["by"] for r in record)} of a frame) -> {target}')
    if a.install:
        install(a.sequence, target, info, table)
    return 0


def install(sequence, target, info, table):
    """The moved frames into drawn-sequences/SEQ-played/, with retime.json, and the played list into sequences.json."""
    import shutil
    played_dir = os.path.join(SEQUENCES, f'{sequence}-played')
    if os.path.isdir(played_dir):
        shutil.rmtree(played_dir)
    os.makedirs(played_dir)
    frames = []
    for r in info['played']:
        k = r['frame']
        if r['by']:
            shutil.copyfile(os.path.join(target, f'frame-{k:03d}.png'), os.path.join(played_dir, f'frame-{k:03d}.png'))
            frames.append(f'{sequence}-played/frame-{k:03d}.png')
        else:
            frames.append(f'{sequence}/frame-{r["moved"]:03d}.png')
    with open(os.path.join(played_dir, 'retime.json'), 'w') as out:
        out.write(json.dumps(info, indent=1) + '\n')
    moved = sum(1 for r in info['played'] if r['by'])
    table.get('sequences', table)[sequence]['played'] = {
        'fps': info['fps'], 'frames': frames,
        'method': 'generation/sequences/tools/retime.py (23 November 2026): each played frame the nearer drawn frame moved to its '
                  'time along its own optical flow (OpenCV DIS), by at most 0.4 of a drawn frame; a frame whose time is a drawn '
                  f"frame's is that frame. {moved} of {len(frames)} moved; {sequence}-played/retime.json lists each",
    }
    with open(os.path.join(SEQUENCES, 'sequences.json'), 'w') as out:
        out.write(json.dumps(table, indent=1))
    print(f'retime: installed {moved} moved frames in {played_dir} and the played list in sequences.json')


if __name__ == '__main__':
    sys.exit(main())
