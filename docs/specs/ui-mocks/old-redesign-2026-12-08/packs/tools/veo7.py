"""One Veo 3.1 image-to-video request (the ages lane's settings): veo.py NAME KEY.png PROMPT.txt NEG.txt SEED
Uploads the key, sends image = last_frame = key, 720p, 9:16, 4 s, no audio; polls; saves NAME.mp4 and appends a record."""
import json, sys, time, subprocess, urllib.request, hashlib, os
OUT = os.path.join(os.environ.get('LONGROAD_GEN_WORK', '.'), 'ages', 'clips') + os.sep   # the work folder, outside the repository
H = {"Authorization": "Bearer dummy", "User-Agent": "design-mock-client/1.0", "Content-Type": "application/json"}
VERSION = '2a3e73bb959fcfa3500e33a287ca93aa70b2ca1f6b57b32d8f62d649cf569a3a'
def req(url, data=None):
    r = urllib.request.Request(url, data=json.dumps(data).encode() if data else None, headers=H, method='POST' if data else 'GET')
    return json.load(urllib.request.urlopen(r, timeout=120))
name, key, pf, nf, seed = sys.argv[1:6]
ASPECT = sys.argv[6] if len(sys.argv) > 6 else '9:16'
LAST = (sys.argv[7] if len(sys.argv) > 7 else 'last') == 'last'
r = subprocess.run(['curl', '-s', '-H', 'Authorization: Bearer dummy', '-F', f'content=@{key};type=image/png',
                    'https://api.replicate.com/v1/files'], capture_output=True, text=True)
url = json.loads(r.stdout)['urls']['get']
inp = dict(image=url, prompt=open(pf).read().strip(), negative_prompt=open(nf).read().strip(),
           duration=4, resolution='720p', aspect_ratio=ASPECT, generate_audio=False, seed=int(seed))
if LAST: inp['last_frame'] = url
p = req("https://api.replicate.com/v1/models/google/veo-3.1/predictions", {"input": inp})
print(name, p['id'], p['status'], flush=True)
t0 = time.time()
while p['status'] not in ('succeeded', 'failed', 'canceled'):
    time.sleep(10); p = req(p['urls']['get'])
    if time.time() - t0 > 1800: print('timeout; poll later', p['id']); break
out = p.get('output'); out = out[0] if isinstance(out, list) else out
print(name, p['status'], p.get('error'), p.get('version'))
if out: urllib.request.urlretrieve(out, OUT + name + '.mp4')
rec = dict(name=name, model='google/veo-3.1', version=p.get('version'), id=p['id'], status=p['status'],
           created=p.get('created_at'), seed=int(seed), key=os.path.basename(key),
           keySha256=hashlib.sha256(open(key, 'rb').read()).hexdigest(), prompt=inp['prompt'],
           negative_prompt=inp['negative_prompt'], settings=dict(duration=4, resolution='720p', aspect_ratio=ASPECT,
           generate_audio=False, last_frame='the key' if LAST else None))
with open(OUT + 'log.jsonl', 'a') as f: f.write(json.dumps(rec) + '\n')
