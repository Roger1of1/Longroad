"""One Seedream 5 Pro image generation on Replicate (the stills lane, 17 November 2026): a pose image and a style reference in,
a repainted still out.

    img.py --work DIR SPEC.json        (W = DIR/bake)

SPEC.json: {"name": ..., "prompt": ..., "images": [paths, relative to W or absolute], "size": "2K", "ratio": "1:1"}.
The seven specs of 17 November are in replicate/specs/ (their image paths made relative to W); generations.jsonl records
each run. Outputs: W/clips/NAME-0.png, its request and result, a line in W/ledger.md and in generations.jsonl.

Options: --dry-run, --accept-version ID, --no-pin-in-request (lib/replicate.py). Needs REPLICATE_API_TOKEN in the
environment, never a file in the repository. Exit codes: 0 done, 1 a check failed or the prediction did not succeed, 2 usage.
"""
import json
import os
import sys

sys.path.insert(0, os.path.join(os.path.dirname(os.path.dirname(os.path.abspath(__file__))), 'lib'))
import workdir  # noqa: E402
import outfit  # noqa: E402
import replicate  # noqa: E402

S = workdir.init('stills')
OPTS = replicate.job_options()
BUDGET = 10.0
MODEL = 'bytedance/seedream-5-pro'


def gen(name, prompt, images, size='2K', ratio='1:1'):
    images = [p if os.path.isabs(p) else os.path.join(S, p) for p in images]
    inp = {'prompt': outfit.phrase(prompt), 'image_input': images, 'size': size, 'aspect_ratio': ratio, 'output_format': 'png'}
    return replicate.video_job(S, 'stills', 'stills lane (budget $10)', name, MODEL, inp, BUDGET, OPTS)


if __name__ == '__main__':
    spec_path = workdir.positional(__doc__, 1, 1)[0]
    try:
        spec = json.load(open(workdir.need(spec_path, 'the spec')))
    except ValueError as e:
        workdir.fail(f'{spec_path}: not valid JSON ({e})')
    for k in ('name', 'prompt', 'images'):
        if k not in spec:
            workdir.fail(f'{spec_path}: no "{k}"')
    gen(spec['name'], spec['prompt'], spec['images'], spec.get('size', '2K'), spec.get('ratio', '1:1'))
