"""Assemble ui-dirs/nb-focus.html from the approved notebook (read-only) and this folder's new marks."""
import json, re, sys, html, os

HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.dirname(HERE)
nb = open(os.path.join(ROOT, 'ui-dirs', 'notebook.html')).read()
base = json.load(open(os.path.join(ROOT, 'nb-notebook', 'nb-paths.json')))
new = json.load(open(os.path.join(HERE, 'paths.json')))

P = lambda ps: ''.join('<path d="%s"/>' % p for p in ps)
defs = ''.join('<g id="i-%s">%s</g>' % (k, P(v)) for k, v in base['icons'].items())
defs += ''.join('<g id="x-%s">%s</g>' % (k, P(v)) for k, v in base['extra'].items() if k != 'arrow')
defs += ''.join('<g id="i-%s">%s</g>' % (k, P(v)) for k, v in new['icons'].items())
defs += ''.join('<g id="f-%s">%s</g>' % (k, P(v)) for k, v in new['figs'].items())
defs += ''.join('<g id="x-%s">%s</g>' % (k, P(v)) for k, v in new['extra'].items())
sprite = '<svg width="0" height="0" style="position:absolute" aria-hidden="true" focusable="false"><defs>%s</defs></svg>' % defs

base_css = re.search(r'<style>(.*?)</style>', nb, re.S).group(1).strip('\n')
sys_svg = re.search(r"var SYS = '(.*?)';", nb).group(1)

fig = lambda n, cls: '<svg class="%s" viewBox="0 0 36 46" aria-hidden="true"><use href="#f-%s"></use></svg>' % (cls, n)
icon = lambda n, cls: '<svg class="ic %s" viewBox="0 0 32 32" aria-hidden="true"><use href="#i-%s"></use></svg>' % (cls, n)

RATE = [('rate-drag', 'Dragging', 'Bent over, arms hanging, the back foot dragging its toe.'),
        ('rate-tired', 'A bit tired', 'Standing, head and shoulders a little low.'),
        ('rate-okay', 'Okay', 'An easy walk.'),
        ('rate-good', 'Good', 'A brisk stride, head up, arms swinging.'),
        ('rate-full', 'Full of energy', 'A skip, both arms up and open.')]
figs = ''.join('<li><svg class="big" viewBox="0 0 36 46" role="img" aria-label="%s figure"><use href="#f-%s"></use></svg>'
               '<div class="nm">%s<code>%s</code></div><b>%s</b><span>%s</span></li>' % (w, k, fig(k, 'sm'), k, w, html.escape(d)) for k, w, d in RATE)
POSES = [('pose-read', 'Reading', 'On the rock, book in hand.'),
         ('pose-walk', 'Walk break', 'The same easy walk as Okay.'),
         ('pose-run', 'Exercise', 'The hat swaps for a headband that streams back into a line.'),
         ('pose-stand', 'Ended', 'Standing, waiting for your rating.')]
poses = ''.join('<li><svg class="big" viewBox="0 0 36 46" role="img" aria-label="%s pose"><use href="#f-%s"></use></svg>'
                '<div class="nm">%s<code>%s</code></div><b>%s</b><span>%s</span></li>' % (w, k, fig(k, 'sm'), k, w, html.escape(d)) for k, w, d in POSES)
poses += ('<li><svg class="big" viewBox="0 0 60 92" role="img" aria-label="Tall pencil ring" style="fill:var(--pen)"><use href="#x-ring-tall"></use></svg>'
          '<div class="nm"><code>ring-tall</code></div><b>Pencil ring, tall</b><span>The tier ring stood up. Circles the figure you picked.</span></li>')
ICONS = [('walk', 'Walk break', 'Margin icon for the walk break. The walker, small.'),
         ('run', 'Exercise', 'Margin icon for an exercise session, headband on.'),
         ('bell', 'Notification', 'Heads the landing card. The clapper is its one dot.'),
         ('end', 'End focus', 'On the End focus button. A square, one stroke.'),
         ('check', 'Check', 'Ticks a box, confirms a rating. Inked in pen blue.')]
icons = ''.join('<li class="icell"><svg class="ic ic-l" viewBox="0 0 32 32" role="img" aria-label="%s icon"><use href="#i-%s"></use></svg>'
                '<div class="nm">%s<code>%s</code></div><span>%s</span></li>' % (n, k, icon(k, 'ic-s'), k, html.escape(d)) for k, n, d in ICONS)


def ring(p):
    import math
    r = 8.5; c = 2 * math.pi * r
    return ('<svg class="p-ic" viewBox="0 0 22 22" aria-hidden="true"><circle cx="11" cy="11" r="8.5" style="fill:none;stroke:rgba(244,245,241,.22);stroke-width:2.6"/>'
            '<circle cx="11" cy="11" r="8.5" transform="rotate(-90 11 11)" style="fill:none;stroke:#F4F5F1;stroke-width:2.6;stroke-linecap:round;stroke-dasharray:%.1f %.1f"/></svg>' % (c * p, c))


pfig = lambda n: '<svg class="p-fig" viewBox="0 0 36 46" aria-hidden="true"><use href="#f-%s"></use></svg>' % n
pic = lambda n: '<svg class="p-ic" viewBox="0 0 32 32" aria-hidden="true" style="fill:#F4F5F1"><use href="#i-%s"></use></svg>' % n
DI = [('Compact · reading', pfig('pose-read') + ring(0.2), 184, 'The ring is the system’s timer style. It fills as the stretch goes by, like the page.'),
      ('Compact · walk break', pfig('pose-walk') + ring(0.4), 184, 'Same ring, filling as you walk.'),
      ('Compact · exercise', pfig('pose-run') + pic('weather-rain'), 184, 'No timer, so the next sky change takes the ring’s place. Empty when none is due.'),
      ('Compact · ended', pfig('pose-stand') + pic('check'), 184, 'Until you rate or 15 minutes pass.'),
      ('Minimal', pfig('pose-read'), 37, 'When another app shares the island.')]
dispec = ''.join('<li><b>%s</b><div class="pillsp%s" style="width:%dpx" role="img" aria-label="%s">%s</div><span>%s</span></li>'
                 % (t, ' min' if w < 40 else '', w, t, inner, html.escape(d)) for t, inner, w, d in DI)

dash = '<svg viewBox="0 0 40 6" aria-hidden="true"><use href="#x-grabber"></use></svg>'
RULES = [
 ('Session entry.', 'A focus session is one more entry on Home, two rows tall: margin icon, small-caps label with the time the stretch began, one plain sentence, and the timer where the measurement line would sit. Weather and Today’s road stay underneath, because the sky ahead matters while you read. Start focus becomes End focus in the same spot.'),
 ('Timers are shapes.', 'Reading fills a ruled page with lines of words; the walk break moves the Today’s road mark along toward the book; exercise trails off with no end mark. Every timer fills as time passes, in the app, on the Lock Screen and in the island, so the shipped reading bar would count up instead of down. Progress is only ever said in words (Just started, Halfway through, Almost done), on screen and to VoiceOver. They are printed, not inked, because they are data. This replaces the notebook’s “timer in Reddit Mono Light”, because the spec shows no timer digits anywhere.'),
 ('Pending start.', 'For the 1.5 s cancel window the button stays put and a paper-colored fuse burns along it, so “tap again” means the same spot. The today line turns into a now line. The rock appears in the placeholder only once a reading session is starting.'),
 ('Rating figures.', 'Five inked walkers, Dragging to Full of energy, one tap, with a pencil ring around the choice (the tier ring, stood up). The same five appear on all four rating surfaces, which also settles today’s mismatch between the end sheet and the Live Activity (words and symbols for 3, 4 and 5).'),
 ('Sheets.', 'The end of a session reuses the detail sheet at half height: the cost sentence as the title, a three-column facts row with the numbers behind it, the figures, Skip. The check-in is the tall sheet: figures for how you feel, five printed boxes ticked in pen for energy, and a checkbox row for feeling unwell with its footnote. The notebook’s “three answer chips” become five figures, because the check-in records feel and energy on 1–5.'),
 ('Index card.', 'Notification landings are an index card laid on the page: the apricot double rule under its head, pale rules that the text sits on, the measurement line from Home, and Useful / Not relevant as outlined pen buttons. Close records nothing. The card is never stored or listed.'),
 ('Live Activity and Dynamic Island.', 'The Live Activity is a strip of the notebook: paper and grid, the margin rule with the posture figure inside it, the next sky change, and a plain system bar, because iOS only animates its own progress styles from a timer. On the island the ink turns to paper on black, and the trailing side is a ring, the next sky, or a check.'),
 ('Marks.', 'Five icons (walk, run, bell, end, check), five rating figures, four poses, a tall ring and three placeholder props (rock, sitter, runner), all from the same pen script: strokes.py copied unchanged, plus focus_marks.py, which builds every figure from one skeleton so they stay the same person.'),
]
rules = ''.join('<li>%s<span><b>%s</b> %s</span></li>' % (dash, a, html.escape(b, quote=False)) for a, b in RULES)

t = open(os.path.join(HERE, 'template.html')).read()
for k, v in [('/*BASECSS*/', base_css), ('<!--SPRITE-->', sprite), ('__DISPEC__', dispec), ('__FIGS__', figs), ('__POSES__', poses),
             ('__ICONS__', icons), ('__RULES__', rules), ('__HILL__', json.dumps(new['hill'], separators=(',', ':'))), ('__SYS__', sys_svg)]:
    assert k in t, k
    t = t.replace(k, v)
out = sys.argv[1]
open(out, 'w').write(t)
print(len(t), 'bytes ->', out)
