"""Calls to Replicate for the generation scripts: one place for the token, the model versions, retries and the records.

The token is read from the environment variable REPLICATE_API_TOKEN and only ever put in a request's Authorization header;
it is never written to a file, printed or recorded. Keep it out of the repository: export it in the shell that runs the
script (or use a secrets manager); generation/rep/ and *.token are in .gitignore in case an old copy lies about.

Versions: every model used is a Replicate "official" model, which runs its latest version. Before a paid call the script
reads the model's latest version (GET /v1/models/OWNER/NAME, free) and stops unless it is the one lib/models.json records,
so a model that changed under us is noticed before money is spent (--accept-version ID goes on with a new one; record it in
models.json). The request then names that version (POST /v1/predictions with "OWNER/NAME:ID"); --no-pin-in-request uses the
model's own endpoint instead, should Replicate refuse a version for an official model (not checked: replicate.com was not
reachable from the session that wrote this). The version the prediction reports is what generations.jsonl records.

Each paid call appends one line to generations.jsonl beside this folder's parent (tools/widget-bake/generation/), committed:
model, version, prediction id, times, status, seconds or images, the price estimate, every input (files by name and SHA-256,
never their bytes) and the outputs' names and SHA-256. The lane's ledger.md gets its usual line.
"""
import base64
import hashlib
import json
import mimetypes
import os
import re
import sys
import time
import urllib.error
import urllib.request

import workdir

API = 'https://api.replicate.com/v1'
UA = 'longroad-frames/1.0'
TOKEN_ENV = 'REPLICATE_API_TOKEN'
MODELS = json.load(open(os.path.join(os.path.dirname(os.path.abspath(__file__)), 'models.json')))['models']
RECORD = os.path.join(workdir.GEN, 'generations.jsonl')
TERMINAL = ('succeeded', 'failed', 'canceled')
IMAGE_TYPES = {'.png': 'image/png', '.jpg': 'image/jpeg', '.jpeg': 'image/jpeg', '.webp': 'image/webp'}


def token():
    t = os.environ.get(TOKEN_ENV, '').strip()
    if not t:
        workdir.usage_error(f'{TOKEN_ENV} is not set. Export the Replicate API token in this shell (never write it into a '
                            f'file inside the repository); nothing was sent')
    return t


def call(method, url, body=None, attempts=None):
    """One API call with retries: a GET is retried on a network error, a 429 or a 5xx (it changes nothing); a POST only on
    a 429 (rate limited: nothing was created), because a POST that may have reached Replicate could have started a paid
    prediction."""
    attempts = attempts or (5 if method == 'GET' else 3)
    data = json.dumps(body).encode() if body is not None else None
    for n in range(attempts):
        req = urllib.request.Request(url, method=method, data=data, headers={
            'Authorization': 'Bearer ' + token(), 'Content-Type': 'application/json', 'User-Agent': UA})
        try:
            with urllib.request.urlopen(req, timeout=120) as r:
                return json.load(r)
        except urllib.error.HTTPError as e:
            retry = e.code == 429 or (method == 'GET' and e.code >= 500)
            detail = e.read()[:500]
            if not retry or n == attempts - 1:
                workdir.fail(f'{method} {url} -> {e.code}: {detail!r}')
            wait = float(e.headers.get('Retry-After') or 2 ** (n + 1))
        except (urllib.error.URLError, TimeoutError, ConnectionError) as e:
            if method != 'GET':
                workdir.fail(f'{method} {url}: {e}. It may or may not have reached Replicate: look at the dashboard\'s '
                             f'predictions before running it again (a second run is a second charge)')
            if n == attempts - 1:
                workdir.fail(f'{method} {url}: {e} (after {attempts} tries)')
            wait = 2 ** (n + 1)
        print(f'  retrying {method} in {wait:.0f} s', file=sys.stderr, flush=True)
        time.sleep(wait)


def data_uri(path):
    ext = os.path.splitext(path)[1].lower()
    if ext not in IMAGE_TYPES:
        workdir.fail(f'{path}: not an image type the scripts upload ({", ".join(IMAGE_TYPES)})')
    workdir.need(path, 'input image')
    return f'data:{IMAGE_TYPES[ext]};base64,' + base64.b64encode(open(path, 'rb').read()).decode()


def is_upload(v):
    return isinstance(v, str) and os.path.splitext(v)[1].lower() in IMAGE_TYPES and not v.startswith(('http:', 'https:', 'data:'))


def sha256(path):
    h = hashlib.sha256()
    with open(path, 'rb') as f:
        for chunk in iter(lambda: f.read(1 << 20), b''):
            h.update(chunk)
    return h.hexdigest()


def describe_input(inp):
    """The input as recorded: each uploaded file by its name under the work folder and its SHA-256, the rest as given."""
    out = {}
    for k, v in inp.items():
        if is_upload(v):
            out[k] = {'file': os.path.relpath(v, workdir.root()), 'sha256': sha256(v)}
        elif isinstance(v, list) and v and all(is_upload(x) for x in v):
            out[k] = [{'file': os.path.relpath(x, workdir.root()), 'sha256': sha256(x)} for x in v]
        else:
            out[k] = v
    return out


def upload_body(inp):
    body = {}
    for k, v in inp.items():
        if is_upload(v):
            body[k] = data_uri(v)
        elif isinstance(v, list) and v and all(is_upload(x) for x in v):
            body[k] = [data_uri(x) for x in v]
        else:
            body[k] = v
    return body


def check_version(model, accept=None):
    """The version the request will name: the recorded one when it is still the model's latest; exits 1 otherwise."""
    if model not in MODELS:
        workdir.fail(f'{model} is not in lib/models.json: add it with its version and price before spending')
    want = MODELS[model]['version']
    latest = (call('GET', f'{API}/models/{model}').get('latest_version') or {}).get('id')
    if latest == want:
        return want
    if accept and accept == latest:
        print(f'{model}: running the new version {latest} (recorded was {want}); update lib/models.json', flush=True)
        return latest
    workdir.fail(f'{model}: the latest version is {latest}, not the recorded {want}. The model changed: compare a free '
                 f'sample before spending, then pass --accept-version {latest} and record it in lib/models.json')


def price_of(model, units):
    return MODELS[model]['price'] * units


def create(model, version, body, pin=True):
    if pin:
        return call('POST', f'{API}/predictions', {'version': f'{model}:{version}', 'input': body})
    return call('POST', f'{API}/models/{model}/predictions', {'input': body})


def wait(pid, poll=10, deadline=1800):
    """Poll a prediction until it ends; exits 1 after `deadline` seconds with how to pick it up later (poll.py)."""
    start = time.time()
    while True:
        p = call('GET', f'{API}/predictions/{pid}')
        if p['status'] in TERMINAL:
            return p
        if time.time() - start > deadline:
            workdir.fail(f'prediction {pid} still {p["status"]} after {deadline} s; it may still finish and be charged. '
                         f'Pick it up later with replicate/poll.py NAME {pid}, or cancel it on the dashboard')
        time.sleep(poll)


def download(url, path):
    for n in range(4):
        try:
            data = urllib.request.urlopen(urllib.request.Request(url, headers={'User-Agent': UA}), timeout=300).read()
            open(path, 'wb').write(data)
            return path
        except (urllib.error.URLError, TimeoutError, ConnectionError) as e:
            if n == 3:
                workdir.fail(f'download of {path} failed: {e}; the output URL expires (about an hour to a day), so get it '
                             f'from the dashboard soon')
            time.sleep(2 ** (n + 1))


def outputs(p):
    out = p.get('output')
    return [u for u in (out if isinstance(out, list) else [out]) if u]


def record(entry):
    """Append one line to the committed generations.jsonl (and to the work folder's own copy)."""
    line = json.dumps(entry, ensure_ascii=False, sort_keys=False)
    for path in (RECORD, os.path.join(workdir.root(), 'generations.jsonl')):
        with open(path, 'a') as f:
            f.write(line + '\n')


def ledger_spent(path):
    if not os.path.exists(path):
        return 0.0
    return sum(float(m) for m in re.findall(r'\|\s*\$([0-9.]+)\s*\|\s*$', open(path).read(), re.M))


def ledger_line(path, title, line):
    if not os.path.exists(path):
        open(path, 'w').write(f'# Ledger: {title}\n\n| Date (UTC) | Clip | Model | Prediction | Status | Seconds | Cost |\n'
                              '| --- | --- | --- | --- | --- | --- | --- |\n')
    open(path, 'a').write(line + '\n')


def video_job(W, lane, title, name, model, inp, budget, argv_opts):
    """The paid step of every lane: one generation, one at a time (video, or images for Seedream: units 'image').

    Saves W/clips/NAME.request.json before waiting, then NAME.result.json and the outputs (NAME.mp4, or NAME-0.png ...);
    adds a line to W/ledger.md and to generations.jsonl. Refuses to start when the ledger plus this job's estimate would
    pass `budget`. With --dry-run it prints the request (inputs by name and checksum) and spends nothing."""
    inp = dict(inp)
    for k, v in inp.items():
        for x in (v if isinstance(v, list) else [v]):
            if is_upload(x):
                workdir.need(x, f'{name}: input {k}')
    unit = MODELS.get(model, {}).get('unit', 'second')
    if argv_opts.get('dry_run'):
        print(json.dumps({'name': name, 'model': model, 'recordedVersion': MODELS.get(model, {}).get('version'),
                          'input': describe_input(inp)}, indent=1))
        return None
    units = inp['duration'] if unit == 'second' else 1
    price = price_of(model, units)
    ledger = os.path.join(W, 'ledger.md')
    have = ledger_spent(ledger)
    if have + price > budget:
        workdir.fail(f'budget: spent ${have:.2f}, this job ${price:.2f} would pass ${budget:.2f}')
    version = check_version(model, argv_opts.get('accept_version'))
    described = describe_input(inp)
    created = time.strftime('%Y-%m-%dT%H:%M:%SZ', time.gmtime())
    p = create(model, version, upload_body(inp), pin=not argv_opts.get('no_pin'))
    pid = p['id']
    print(name, 'started', pid, p.get('version'), flush=True)
    os.makedirs(os.path.join(W, 'clips'), exist_ok=True)
    json.dump({'model': model, 'version': p.get('version') or version, 'id': pid, 'created': created, 'lane': lane,
               'title': title, 'input': described}, open(os.path.join(W, 'clips', f'{name}.request.json'), 'w'), indent=1)
    return finish(W, name, wait(pid))


def finish(W, name, p):
    """After a prediction ended: its result, outputs, ledger line and generations.jsonl line (poll.py calls this too)."""
    req = json.load(open(os.path.join(W, 'clips', f'{name}.request.json')))
    model = req['model']
    unit = MODELS.get(model, {}).get('unit', 'second')
    urls = outputs(p)
    ok = p['status'] == 'succeeded'
    if unit == 'second':
        units = (p.get('metrics') or {}).get('video_output_duration_seconds', req['input'].get('duration') if ok else 0)
    else:
        units = len(urls) if ok else 0
    cost = price_of(model, units) if ok else 0.0
    json.dump({'status': p['status'], 'error': p.get('error'), 'metrics': p.get('metrics'), 'logs': (p.get('logs') or '')[-2000:]},
              open(os.path.join(W, 'clips', f'{name}.result.json'), 'w'), indent=1)
    files = []
    if ok:
        for i, url in enumerate(urls):
            ext = '.mp4' if unit == 'second' else os.path.splitext(url.split('?')[0])[1] or '.png'
            path = os.path.join(W, 'clips', f'{name}{ext}' if len(urls) == 1 and unit == 'second' else f'{name}-{i}{ext}')
            download(url, path)
            files.append({'file': os.path.relpath(path, workdir.root()), 'sha256': sha256(path), 'bytes': os.path.getsize(path)})
    ledger = os.path.join(W, 'ledger.md')
    ledger_line(ledger, req.get('title', req.get('lane', '')),
                f"| {time.strftime('%Y-%m-%d %H:%M', time.gmtime())} | {name} | {model} | {p['id']} | {p['status']} | "
                f"{units}{'' if unit == 'second' else ' img'} | ${cost:.2f} |")
    record({'lane': req.get('lane'), 'name': name, 'service': 'replicate', 'model': model,
            'version': p.get('version') or req.get('version'), 'versionSource': 'prediction' if p.get('version') else 'request',
            'prediction': p['id'], 'created': req.get('created'), 'completed': p.get('completed_at'), 'status': p['status'],
            'error': p.get('error'), unit + 's': units, 'costEstimateUSD': round(cost, 4),
            'costSource': 'estimate: ' + MODELS.get(model, {}).get('priceSource', 'unknown'), 'input': req['input'],
            'outputs': files, 'kept': None})
    print(name, p['status'], (p.get('error') or '')[:300], p.get('metrics'), f'spent now ${ledger_spent(ledger):.2f}', flush=True)
    if not ok:
        raise SystemExit(workdir.EXIT_FAILED)
    return p


def job_options():
    """--dry-run, --accept-version ID and --no-pin-in-request, taken out of sys.argv for the gen scripts."""
    opts = {'dry_run': False, 'accept_version': None, 'no_pin': False}
    argv = sys.argv
    if '--dry-run' in argv:
        argv.remove('--dry-run'); opts['dry_run'] = True
    if '--no-pin-in-request' in argv:
        argv.remove('--no-pin-in-request'); opts['no_pin'] = True
    if '--accept-version' in argv:
        i = argv.index('--accept-version')
        if i + 1 >= len(argv):
            workdir.usage_error('--accept-version needs the version id')
        opts['accept_version'] = argv[i + 1]
        del argv[i:i + 2]
    return opts
