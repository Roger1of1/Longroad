import json, sys, html
d = json.load(open('nb-paths.json'))
I, X = d['icons'], d['extra']
P = lambda ps: ''.join('<path d="%s"/>' % p for p in ps)
defs = ''.join('<g id="i-%s">%s</g>' % (k, P(v)) for k, v in I.items())
defs += ''.join('<g id="x-%s">%s</g>' % (k, P(v)) for k, v in X.items() if k != 'arrow')
sprite = '<svg width="0" height="0" style="position:absolute" aria-hidden="true" focusable="false"><defs>%s</defs></svg>' % defs

SET = [('settings', 'Settings', 'Header, top left. Three sliders, knobs left open.'),
       ('slope', 'Slope', 'Readiness entry. The dot is you on the hill.'),
       ('weather-clear', 'Weather, clear', 'A good focus window is open.'),
       ('weather-cloudy', 'Weather, cloudy', 'A dip is coming.'),
       ('weather-rain', 'Weather, rain', 'In a dip. Go for a walk.'),
       ('body-age', 'Body age', 'The backpack the walker carries.'),
       ('todays-road', 'Today’s road', 'Walked so far, then dashes ahead.'),
       ('focus', 'Focus', 'Start focus. An open book.'),
       ('check-in', 'Check-in', 'How do you feel? A pencil, mid-line.'),
       ('info', 'Info', 'Plain-words explanations.')]
cells = ''.join(
    '<li class="icell"><svg class="ic ic-l" viewBox="0 0 32 32" role="img" aria-label="%s icon"><use href="#i-%s"></use></svg>'
    '<div class="nm"><svg class="ic ic-s" viewBox="0 0 32 32" aria-hidden="true"><use href="#i-%s"></use></svg><code>%s</code></div>'
    '<span>%s</span></li>' % (n, k, k, k, html.escape(r)) for k, n, r in SET)
iconset = '<ul class="icons">%s</ul>' % cells

dash = '<svg viewBox="0 0 40 6" aria-hidden="true"><use href="#x-grabber"></use></svg>'
RULES = [
 ('Type.', 'Alegreya Sans for words, with its old-style figures inside sentences (“usual 41–55”). Reddit Mono Light for every measured value, so numbers line up and read as recorded; its zero is plain, not slashed, so figures read as a field log rather than code. Alegreya Sans SC for entry labels. Reenie Beanie is a pencil note, used at most twice per screen and never for anything you must read to use the app.'),
 ('Color.', 'Graphite ink on cool notebook paper, with an apricot double margin rule. Fountain-pen blue marks only what you can tap or what the app marked for you. Data washes come from the painting: apricot for clear, lavender for cloudy, slate for rain. Coral stays in the painting, on the person.'),
 ('Icons.', 'Inked on a 32-unit grid as filled shapes, not stroked lines: each stroke swells to about 1.8 units after the pen lands and thins to 0.5 as it lifts. Circles overshoot their start like a pen loop. At most one solid dot per icon, no fills, no shading. Same weight at 24 pt as at 72 pt.'),
 ('Entries.', 'Every readout is a dated entry with the same four parts: a small-caps label with when it was noted, one plain sentence, a measurement line (value, micro-mark, context), and a chevron. Value, mark and context start on the same three columns in every entry, so the eye can run down them. The micro-mark is the detail chart in miniature, so opening an entry feels like turning to its page.'),
 ('Details.', 'A faint printed graph grid. Icons hang in the margin column. One strip of masking tape, holding the painting. A pencil ring around today’s tier. Hatching means “your usual range” in charts and “hidden” for private numbers. Confidence is a tally of three marks with a small-caps word, never a colored badge. Data is printed precisely; only people-made marks are inked.'),
 ('Other screens.', 'Focus session: a clean sheet of graph paper, the timer in Reddit Mono Light, the open book in the margin. Check-in: one ruled line to write on and three answer chips under the pencil. Settings: margin icons and ruled rows, never gray grouped lists. Widgets stay picture-only.'),
]
rules = '<ul>%s</ul>' % ''.join('<li>%s<span><b>%s</b> %s</span></li>' % (dash, a, html.escape(b, quote=False)) for a, b in RULES)

arrow = ''.join('<path d="%s"/>' % p for p in X['arrow'])
t = open('template.html').read()
t = t.replace('<!--SPRITE-->', sprite).replace('<!--ICONSET-->', iconset).replace('<!--RULES-->', rules).replace('__ARROW__', arrow)
open(sys.argv[1], 'w').write(t)
print(len(t), 'bytes')
