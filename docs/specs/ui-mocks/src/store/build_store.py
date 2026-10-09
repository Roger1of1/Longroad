"""Build ui-dirs/nb-store.html from template.html + the notebook's CSS + paths.json (store_marks.py).

usage: python3 build_store.py ../ui-dirs/nb-store.html
Reads ../ui-dirs/notebook.html only to copy its <style> and status-bar glyphs verbatim (never writes it).
"""
import html, json, re, sys

nb = open('../ui-dirs/notebook.html').read()
css = nb[nb.index('<style>') + 7:nb.index('</style>')].strip()
m = re.search(r"var SYS = '(.*?)';\n", nb)
sys_svg = m.group(1)

d = json.load(open('paths.json'))
I, X, NEW = d['icons'], d['extra'], d['new']
P = lambda ps: ''.join('<path d="%s"/>' % p for p in ps)
defs = ''.join('<g id="i-%s">%s</g>' % (k, P(v)) for k, v in I.items())
defs += ''.join('<g id="x-%s">%s</g>' % (k, P(v)) for k, v in X.items())
sprite = '<svg width="0" height="0" style="position:absolute" aria-hidden="true" focusable="false"><defs>%s</defs></svg>' % defs

NEWSET = [('lock', 'Lock', 'Heads the locked Home card. The keyhole is its one dot.'),
          ('link', 'Connections', 'Settings › Connections. Two links of a chain.'),
          ('archive', 'Data', 'Settings › Data. A box with its lid on.'),
          ('export', 'Export', 'Export encrypted backup. Out of the tray.'),
          ('import', 'Import', 'Import backup. Into the tray.'),
          ('trash', 'Delete', 'Delete all data, inked in rust there.'),
          ('page', 'Report', 'Share diagnostics. A page with a folded corner.'),
          ('minus', 'Minus', 'Stepper, shorter.'),
          ('plus', 'Plus', 'Stepper, longer.')]
SHARED = [('back', 'Every page header, in the margin.'), ('tag', 'Longroad Unlock; the trial ledger.'), ('calendar', 'Trial length (First launch).'),
          ('pause', 'What stops after the trial (First launch).'), ('card', 'Payment info (First launch).'), ('check', 'Tick boxes and done states, in pen.'),
          ('moon', 'Night data; nightly sync.'), ('person', 'Settings › You.'), ('band', 'WHOOP; the Journal import.'),
          ('phone', 'Data stays on this iPhone.'), ('bell', 'Notifications (Focus).')]


def cell(k, name, note, shared=False):
    return ('<li class="icell%s"><svg class="ic ic-l" viewBox="0 0 32 32" role="img" aria-label="%s icon"><use href="#i-%s"></use></svg>'
            '<div class="nm"><svg class="ic ic-s" viewBox="0 0 32 32" aria-hidden="true"><use href="#i-%s"></use></svg><code>%s</code></div>'
            '<span>%s</span></li>') % (' shared' if shared else '', html.escape(name), k, k, k, html.escape(note))


icons_new = '<ul class="icons six">%s</ul>' % ''.join(cell(k, n, r) for k, n, r in NEWSET)
icons_shared = '<ul class="icons six">%s</ul>' % ''.join(cell(k, k, r, True) for k, r in SHARED)

dash = '<svg viewBox="0 0 40 6" aria-hidden="true"><use href="#x-grabber"></use></svg>'
EXT = [
 ('Price as a measured value.', 'The paywall prints $8.99 in Reddit Mono Light with “once” after it, like 46 ms on the Slope sheet, over the same facts row (14 days, none). What stops after the trial is Body age’s “What moves it” list with small-caps verdicts: stopped, and kept in pen for your data.'),
 ('Sheet footer and done states.', 'Purchase and confirmation sheets keep their buttons in a footer under the scrolling page, where Start focus sits on Home. A finished purchase replaces the button with a check entry in pen (label, time, one sentence); Restore answers in a sentence under its link. No toasts, no green.'),
 ('Locked Home.', 'The taped scene stays, drawn as a dashed sketch with the walker at the start of the road (the noData picture), and nothing from before is shown. An index card, with an apricot rule under its head, holds the reason and the actions. Tapping the sketch opens the paywall.'),
 ('Index rows and running head.', 'Settings sections hang their icon in the margin; each row is label, dotted leader, value, then a tick box or chevron, so values line up down the page. A page header is Back in the margin plus, in small caps, the page it returns to; the big title says where you are.'),
 ('Tick boxes, the ring, tally gates.', 'On/off settings are printed boxes ticked in pen; the whole row is the 44 pt target. The two-way Night data choice is the tier scale’s pencil ring around the chosen word, and changing it asks first. Counts toward a limit (trial day 6 of 14, experiment 38 of 60) are the confidence tally run on in gates of five.'),
 ('Steppers and the cycle mark.', 'A printed outline with pen minus and plus, 44 pt each. A changed value gets a “default 40” stamp and Restore default. Each slope’s micro-mark draws one reading block and its walk break to a one-hour scale.'),
 ('Correction ink.', 'One new token, <code>--rust #9A3A2A</code> (6.4:1 on paper), only for destructive actions. Coral stays in the painting. Delete all data lists Deleted and Not affected in ruled rows before the button.'),
 ('Methods, filed by entry.', 'Contents are grouped under the Home entries (Slope, Weather, Body age, Today’s road, Focus) with section numbers on dotted leaders. A section opens like an entry: small-caps chapter, § stamp, plain title. The scorecard is the Weather sheet’s bars with the second baseline added.'),
]
ext = '<ul>%s</ul>' % ''.join('<li>%s<span><b>%s</b> %s</span></li>' % (dash, a, b) for a, b in EXT)

t = open('template.html').read()
t = t.replace('/*NBCSS*/', css).replace('<!--SPRITE-->', sprite).replace('__SYS__', sys_svg)
t = t.replace('<!--ICONS-NEW-->', icons_new).replace('<!--ICONS-SHARED-->', icons_shared).replace('<!--EXTENDS-->', ext)
open(sys.argv[1], 'w').write(t)
print(len(t), 'bytes')
