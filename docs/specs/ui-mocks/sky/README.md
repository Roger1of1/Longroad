# The picture's light through the day (D-UI-17, 9 November 2026)

Roger, whose iPhone is in Dark appearance, saw Home at 8:58 with a dark navy sky and the sun
(`docs/ui-screenshots/home_en_dark_default.png` before this change) and read it as "night mode in the daytime". Asked whether
the picture should follow the real time of day in Dark appearance, he answered: "按真实时间，现在这个完全没有体验感，我想看看真实用起来的感觉".

So the picture is lit by the local time of day in both appearances; the appearance only colours the page and the cards around
it. Each sheet shows Home's picture in its frame on the light pad (top row) and the dark pad (bottom row):

| File | Weather | Times |
| --- | --- | --- |
| `sky-times.png` | Clear | 06:15 dawn, 09:00 day, 17:15 late afternoon, 18:00 sunset, 18:45 dusk, 22:00 night |
| `sky-times-cloudy.png` | Cloudy | 09:00, 18:00, 18:45, 19:15, 22:00 |
| `sky-times-rain.png` | Rain | 09:00, 18:00, 18:45, 19:15, 22:00 |

Drawn off the Mac by `tools/watercolor-art/render_sky_times.py` from the app's own art and masks, with copies of the app's
hours (`SceneRenderingConstants.Daylight`) and colours (`WatercolorArt.Daylight`); the figure stands in the PSD's drawn pose.
The Mac round's screenshot tour shows the app itself at 09:00, 18:00 and 22:00 in both appearances (`home-sky0900`,
`home-sky1800`, `home-sky2200`).

What it does:

- **Day (07:30–16:30):** the painting exactly as before in the light appearance, now in the dark appearance too.
- **Dusk:** from 16:30 the sky and the hill warm (a multiplied glow, strongest at 18:00); the sun turns orange, sinks a little and
  fades by 18:45; from 18:00 the night painting comes down from the top of the sky, so the horizon keeps its warmth longest; the
  pencil line turns chalky as it gets dark. Under cloud or rain the glow is muted.
- **Night (19:45–04:45):** the night painting (what the dark appearance used to draw all day) with a crescent moon and three
  small stars in the sun's place, the figure in a slightly cool light.
- **Dawn:** the same in reverse, paler and pinker, the night lifting from the top.
- **On the dark pad** the picture's wash now fades into the pad on every side (an 8-pt soft inner edge in the dark recess
  mask), so a bright daytime painting does not end in a hard bright line.
- **Hours:** fixed civil hours on the phone's clock (the app asks for no location, so it knows no sunrise or sunset). Widgets
  get entries on the twilights' half hours inside the same timeline, so they ask iOS for no more reloads.

The moon and stars are generated in the watercolor manner (`tools/watercolor-art/build_scene_art.py`) until the illustrator
paints them, like the sun and the clouds.
