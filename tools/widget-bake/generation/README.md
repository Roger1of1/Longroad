# How the drawn widget frames were generated (provenance, not a build step)

Committed on 20 November 2026 so a reviewer can see exactly how the frames in `tools/widget-bake/drawn-frames/` and
`tools/widget-bake/drawn-sequences/` were made. They ran in a cloud session's scratch folder between 17 and 19 November 2026
and are copied here unchanged. Nothing in the app, the widget or `bake.sh` imports them.

| Folder | What it made | Notes |
| --- | --- | --- |
| `replicate/` | The calls to Replicate (`run.py`: one prediction; `poll.py`; `img.py`: image models) | The API token is read from a local file outside the repository (`../rep/.token` in the scratch layout) and sent only in the request header; it was never committed |
| `loops/` | The first drawn loops (walk, stand), 18 November | `NOTES.md` is also committed as `tools/widget-bake/drawn-frames/NOTES.md`; `ledger.md` lists every paid generation |
| `loops2/` | The seated, knees and yawn loops, 18 November | `NOTES.md` is also `tools/widget-bake/drawn-frames/NOTES-loops2.md` |
| `sequences/` | Sequences A (walk, stop, stretch), B (tired yawn) and C (seated stretch, not used yet), 19 November | `plans/` holds each sequence's cut list; `NOTES.md` has every segment, join and measure |

Method, in short: the illustrator's child (her original parts, `Widget/DrawnFigure/PROVENANCE.md`) is placed on a flat blue key,
Google Veo 3.1 (image-to-video on Replicate) animates it with a first and a last frame, the frames are matted from the blue key
(`claude/v3-figure-frames`: `tools/figure-frames/ingest/matte.py --background blue`), placed on one canvas at 0.48 px a figure
unit, and cut together at 12 frames a second. `drawn_bake.py` then turns them into the timer fonts (10 fps relay lanes for the
sequences since 19 November 2026).

The scripts keep the scratch layout's relative paths (`seq/`, `loops/`, `bake/`, `wt-frames/`), so they do not run from here
as they are. Re-running them costs money on Replicate (about $0.20 a second of video for Veo 3.1; totals in each `ledger.md`).
