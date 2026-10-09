"""Build nb-dark.html: same sprite format as the approved build.py, plus the night additions."""
import json, sys
d = json.load(open('paths.json'))
I, X, LINES = d['icons'], d['extra'], d['lines']
P = lambda ps: ''.join('<path d="%s"/>' % p for p in ps)
defs = ''.join('<g id="i-%s">%s</g>' % (k, P(v)) for k, v in I.items())
defs += ''.join('<g id="x-%s">%s</g>' % (k, P(v)) for k, v in X.items() if not k.startswith('arrow'))
sprite = '<svg width="0" height="0" style="position:absolute" aria-hidden="true" focusable="false"><defs>%s</defs></svg>' % defs

TOK = [
    ('--paper', '#F4F5F1', '#1D222D', 'The page. Slate at night, blue-gray, never black.'),
    ('--sheet', '#FAFAF7', '#252B38', 'A fresh page. Lifts by being lighter; no shadow at night.'),
    ('--ink', '#262C38', '#E7E6DF', 'Chalk. 12.8:1 by day, 12.7:1 at night.'),
    ('--ink-2', '#525B6C', '#A9AEB8', '6.2:1 by day, 7.2:1 at night (6.4:1 on a sheet).'),
    ('--ink-3', '#646C7E', '#9097A4', 'Stamps and meta. 4.8:1 by day, 5.4:1 at night (4.8:1 on a sheet).'),
    ('--pen', '#34498A', '#9FB0E2', 'Dimmed and lifted so it stays the pen. 7.8:1 / 7.4:1.'),
    ('--rule', '#CDD3DD', '#3A4252', 'Printed ruling.'),
    ('--grid', 'rgba(111,127,166,.085)', 'rgba(159,176,226,.04)', 'Graph grid, fainter at night.'),
    ('--margin', '#E2B396', '#9C6C56', 'Apricot double rule. 3.6:1 as a line at night.'),
    ('--wash-clear', '#F2D6BE', '#5D4634', 'Amber dusk. Chalk label on it 7.0:1.'),
    ('--wash-cloud', '#C9CFE6', '#414868', 'Lavender at night. 7.1:1.'),
    ('--wash-rain', '#8C9AC0', '#58648A', 'Still the strongest wash. 5.0:1 / 4.7:1.'),
    ('--wash-band', '#E2E7F0', '#2D3445', 'Usual-range band under the hatching.'),
    ('--hatch', 'rgba(111,127,166,.42)', 'rgba(159,176,226,.30)', 'Usual range, or hidden.'),
    ('--mark-band', '#C3CADA', '#4D576E', 'Band in the entry micro-mark (was inline).'),
    ('--tape', 'rgba(212,183,136,.62)', 'rgba(201,172,126,.28)', 'Multiplied by day, laid on flat at night.'),
    ('--coral', '#E8735C', '#EC7B63', 'The person in the painting. Never in the chrome.'),
    ('--desk', '#E3E6E1', '#14171E', 'The table the notebook lies on (this page only).'),
]
def sw(v):
    label = v
    if v.startswith('rgba'):
        r, g, bb, a = v[5:-1].split(',')
        label = '#%02X%02X%02X at %g%%' % (int(r), int(g), int(bb), round(float(a) * 100, 1))
    return '<span class="sw"><i style="background:%s"></i>%s</span>' % (v, label)
rows = '<li class="h"><span>Token</span><span>Day</span><span>Night</span><span>Note</span></li>'
rows += ''.join('<li><code>%s</code>%s%s<span>%s</span></li>' % (n, sw(a), sw(b), t) for n, a, b, t in TOK)
rows += ('<li><code>--sky-*</code><span class="sw"><i style="background:linear-gradient(180deg,#E3E7ED,#E7EAEE 55%,#ECEDEB)"></i>fog</span>'
         '<span class="sw"><i style="background:radial-gradient(150% 82% at 6% 100%,rgba(172,126,70,.78),transparent 68%),linear-gradient(180deg,#1A2032,#3C3946)"></i>dusk</span>'
         '<span>Scene placeholder only. Night is a redrawn dusk sky with a dark-gold glow.</span></li>')

dash = '<svg viewBox="0 0 40 6" aria-hidden="true"><use href="#x-grabber"></use></svg>'
sysline = open('sys.txt').read().rstrip('\n')
arrow = P(X['arrow']); arrow_low = P(X['arrow-low'])
t = open('template.html').read()
for k, v in (('<!--SPRITE-->', sprite), ('__TOKENS__', rows), ('__DASH__', dash), ('__CHECKICON__', ''),
             ('__SYSLINE__', sysline), ('__ARROWLOW__', arrow_low), ('__ARROW__', arrow), ('__LINES__', json.dumps(LINES, separators=(',', ':')))):
    assert k in t, k
    t = t.replace(k, v)
assert '__' not in t.replace('__proto__', ''), [l for l in t.split('\n') if '__' in l][:3]
open(sys.argv[1], 'w').write(t)
print(len(t), 'bytes')
