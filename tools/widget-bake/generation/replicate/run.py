import base64, json, os, sys, time, urllib.request, urllib.error
S = os.path.dirname(os.path.abspath(__file__))
TOKEN = open(os.path.join(S, '..', 'rep', '.token')).read().strip()
API = 'https://api.replicate.com/v1'

def call(method, url, body=None):
    req = urllib.request.Request(url, method=method, data=json.dumps(body).encode() if body is not None else None,
                                 headers={'Authorization': 'Bearer ' + TOKEN, 'Content-Type': 'application/json', 'User-Agent': 'longroad-frames/1.0'})
    try:
        with urllib.request.urlopen(req, timeout=120) as r:
            return json.load(r)
    except urllib.error.HTTPError as e:
        raise SystemExit(f'{method} {url} -> {e.code}: {e.read()[:500]!r}')

def data_uri(path):
    return 'data:image/jpeg;base64,' + base64.b64encode(open(path, 'rb').read()).decode()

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
    preds = {}
    for name in names:
        model, inp = JOBS[name]
        inp = {k: (data_uri(v) if isinstance(v, str) and v.endswith('.jpg') else v) for k, v in inp.items()}
        inp.setdefault('prompt', PROMPT)
        p = call('POST', f'{API}/models/{model}/predictions', {'input': inp})
        preds[name] = p['id']
        print(name, 'started', p['id'], p['status'], flush=True)
    json.dump(preds, open(os.path.join(S, 'out', 'preds-' + '-'.join(names) + '.json'), 'w'), indent=1)
    pending = dict(preds)
    while pending:
        time.sleep(15)
        for name, pid in list(pending.items()):
            p = call('GET', f'{API}/predictions/{pid}')
            if p['status'] in ('succeeded', 'failed', 'canceled'):
                del pending[name]
                info = {'status': p['status'], 'error': p.get('error'), 'metrics': p.get('metrics'), 'output': p.get('output')}
                json.dump(info, open(os.path.join(S, 'out', f'{name}.json'), 'w'), indent=1)
                out = p.get('output')
                url = out[0] if isinstance(out, list) else out
                if p['status'] == 'succeeded' and url:
                    open(os.path.join(S, 'out', f'{name}.mp4'), 'wb').write(urllib.request.urlopen(urllib.request.Request(url, headers={'User-Agent': 'longroad-frames/1.0'}), timeout=300).read())
                print(name, p['status'], (p.get('error') or '')[:200], p.get('metrics'), flush=True)

if __name__ == '__main__':
    main(sys.argv[1:] or list(JOBS))
