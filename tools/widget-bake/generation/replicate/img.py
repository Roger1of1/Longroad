import json, os, sys, time, urllib.request
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import run
def gen(name, prompt, images, size='2K', ratio='1:1'):
    inp = {'prompt': prompt, 'image_input': [run.data_uri(p) for p in images], 'size': size, 'aspect_ratio': ratio, 'output_format': 'png'}
    p = run.call('POST', f'{run.API}/models/bytedance/seedream-5-pro/predictions', {'input': inp})
    pid = p['id']
    while p['status'] not in ('succeeded', 'failed', 'canceled'):
        time.sleep(5); p = run.call('GET', f'{run.API}/predictions/{pid}')
    out = p.get('output'); outs = out if isinstance(out, list) else [out]
    files = []
    for i, url in enumerate([u for u in outs if u]):
        f = os.path.join(run.S, 'out', f'{name}-{i}.png')
        open(f, 'wb').write(urllib.request.urlopen(urllib.request.Request(url, headers={'User-Agent': 'longroad-frames/1.0'}), timeout=300).read())
        files.append(f)
    print(name, p['status'], p.get('error'), p.get('metrics'), files, flush=True)
    return files
if __name__ == '__main__':
    spec = json.load(open(sys.argv[1]))
    gen(spec['name'], spec['prompt'], spec['images'], spec.get('size', '2K'), spec.get('ratio', '1:1'))
