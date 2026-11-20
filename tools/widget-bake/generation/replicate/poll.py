import json, os, sys, time, urllib.request
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import run
name, pid = sys.argv[1], sys.argv[2]
while True:
    p = run.call('GET', f'{run.API}/predictions/{pid}')
    if p['status'] in ('succeeded', 'failed', 'canceled'):
        break
    time.sleep(15)
json.dump({'status': p['status'], 'error': p.get('error'), 'metrics': p.get('metrics'), 'output': p.get('output')},
          open(os.path.join(run.S, 'out', f'{name}.json'), 'w'), indent=1)
out = p.get('output'); url = out[0] if isinstance(out, list) else out
if p['status'] == 'succeeded' and url:
    open(os.path.join(run.S, 'out', f'{name}.mp4'), 'wb').write(urllib.request.urlopen(urllib.request.Request(url, headers={'User-Agent': 'longroad-frames/1.0'}), timeout=300).read())
print(name, p['status'], (p.get('error') or '')[:300], p.get('metrics'), flush=True)
