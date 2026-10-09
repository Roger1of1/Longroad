import json, sys
a = json.load(open('nb-paths.json'))['icons']
b = json.load(open('onb-paths.json'))['icons']
P = lambda ps: ''.join('<path d="%s"/>' % p for p in ps)
cells = ''
for name, ps in list(a.items()) + [('|', None)] + list(b.items()):
    if ps is None:
        cells += '<div style="grid-column:1/-1;border-top:2px solid #E2B396"></div>'; continue
    cells += ('<div class="c"><svg viewBox="0 0 32 32" width="96" height="96">%s</svg>'
              '<svg viewBox="0 0 32 32" width="24" height="24">%s</svg><code>%s</code></div>') % (P(ps), P(ps), name)
html = '''<!doctype html><meta charset="utf-8"><style>body{margin:0;background:#F4F5F1;font:12px monospace;color:#262C38}
.g{display:grid;grid-template-columns:repeat(8,1fr);gap:8px;padding:16px}.c{display:grid;justify-items:start;gap:4px}
svg{fill:#262C38;background:repeating-linear-gradient(0deg,transparent 0 2.95px,rgba(111,127,166,.12) 2.95px 3px)}</style>
<div class="g">%s</div>''' % cells
open(sys.argv[1], 'w').write(html)
