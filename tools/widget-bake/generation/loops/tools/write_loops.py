"""Write W/loops.json from each delivered loop's build.json and checks: write_loops.py --work DIR LOOP [LOOP ...]
Exit codes: 0 done, 1 an input is missing, 2 usage."""
import json, os, sys
sys.path.insert(0, os.path.join(os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__)))), 'lib'))
import workdir  # noqa: E402
W = workdir.init('loops')
STILLS = {'walk': 'Widget/DrawnFigure/drawn-walking.png', 'stand': 'Widget/DrawnFigure/drawn-standing.png',
          'seated': 'Widget/DrawnFigure/drawn-seated.png'}
out = {'note': 'Frames W/<loop>/frame-00.png .. frame-NN.png, RGBA, one canvas per loop; originPx is figure space origin '
               '(the ground point under the standing hip; one figure unit = one PSD pixel) in canvas pixels, as drawn-figure.json.',
       'loops': {}}
for loop in workdir.positional(__doc__, 1):
    b = json.load(open(os.path.join(W, loop, 'build.json')))
    c = json.load(open(os.path.join(W, 'preview', f'{loop}-checks.json')))
    n = len([f for f in os.listdir(os.path.join(W, loop)) if f.startswith('frame-')])
    out['loops'][loop] = {'frames': n, 'fps': 30, 'seconds': n / 30, 'canvas': b['canvas'], 'pxPerUnit': b['pxPerUnit'],
                          'originPx': b['originPx'], 'still': STILLS[b['still']], 'sourceClip': f"clips/{b['clip']}.mp4",
                          'sourceCycle': {'startFrame': b['start'], 'lengthFrames': b['length'], 'sourceFps': 24},
                          'seam': {'step29to0': c['seamStep'], 'medianStep': c['medianStep'], 'maxStep': c['maxStep'],
                                   'ratio': c['seamOverMedian']}}
json.dump(out, open(os.path.join(W, 'loops.json'), 'w'), indent=1)
print(json.dumps(out, indent=1))
