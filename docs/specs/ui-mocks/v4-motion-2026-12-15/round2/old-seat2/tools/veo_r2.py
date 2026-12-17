"""One Veo 3.1 image-to-video request with a first and a last frame (round 2 transitions):
    veo_r2.py NAME FIRST.png LAST.png PROMPT.txt NEG.txt SEED DURATION
720p, 9:16, no audio; polls; saves OUT/NAME.mp4 (OUT = $R2_CLIPS) and appends a record to OUT/log.jsonl."""
import json, sys, time, subprocess, urllib.request, urllib.error, hashlib, os
OUT = os.environ.get('R2_CLIPS', '.') + os.sep
MODEL = os.environ.get('VEO_MODEL', 'google/veo-3.1'); PRICE = float(os.environ.get('VEO_PRICE', '0.20'))   # $ a second, no audio
H = {"Authorization": "Bearer dummy", "User-Agent": "design-mock-client/1.0", "Content-Type": "application/json"}
def req(url, data=None):
    r = urllib.request.Request(url, data=json.dumps(data).encode() if data else None, headers=H, method='POST' if data else 'GET')
    return json.load(urllib.request.urlopen(r, timeout=120))
def up(path):
    r = subprocess.run(['curl', '-s', '-H', 'Authorization: Bearer dummy', '-H', 'User-Agent: design-mock-client/1.0',
                        '-F', f'content=@{path};type=image/png', 'https://api.replicate.com/v1/files'], capture_output=True, text=True)
    return json.loads(r.stdout)['urls']['get']
name, first, last, pf, nf, seed, dur = sys.argv[1:8]
inp = dict(image=up(first), last_frame=up(last), prompt=open(pf).read().strip(), negative_prompt=open(nf).read().strip(),
           duration=int(dur), resolution='720p', aspect_ratio='9:16', generate_audio=False, seed=int(seed))
for attempt in range(40):
    try:
        p = req(f"https://api.replicate.com/v1/models/{MODEL}/predictions", {"input": inp}); break
    except urllib.error.HTTPError as e:
        if e.code != 429: raise
        time.sleep(20)
print(name, p['id'], p['status'], flush=True)
t0 = time.time()
while p['status'] not in ('succeeded', 'failed', 'canceled'):
    time.sleep(10); p = req(p['urls']['get'])
    if time.time() - t0 > 1800: print('timeout; poll later', p['id']); break
out = p.get('output'); out = out[0] if isinstance(out, list) else out
print(name, p['status'], p.get('error'), flush=True)
if out: urllib.request.urlretrieve(out, OUT + name + '.mp4')
sha = lambda f: hashlib.sha256(open(f, 'rb').read()).hexdigest()
rec = dict(name=name, model=MODEL, version=p.get('version'), id=p['id'], status=p['status'], created=p.get('created_at'),
           seed=int(seed), first=os.path.basename(first), firstSha256=sha(first), last=os.path.basename(last), lastSha256=sha(last),
           prompt=inp['prompt'], negative_prompt=inp['negative_prompt'],
           settings=dict(duration=int(dur), resolution='720p', aspect_ratio='9:16', generate_audio=False), costUSD=round(PRICE * int(dur), 3))
with open(OUT + 'log.jsonl', 'a') as f: f.write(json.dumps(rec) + '\n')
