"""Write W/sequences.json from each assembled sequence's build.json and preview checks:
    write_sequences.py --work DIR SEQ [SEQ ...]
Exit codes: 0 done, 1 an input is missing or a check failed, 2 usage."""
import json, os, sys
sys.path.insert(0, os.path.join(os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__)))), 'lib'))
import workdir  # noqa: E402
W = workdir.init('sequences')
path = os.path.join(W, 'sequences.json')
table = json.load(open(path)) if os.path.exists(path) else {}
table['note'] = ('Frames W/<sequence>/frame-000.png .. frame-NNN.png, RGBA, one canvas per sequence, played in order at fps and '
                 'looped (the last frame flows into frame 0). originPx is figure space origin (the ground point under the standing '
                 'hip; one figure unit = one PSD pixel) in canvas pixels, as drawn-figure.json and loops.json. segments: inclusive '
                 'frame ranges. checks: mean absolute difference of premultiplied RGBA (0-255 levels, over the canvas) between '
                 'neighbouring frames; each join and the seam with the six steps round it. Sources: Veo 3.1 clips in W/clips '
                 '(720p, 24 fps, sampled every 2nd frame for 12 fps) and walk-v2 (the clip the delivered walk loop came from).')
seqs = table.setdefault('sequences', {})
for name in workdir.positional(__doc__, 1):
    b = json.load(open(os.path.join(W, name, 'build.json')))
    c = json.load(open(os.path.join(W, 'preview', f'{name}-checks.json')))
    cuts = b.get('cuts', [])
    seqs[name] = dict(frames=b['frames'], fps=b['fps'], seconds=b['seconds'], canvas=b['canvas'], pxPerUnit=b['pxPerUnit'],
                      originPx=b['originPx'], segments=b['segments'], cutsInsideSegments=cuts,
                      checks=dict(medianStep=c['medianStep'], maxStep=c['maxStep'], seam=c['seam'], joins=c['joins'],
                                  cuts=c.get('cuts', []), edgeAlphaMax=c['edgeAlphaMax']),
                      clipOrigins=b.get('origins', {}))
json.dump(table, open(path, 'w'), indent=1)
print(json.dumps({k: {kk: vv for kk, vv in v.items() if kk in ('frames', 'seconds', 'canvas', 'originPx')} for k, v in seqs.items()}))
