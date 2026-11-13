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

What is real and what is not: the layout, type, colours, words and interaction are the design; the numbers are the UI
tests' sample values; the scene is composed in the browser from the app's images, not by the app's renderer, so the
figure does not walk (it breathes) and the sky's motion is approximate.
