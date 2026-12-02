"""Shared paths and loaders for the scarf fix (scratch work, not repository code)."""
import glob
import json
import os

import numpy as np
from PIL import Image

S = '/tmp/claude-0/-home-user-Longroad/d038225c-1dcc-56a5-bc81-a8ffa88bc36d/scratchpad'
R = os.path.join(S, 'uiplan', 'main-ro')
WORK = os.path.join(S, 'scarf-work')
TOOLS = os.path.join(S, 'pages', 'review-tools')
STAGE = (251, 248, 239)

LOOPS = {
    'seated': os.path.join(R, 'tools/widget-bake/drawn-frames/seated'),
    'seatedYawn': os.path.join(R, 'tools/widget-bake/drawn-frames/seatedYawn'),
    'stand': os.path.join(R, 'tools/widget-bake/drawn-frames/stand'),
    'standYawn': os.path.join(R, 'tools/widget-bake/drawn-frames/standYawn'),
    'knees': os.path.join(R, 'tools/widget-bake/drawn-frames/knees'),
    'middle-seat': os.path.join(R, 'tools/widget-bake/drawn-ages/middle-seat'),
    'middle-stand2': os.path.join(R, 'tools/widget-bake/drawn-ages/middle-stand2'),
}


def frames_of(loop_dir):
    fs = sorted(glob.glob(os.path.join(loop_dir, 'frame-*.png')))
    return [np.asarray(Image.open(f).convert('RGBA')) for f in fs], fs


def build_of(loop_dir):
    return json.load(open(os.path.join(loop_dir, 'build.json')))


def on_stage(rgba, stage=STAGE):
    """Composite an RGBA uint8 array on the stage colour; returns uint8 RGB."""
    a = rgba[..., 3:4].astype(np.float32) / 255.0
    rgb = rgba[..., :3].astype(np.float32)
    out = rgb * a + np.array(stage, np.float32) * (1 - a)
    return np.clip(np.round(out), 0, 255).astype(np.uint8)
