"""The stills lane's first video comparison (17 November 2026): one prediction per job name, one at a time.

    run.py --work DIR NAME [NAME ...]        (W = DIR/bake; NAME from JOBS below; no NAME lists them)

Inputs are W/prep/<key>-<ratio>.jpg (the key poses on the blue key; the November keys were Dreamina's repaintings, see
Widget/DrawnFigure/PROVENANCE.md, "Rights"). Each run saves W/clips/NAME.mp4 with its request and result, a line in
W/ledger.md and one in generations.jsonl (lib/replicate.py). On 17 November the first version of this script wrote
W/out/NAME.mp4, NAME.json and preds-*.json instead and kept no ledger; generations.jsonl reconstructs those runs.

Options: --dry-run, --accept-version ID, --no-pin-in-request (lib/replicate.py). Needs REPLICATE_API_TOKEN in the
environment, never a file in the repository. Exit codes: 0 done, 1 a check failed or a prediction did not succeed, 2 usage.
"""
import os
import sys

sys.path.insert(0, os.path.join(os.path.dirname(os.path.dirname(os.path.abspath(__file__))), 'lib'))
import workdir  # noqa: E402
import outfit  # noqa: E402
import replicate  # noqa: E402

S = workdir.init('stills')
OPTS = replicate.job_options()
BUDGET = 10.0   # the lane never had one; set here so a mistaken loop cannot run on

PROMPT = ("A small child drawn in a hand-painted watercolour picture-book style, in strict side view facing right, on a plain "
          "flat blue background. The child slowly sits down on the ground: the hips go back and down, the knees bend into a deep "
          "crouch, then the hips land softly on the ground. Gentle, natural, unhurried motion. Static camera: no zoom, no pan, "
          "no cut. Keep exactly the same character, colours, thin brown outline and soft watercolour washes as the first frame. "
          "No other objects, no shadow, no text.")
P = lambda k, r: os.path.join(S, 'prep', f'{k}-{r}.jpg')
JOBS = {
    'seedance-2.5': ('bytedance/seedance-2.5', {'image': P('K03-hips-back', 'sq'), 'last_frame_image': P('K05-land', 'sq'),
                     'duration': 4, 'resolution': '720p', 'aspect_ratio': '1:1', 'generate_audio': False, 'watermark': False}),
    'seedance-2.0': ('bytedance/seedance-2.0', {'image': P('K03-hips-back', 'sq'), 'last_frame_image': P('K05-land', 'sq'),
                     'duration': 4, 'resolution': '720p', 'aspect_ratio': '1:1', 'generate_audio': False}),
    'veo-3.1': ('google/veo-3.1', {'image': P('K03-hips-back', '169'), 'last_frame': P('K05-land', '169'),
                'duration': 4, 'resolution': '720p', 'aspect_ratio': '16:9', 'generate_audio': False}),
    'kling-2.5': ('kwaivgi/kling-v2.5-turbo-pro', {'start_image': P('K03-hips-back', 'sq'), 'end_image': P('K05-land', 'sq'),
                  'duration': 5, 'aspect_ratio': '1:1'}),
}

STYLE = ("A small child drawn in a hand-painted watercolour picture-book style, in strict side view facing right, on a plain flat "
         "blue background. Static camera: no zoom, no pan, no cut. Keep exactly the same character, face, open black eye, calm "
         "expression, colours, thin brown outline and soft watercolour washes as the first frame. The red scarf's tail trails "
         "and sways naturally with the movement. No other objects, no shadow, no text. ")
JOBS['s20-knees'] = ('bytedance/seedance-2.0', {'image': P('K03-hips-back', 'sq'), 'last_frame_image': P('KH', 'sq'),
                     'duration': 4, 'resolution': '720p', 'aspect_ratio': '1:1', 'generate_audio': False,
                     'prompt': STYLE + "The child bends forward with the hips going back and the knees bending, and places both "
                     "hands on the knees, catching a breath. Gentle, natural, unhurried motion."})
JOBS['s20-sit'] = ('bytedance/seedance-2.0', {'image': P('KH', 'sq'), 'last_frame_image': P('K05-land', 'sq'),
                   'duration': 4, 'resolution': '720p', 'aspect_ratio': '1:1', 'generate_audio': False,
                   'prompt': STYLE + "From the crouch with both hands on the knees, the child slowly lowers the hips and sits "
                   "down softly on the ground. Gentle, natural, unhurried motion."})


def main(names):
    for name in names:
        if name not in JOBS:
            workdir.usage_error(f'unknown job {name}; jobs: {", ".join(JOBS)}')
    for name in names:
        model, inp = JOBS[name]
        inp = dict(inp)
        inp.setdefault('prompt', PROMPT)
        inp['prompt'] = outfit.phrase(inp['prompt'])
        replicate.video_job(S, 'stills', 'stills lane (budget $10)', name, model, inp, BUDGET, OPTS)


if __name__ == '__main__':
    args = sys.argv[1:]
    if not args or args[0] in ('-h', '--help'):
        print(__doc__.strip(), '\n\njobs:', ', '.join(JOBS))
        raise SystemExit(workdir.EXIT_OK if args else workdir.EXIT_USAGE)
    main(args)
