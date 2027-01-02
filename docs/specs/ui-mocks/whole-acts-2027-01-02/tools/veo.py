#!/usr/bin/env python3
"""One request to google/veo-3.1-fast with a first and a last picture, or with a first one alone (LAST.png is then "-"; 4 s, 720p, 9:16, no audio: 0.40 US dollars):
    veo.py NAME FIRST.png LAST.png PROMPT.txt NEG.txt SEED --limit STAGE_LIMIT_USD
Counts what clips/log.jsonl holds before it sends, and refuses to go over the limit. The record is written before the clip is fetched.
A POST is sent again only after a 429 (nothing was made then); any other failure stops."""
import hashlib, json, os, subprocess, sys, time, urllib.error, urllib.request
HERE = os.path.dirname(os.path.abspath(__file__)); OUT = os.path.join(os.path.dirname(HERE), 'clips'); LOG = OUT + '/log.jsonl'
MODEL, PRICE, SEC = 'google/veo-3.1-fast', 0.10, 4; UA = 'design-mock-client/1.0'
H = {'Authorization': 'Bearer dummy', 'User-Agent': UA, 'Content-Type': 'application/json'}
def req(url, data=None):
    return json.load(urllib.request.urlopen(urllib.request.Request(url, data=json.dumps(data).encode() if data else None, headers=H), timeout=120))
def up(p):
    r = subprocess.run(['curl', '-s', '-H', 'Authorization: Bearer dummy', '-A', UA, '-F', f'content=@{p};type=image/png;filename=picture.png', 'https://api.replicate.com/v1/files'], capture_output=True, text=True)
    return json.loads(r.stdout)['urls']['get']
name, first, last, pf, nf, seed = sys.argv[1:7]; limit = float(sys.argv[sys.argv.index('--limit') + 1]); os.makedirs(OUT, exist_ok=True)
rows = [json.loads(l) for l in open(LOG)] if os.path.exists(LOG) else []; spent = sum(r['costUSD'] for r in rows)
assert name not in [r['name'] for r in rows], 'this name is used'; assert spent + PRICE * SEC <= limit + 1e-9, f'over the limit: {spent} spent'
sha = lambda f: hashlib.sha256(open(f, 'rb').read()).hexdigest()
inp = dict(image=up(first), **({} if last == '-' else dict(last_frame=up(last))), prompt=open(pf).read().strip(), negative_prompt=open(nf).read().strip(), duration=SEC, resolution='720p', aspect_ratio='9:16', generate_audio=False, seed=int(seed))
for n in range(10):
    try: p = req(f'https://api.replicate.com/v1/models/{MODEL}/predictions', {'input': inp}); break
    except urllib.error.HTTPError as e:
        if e.code != 429: raise
        time.sleep(15)
else: sys.exit('429 ten times; nothing sent')
rec = dict(name=name, model=MODEL, version=p.get('version'), id=p['id'], created=p.get('created_at'), seed=int(seed), first=os.path.basename(first), firstSha256=sha(first), last=os.path.basename(last), lastSha256=None if last == '-' else sha(last),
           promptFile=os.path.basename(pf), prompt=inp['prompt'], negative=inp['negative_prompt'], settings=dict(duration=SEC, resolution='720p', aspect_ratio='9:16', generate_audio=False), costUSD=round(PRICE * SEC, 2))
def write(): open(LOG, 'w').writelines(json.dumps(r) + '\n' for r in rows + [rec])
write(); print(name, p['id'], 'spent with this:', round(spent + PRICE * SEC, 2), flush=True)
while p['status'] not in ('succeeded', 'failed', 'canceled'): time.sleep(5); p = req(p['urls']['get'])
rec['status'] = p['status']; rec['error'] = p.get('error'); o = p.get('output'); o = o[0] if isinstance(o, list) else o
if o:
    urllib.request.urlretrieve(o, f'{OUT}/{name}.mp4'); rec['clipSha256'] = sha(f'{OUT}/{name}.mp4')
else: rec['costUSD'] = 0.0                               # a failed prediction is not charged
write(); print(p['status'], p.get('error'))
