"""Write W/loops.json from each delivered loop's build.json and checks: write_loops2.py LOOP [LOOP ...]"""
import json, os, sys
W = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
out = {'note': 'Frames W/<loop>/frame-00.png .. frame-NN.png, RGBA, one canvas per loop; originPx is figure space origin '
               '(the ground point under the standing hip; one figure unit = one PSD pixel) in canvas pixels, as drawn-figure.json. '
               'Frame 0 is the still: the still lies on the canvas with its own originPx on this originPx (stillOffsetPx).',
       'loops': {}}
for loop in sys.argv[1:]:
    b = json.load(open(os.path.join(W, loop, 'build.json')))
    c = json.load(open(os.path.join(W, 'preview', f'{loop}-checks.json')))
    n = len([f for f in os.listdir(os.path.join(W, loop)) if f.startswith('frame-')])
    e = {'frames': n, 'fps': 30, 'seconds': n / 30, 'canvas': b['canvas'], 'pxPerUnit': b['pxPerUnit'],
         'originPx': b['originPx'], 'still': b['still'], 'stillOffsetPx': b.get('stillOffsetPx')}
    if b.get('method') == 'procedural':
        e['source'] = b['source']
    else:
        e['source'] = (f"Veo 3.1 (google/veo-3.1, image-to-video, still as first and last frame) clip clips/{b['clip']}.mp4, source frames "
                       f"{b['start']}..{b['start'] + b['length']:g} played out and back (cosine), anchored on the still")
        e['sourceClip'] = f"clips/{b['clip']}.mp4"
        e['sourceCycle'] = {'startFrame': b['start'], 'lengthFrames': b['length'], 'sourceFps': 24, 'pingpong': 'cosine',
                            'keyStep': b.get('step', 1)}
    e['seam'] = {'step29to0': c['seamStep'], 'medianStep': c['medianStep'], 'maxStep': c['maxStep'], 'ratio': c['seamOverMedian']}
    e['frame0VsStill'] = {'maxLevels': b['anchor']['frame0VsStillAfter'] if 'anchor' in b else None,
                          'beforeAnchor': b.get('frame0VsStill')}
    out['loops'][loop] = e
json.dump(out, open(os.path.join(W, 'loops.json'), 'w'), indent=1)
print(json.dumps(out, indent=1))
