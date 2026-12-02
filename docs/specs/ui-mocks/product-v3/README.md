# Product v3 prototype (13 November 2026)

The design source for [the product v3 plan](../../../plans/2026-11-13-product-v3.md): the scene as Home, the notebook hub
and a metric's page, as one interactive page.

- `index.html`: open it in a browser. On a wide window the panel beside the phone changes the state (weather, time of day,
  slope, the day's figure, posture, place on the road, the notebook's paper); on a phone it fills the screen. Tap an
  annotation, the sky's piece or the figure to open that page; tap the notebook button or swipe up for the notebook; drag
  along a chart to read it. URL parameters set the same states (`?open=nb&view=week`, `?open=recovery`,
  `?weather=rain&tier=steep&body=old&time=dusk&pose=rest&u=0.85`).
- Both languages are in it: it follows the browser's language, the link at the foot of the notebook switches, and
  `?lang=zh` or `?lang=en` sets it. In Chinese the hand notes are printed upright in the text face, as in the app
  (D-UI-14 item 4). On a phone, tapping the date steps through other days.
- The motion is D-UI-18's: the picture blooms in, the words settle in a short stagger, a chart's line is written once;
  nothing bounces, and with Reduce Motion nothing moves.
- `shots/`: the screens as rendered here (402 x 874 pt). `overview.jpg` is six of them side by side, `overview-zh.jpg` four in Chinese.
- `a/`: the app's own assets, copied: the fonts (`Shared/Fonts`, `App/Fonts`), the stand-in washes and sky pieces
  (`Sources/SceneRendering/Resources/watercolor-*.png`) and the figure as sprites of the app's own poses (`fig-*.png`,
  `head-*.png`), made by `sprites.py` from `tools/figure-rig/app-probe/run.sh export-home` exports of the three bodies
  drawn with `tools/watercolor-art/figure_parts.py`. Nothing is generated; the scenery is still the stand-in art.

**The notes on the picture, second version (13 November 2026, after Roger's look: "这些标记…有点缺乏重心，或者是莫名其妙…做的
融入自然，然后别人又能看到").** Each note is one line, a quiet name and its value ("Energy · Clear until 2:39 PM"), set beside
what it names and tied to it by a thin leader with a dot: the sky's piece, the figure's head (its sentence alone, "An
old-timer's day"), the slope's line (Recovery) and the feet (Day so far). The second lines (the focus time, the milliseconds,
the steps) are gone from Home: they live in the notebook. The two notes on the ground stand on different halves of the road; the
sky's note rises beside its piece when a tall figure stands near, and never crowds the verdict. `shots/home-notes-v31-zh.jpg`
and `shots/home-notes-v31-en.jpg` show it; the earlier `shots/home*.jpg` show the first version.

**The notes left the app's Home (1 December 2026, D-UI-23).** Roger, on the Beta: "人上面有那个 energy you today recovery 那些东西，
完全就是就是一个累赘，完全就是遮住的，一点用都没有。那一块要整个去掉，就整个 app 给它做的干净一点" (the notes over the figure are a burden
and cover it; remove the whole block). The app's scene Home has no notes, leaders or list of notes since then: the readings are
the notebook's Today cards, and the handle stands between the ground line's low end and the strip. This prototype still draws
the notes; it is kept as the record of the design, not as the app's Home.

**The composition, `?comp=` (21 November 2026).** `comp=b`, the default, is the composition decided on Roger's look at the gaps
(`docs/reviews/2026-11-21-ui-plan-scene-home.md`); `comp=now` is the picture as it was before, kept for comparison. The decision
in three lines:

1. The figure keeps its size ("人太大了不精致"); the ground's low end goes from 0.707 to 0.75 of the height and the figure with it;
   the sky's piece stays at 0.364 (the piece following the text was rejected).
2. The ground's low end keeps 112 pt over the foot's top (foot top = height - max(bottom inset - 6, 0) - 78, the app's
   arithmetic, never a measure); it binds on 375 x 667 and 390 x 844 pt, not on 402 x 874.
3. The Notebook's handle stands in the band between the lowest ground note and the strip: a 36 x 5 pt grabber in the ground's
   ink and, until the Notebook has been opened three times, "Swipe up for the Notebook" / "上滑打开笔记本"; full, grabber only
   or nothing, by the room there is; a tap opens the Notebook.

More parameters for checking it: `?screen=375x667` (the small phone, bottom inset 0; `?inset=` overrides the bottom inset),
`?handle=full|grip|none` forces the handle's mode, `?opens=3` shows the handle after its caption's life, `?long=1` sets long
words in the verdict and on the slope's note. The strip now has the app's foot metrics (a 64 pt card, 14 pt under it, over the
bottom inset less 6). `shots/home-comp-b-*.jpg` show the decided composition (English and Chinese at 402 x 874, Chinese rain on
the steep slope at 375 x 667, English at night).

What is real and what is not: the layout, type, colours, words and interaction are the design; the numbers are the UI
tests' sample values; the scene is composed in the browser from the app's images, not by the app's renderer, so the
figure does not walk (it breathes) and the sky's motion is approximate.
