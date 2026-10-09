import json,sys
d=json.load(open('paths.json'))
P=lambda ps:''.join('<path d="%s"/>'%p for p in ps)
cells=''
for k,v in d['figs'].items():
    cells+='<div><svg viewBox="0 0 36 46" width="144" height="184">%s</svg><svg viewBox="0 0 36 46" width="40" height="51">%s</svg><p>%s</p></div>'%(P(v),P(v),k)
for k,v in d['icons'].items():
    cells+='<div><svg viewBox="0 0 32 32" width="128" height="128">%s</svg><svg viewBox="0 0 32 32" width="26" height="26">%s</svg><p>%s</p></div>'%(P(v),P(v),k)
cells+='<div><svg viewBox="0 0 60 92" width="120" height="184">%s</svg></div>'%P(d['extra']['ring-tall'])
html='<!doctype html><body style="background:#F4F5F1;display:flex;flex-wrap:wrap;gap:20px;padding:20px;font:12px monospace"><style>svg{fill:#262C38;border:1px dotted #ccc}</style>%s</body>'%cells
open('marks.html','w').write(html)
