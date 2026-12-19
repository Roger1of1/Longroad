# Art brief for the full-screen picture (13 November 2026)

Roger, 13 November 2026, after using the prototype: the direction is approved, and "现在的地图背景，然后以及地面，还有那个天气都
非常的不好" (the background, the ground and the weather look poor), "首先你告诉我一下需要画什么" (first tell me what needs
painting). The sky, the ground and the sky's pieces in the app are still procedural stand-ins
(`Sources/SceneRendering/Resources/watercolor-*.png`); by D-UI-2 the final picture is painted by a person. This is the list
for the illustrator. Her own copy, in Chinese, is "第五批：整屏的画" in the parts document Roger shares with her; it replaces
the earlier fourth batch, which was sized for the framed picture.

`longroad-fullscreen-template.png` is the canvas at full size with its zones marked (the labels are in Chinese, for her);
`template.html` is its source (shot at 660 x 1434 pt, scale 2).

## The canvas

- Portrait, 1320 x 2868 px (the largest iPhone, 440 x 956 pt at scale 3). Other phones crop a little: nothing that matters
  within 60 px of an edge.
- The top 29 % (0 to 832 px) is for the verdict and its why line: calm and even, no cloud edges or heavy strokes. The words
  are dark by day and light by night.
- The ground's low end is at 2028 px (0.707 of the height). The slope's line runs from x = 282 to x = 1038 px (0.214 to 0.786
  of the width) and is drawn by the app in four tiers: flat, gentle (5 degrees, 66 px of rise), uphill (11 degrees, 147 px),
  steep (18 degrees, 245 px; its top at 1783 px).
- Below 2418 px the actions strip covers the picture.
- The figure stands on the line: the child about 640 px tall, the grown-up about 765 px.
- The sky's piece is placed by the app at (1043, 1044) px or mirrored at (277, 1044) px, on the side the figure is not on.

## What to paint

| # | What | Files | Size (px) | Notes |
|---|---|---|---|---|
| 1 | Sky, opaque | `sky-{clear,cloudy,rain}-{day,night}.png` (6) | 1320 x 2868 | Colour and mood only: no sun, moon or large clouds in it. Paint down to at least 2100 px. Day and night of one weather share a composition: the app crossfades them at dusk and dawn. |
| 2 | Ground, opaque | `ground-day.png`, `ground-night.png` | 1320 x 1150 | Filled edge to edge; the app cuts it along the slope's line. No direction or repeat in the texture; a step darker than the sky. |
| 3 | Sky pieces, transparent | `sun.png`, `moon.png` | 720 x 720 | Centred, with a transparent margin: the sun's rays turn slowly. |
|   |   | `cloud-day.png`, `cloud-night.png` | 840 x 520 | "Cloudy" is the cloud laid over the sun: it must cover half of it. |
|   |   | `rain-day.png`, `rain-night.png` | 720 x 440 | The rain cloud with its streaks. |
|   |   | `stars.png` (optional) | 720 x 720 | Three to five stars. |
| 4 | Optional scenery, transparent | far hills (1320 wide), two or three grass tufts, two or three stones, a small milestone or signpost | free | Placed by the app. The milestone would stand at the figure's feet for "Day so far". The app ships without these. |

Not to paint: the figure (all three bodies exist), the shadow under the feet (the app darkens the ground's own colour), the
slope's line and the words.

Colour: the figure is the most saturated thing in the picture (yellow coat, red scarf); the sky and the ground stay below it.
Night is darker overall but never black: the figure must stay readable.

Delivery: PNG, sRGB, the names above, or a layered PSD with one layer a piece. A first trial of three pieces (the clear day
sky, the day ground, the sun) before the rest.

## Taking the art in (for the next session)

The stand-ins are 760 x 580 (skies), 760 x 420 (ground), 360 x 360 (sun, moon), 420 x 260 (cloud) and 360 x 220 (rain). The
painted files are larger and of another aspect: the full-screen composition (`SceneComposition.fullScreen`) should take the
tall skies as they are, and the framed composition and the widgets either crop them or keep the stand-ins until she paints
those too. That is a change of drawing: a SceneRendering version bump with its fingerprints, and the app probe's picture
checks run on the new files.
