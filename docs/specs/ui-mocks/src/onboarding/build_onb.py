"""Build nb-onboarding.html: shared Field Notebook marks (nb-paths.json) + the new onboarding marks (onb-paths.json).

Run: python3 strokes.py nb-paths.json onb-paths.json && python3 build_onb.py <out.html>
"""
import json, sys, html
base = json.load(open('nb-paths.json'))
onb = json.load(open('onb-paths.json'))
P = lambda ps: ''.join('<path d="%s"/>' % p for p in ps)

SHARED = ['weather-clear', 'weather-cloudy', 'weather-rain', 'focus', 'info', 'close', 'chevron']
SHARED_X = ['grabber', 'tier-flat', 'tier-gentle', 'tier-uphill', 'tier-steep', 'ring', 'hill', 'walker']
defs = ''.join('<g id="i-%s">%s</g>' % (k, P(base['icons'][k])) for k in SHARED)
defs += ''.join('<g id="x-%s">%s</g>' % (k, P(base['extra'][k])) for k in SHARED_X)
defs += ''.join('<g id="i-%s">%s</g>' % (k, P(v)) for k, v in onb['icons'].items())
defs += ''.join('<g id="x-%s">%s</g>' % (k, P(onb['extra'][k])) for k in ('arrow-slope', 'arrow-sky', 'arrow-tap'))
sprite = '<svg width="0" height="0" style="position:absolute" aria-hidden="true" focusable="false"><defs>%s</defs></svg>' % defs

NEW = [('back', 'Back, in the page header’s margin.'),
       ('band', 'WHOOP: a strap laid flat, pod in the middle.'),
       ('watch', 'Apple Watch: case, straps, crown.'),
       ('heart', 'Heart rate and resting heart rate.'),
       ('walk', 'Steps, walking, stand-up reminders.'),
       ('run', 'Workouts and cardio fitness.'),
       ('moon', 'Sleep, and the Sleep Focus.'),
       ('person', 'Birth date and sex.'),
       ('phone', 'Calculated on this iPhone.'),
       ('globe', 'Region, for life tables and holidays.'),
       ('calendar', 'Dates: birth year, Sundays, 14 days. The dot is the day.'),
       ('pulse', 'Strain alerts.'),
       ('check', 'Done: connected, requested, chosen.'),
       ('tag', 'The one-time price.'),
       ('pause', 'What stops after the trial.'),
       ('card', 'Payment info.')]
cells = ''.join(
    '<li class="icell"><svg class="ic ic-l" viewBox="0 0 32 32" role="img" aria-label="%s icon"><use href="#i-%s"></use></svg>'
    '<div class="nm"><svg class="ic ic-s" viewBox="0 0 32 32" aria-hidden="true"><use href="#i-%s"></use></svg><code>%s</code></div>'
    '<span>%s</span></li>' % (k, k, k, k, html.escape(r, quote=False)) for k, r in NEW)
newicons = '<ul class="icons">%s</ul>' % cells

dash = '<svg viewBox="0 0 40 6" aria-hidden="true"><use href="#x-grabber"></use></svg>'
EXT = [
 ('Numbered pages.', 'Each step is a fresh page with the margin rule and grid. The header keeps Home’s layout: Back hangs in the margin where Settings sits on Home, then the page name in small caps with its page number, like an entry’s label and stamp.'),
 ('Ruled tally for progress.', 'The confidence tally run on to ten marks, in gates of five (four strokes and a strike), on a printed rule. Marks so far are pen blue, the rest faint. It replaces iOS page dots and reads at a glance: one gate and two is page 7.'),
 ('Page turn.', 'Continue slides the next page over the last one with a soft edge shadow; Back lifts it away. Off with Reduce Motion. Primary buttons sit where Start focus sits on Home, so the thumb never moves.'),
 ('Tour cells.', 'The slope page reuses the Slope sheet’s four-tier scale with the pencil ring. The sky and focus pages use the same cell for weather and read-then-walk. Each taped scene is captioned Example, and one pencil arrow points at the part being explained (two pencil marks per screen at most).'),
 ('Ruled rows with margin icons.', 'For anything listed: what Health reads, Apple Watch at night, the two night sources. One plain sentence per row, the icon in the margin. Settings can use the same row, so there is still no gray grouped list.'),
 ('Field rows.', 'About you: label plus where the value came from (“from Health”), then the value printed; the birth year in Reddit Mono. A row you can change is pen blue with a chevron and opens a half-height version of the Home sheet, the choice checked in pen.'),
 ('Terms ledger.', 'The trial terms as a ledger: label, dotted leader, printed value (14 days, $8.99, none), then one line in plain words. The price is a recorded figure, not a badge.'),
 ('Road timeline.', 'The first weeks hang on a dashed road in the margin, the first dot filled in pen: the today’s-road micro-mark stood on end, so “the road ahead” means the same thing everywhere.'),
 ('Counted and not counted.', 'The duplicate-steps page reuses Body age’s “What moves it” list with small-caps verdicts, then a three-line numbered how-to with pen-blue figures.'),
 ('Done states.', 'A check entry in pen (“WHOOP, connected 10:02 AM”) replaces the button that caused it. No toasts, no green.'),
]
ext = '<ul class="extlist">%s</ul>' % ''.join('<li>%s<span><b>%s</b> %s</span></li>' % (dash, a, html.escape(b, quote=False)) for a, b in EXT)

t = open('template.html').read()
for k, v in (('<!--SPRITE-->', sprite), ('<!--NEWICONS-->', newicons), ('<!--EXTENDS-->', ext)):
    assert k in t, k
    t = t.replace(k, v)
open(sys.argv[1], 'w').write(t)
print(len(t), 'bytes')
