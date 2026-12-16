"""One google/nano-banana edit for the belly task:  nb_belly.py NAME INPUT.png PROMPT.txt
Uploads the input, asks for a 1:1 PNG, saves OUT/NAME.png (OUT = $BELLY_OUT) and appends a record to OUT/log.jsonl
with the prediction id, prompt, input sha256 and the cost ($0.039)."""
import json, sys, time, os, subprocess, hashlib, urllib.request, urllib.error
OUT = os.environ.get('BELLY_OUT', '.') + os.sep
H = {"Authorization": "Bearer dummy", "User-Agent": "design-mock-client/1.0", "Content-Type": "application/json"}
def req(url, data=None):
    r = urllib.request.Request(url, data=json.dumps(data).encode() if data else None, headers=H, method='POST' if data else 'GET')
    return json.load(urllib.request.urlopen(r, timeout=120))
name, inp_path, pf = sys.argv[1:4]
up = json.loads(subprocess.run(['curl', '-s', '-H', 'Authorization: Bearer dummy', '-H', 'User-Agent: design-mock-client/1.0',
                                '-F', f'content=@{inp_path};type=image/png', 'https://api.replicate.com/v1/files'],
                               capture_output=True, text=True).stdout)['urls']['get']
prompt = open(pf).read().strip()
inp = dict(prompt=prompt, image_input=[up], aspect_ratio='1:1', output_format='png')
for attempt in range(30):
    try: p = req("https://api.replicate.com/v1/models/google/nano-banana/predictions", {"input": inp}); break
    except urllib.error.HTTPError as e:
        if e.code != 429: raise
        time.sleep(15)
while p['status'] not in ('succeeded', 'failed', 'canceled'):
    time.sleep(3); p = req(p['urls']['get'])
out = p.get('output'); out = out[0] if isinstance(out, list) else out
print(name, p['status'], p['id'], p.get('error'), flush=True)
if out: urllib.request.urlretrieve(out, OUT + name + '.png')
rec = dict(name=name, model='google/nano-banana', version=p.get('version'), id=p['id'], status=p['status'], created=p.get('created_at'),
           input=os.path.basename(inp_path), inputSha256=hashlib.sha256(open(inp_path, 'rb').read()).hexdigest(),
           prompt=prompt, settings=dict(aspect_ratio='1:1', output_format='png'), costUSD=0.039)
with open(OUT + 'log.jsonl', 'a') as f: f.write(json.dumps(rec) + '\n')
