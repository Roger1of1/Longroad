# Picture 2 review renders (10 November 2026)

Renders of Home's picture before and after the "picture 2" composition (the figure is the subject: 38 % of the frame's height,
feet on a ground line a fifth of the way up, the road in the middle 57 %, the sky's piece on the half the figure is not in) and
the contact shadow (a pool of the hill's own pigment under the figure). They are made off the Mac from the app's own poses and
the composition copied from the Swift, so they preview the Mac round; they are not screenshots. Her painted parts and the
stand-in washes only; nothing generated.

| File | Shows |
|---|---|
| `slopes-before-after.jpg` | Rows alternate before (main line) and after, for the four slope tiers (0, 5, 11, 18 degrees), the figure at 15 %, 50 % and 85 % of the road, by day, light pad. The sun jumps to the left once the figure passes the middle (in the app it dissolves over 1.6 s). |
| `slopes-night-dark-pad.jpg` | The same tiers at 22:00 on the dark pad, before and after. |
| `skies-day-dusk-night.jpg` | Clear, cloudy and rain at 10:30, 18:00 and 22:00, before and after. |
| `shadow-close-up.jpg` | The feet close up: a walk with and without the pool, a stand by day, at dusk (longer, lighter), at night, under cloud and rain, and with the sun ahead or behind. |
| `sky-life.gif` | The living sky, real time, 12 s at 6 frames a second (the app draws up to 30): the clear sun's rays breathe and turn, the clouds sway a few points about their places, the rain falls under its swaying cloud, the night's stars twinkle. A GIF palette dulls the colors; the figure is not drawn. |
| `bodies-before-after.jpg` | The three bodies Release draws (child, grown-up in her long coat, older man) by day on the gentle slope at 15, 50 and 85 % of the road. Before: the first picture 2 (child 38 % of the frame, the grown-up fitted down to 0.806 so she was 36 %, shorter than the child's 38 %). After: one common scale (child 34 %, grown-up 41 %, older man 34 %). |
| `running-and-seated.jpg` | Release's `running` and `resting` postures through two seconds. |

Limits: Release's manifest draws `running` and `resting` as the walk and a stand, so these are not a real run or a figure seated
on the ground; the other branches bring those. The pool's rule for a seated figure and for a leap is covered by synthetic poses
in `Tests/SceneRenderingTests/FigureGroundShadowTests.swift` instead. The dissolve is a timeline, not a still: its timing is
tested in `WeatherPlaceDissolveTests.swift`.

Regenerate (a Python with numpy and Pillow, run with -I):

    tools/figure-rig/app-probe/run.sh export-home /tmp/walk-gentle.json walking:3 --slope gentle   # likewise flat, uphill, steep, standing:4, running:4, resting:4
    python3 -I tools/watercolor-art/render_picture.py stills --poses /tmp/walk-{flat,gentle,uphill,steep}.json --out slopes-before-after.jpg
    python3 -I tools/watercolor-art/render_picture.py stills --poses /tmp/walk-{flat,gentle,uphill,steep}.json --dark --time 22:00 --u 0.5 --out slopes-night-dark-pad.jpg
    python3 -I tools/watercolor-art/render_picture.py skies --poses /tmp/walk-gentle.json --out skies-day-dusk-night.jpg
    python3 -I tools/watercolor-art/render_picture.py shadow --poses /tmp/walk-gentle.json /tmp/standing-gentle.json --out shadow-close-up.jpg
    tools/figure-rig/app-probe/run.sh export-home /tmp/body-middle.json walking:4 --slope gentle --body middle   # likewise old
    python3 -I tools/watercolor-art/render_picture.py bodies --poses /tmp/walk-gentle.json /tmp/body-middle.json /tmp/body-old.json --out bodies-before-after.jpg --scale 0.24 --at 3.0
    python3 -I tools/watercolor-art/render_picture.py sky --out sky-life.gif --seconds 12 --fps 6      # no poses needed
    python3 -I tools/watercolor-art/render_picture.py frames --poses /tmp/running-gentle.json /tmp/resting-gentle.json --start 2 --end 4 --count 6 --whole --out running-and-seated.jpg
