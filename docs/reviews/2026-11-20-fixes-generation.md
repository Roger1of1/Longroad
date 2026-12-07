# Review of 19 November 2026: the generation lane's fixes (20 November 2026)

The outside team's review (179 items, against `0fd5c496`) put 15 items on the AI frame generation: its provenance, rights
records, secrets and reproducibility. Each claim was checked before anything was changed. This lane worked on
`claude/sleepy-meitner-fcf9up` from `b528e6a1`; it did not touch `drawn_bake.py`, `lanes.py`, `bake.sh` or the fonts
(another lane's), nor `docs/progress.md`, `CHANGELOG.md`, `CLAUDE.md` or `docs/README.md`. No Replicate call was made and no
token was read; the scratch folder of 16-19 November was only read.

| ID | Claim | Confirmed? | Outcome |
| --- | --- | --- | --- |
| B-1 | No written record of rights: terms, uploads, her consent and its scope, AI marks | yes | `Widget/DrawnFigure/PROVENANCE.md`, new section "Rights": every upload of her work (14, 16, 17, 18, 19 November), each service's terms and whether they were read, which shipped drawing comes through which service, her agreement as recorded, the AI marks, and what Roger must obtain and decide. New finding: the standing, knees and seated chains start from Dreamina web outputs (checksums match), whose terms read on 16 November do not allow commercial use. Needs Roger |
| B-2 | The token's file lies inside the repository and is not ignored | yes (`run.py` read `generation/rep/.token`; the README called it outside the repository) | The token comes from `REPLICATE_API_TOKEN` only (`lib/replicate.py`), with a clear stop before anything is sent; `.gitignore` ignores `tools/widget-bake/generation/rep/`, `*.token` and `.token` (checked with `git check-ignore`); README fixed |
| B-3 | Cannot rerun from a clean checkout | yes (absolute paths in 6 scripts, `matte.py` on another branch, no dependency list) | Every script takes `--work DIR` (outside the repository) and finds the repository from its own path; `matte.py` and `fflib.py` copied unchanged to `tools/figure-frames/ingest/`; `requirements.txt` pinned to the venv that made the frames; `RERUN.md`. Checked without paying: the dry-run of the 23 loop and sequence requests gives the recorded ones (22 exactly, `seated-v2` with the seed 7 its command line added); the walk (30 frames), knees (30), sequence A (120) and sequence B (72) rebuild byte for byte from the clips, extraction included for `walk-v2` |
| B-4 | Yellow coat and no-blue assumptions written into the scripts | yes (`build_loop.py`, `measure.py`, `colours.py`, the clean-up in `build_walk.py`, `build2.py`, `assemble.py`, the key colour in three preps) | `outfits/child-yellow-coat.json` and `lib/outfit.py`: key colour (blue or green), the coat's hue range, colour-check regions, the walk's colour match, prompt wording. Stops with a message when a still has key-coloured paint, when the coat is not found, when a prompt names the other key |
| B-5 | Model versions not pinned or recorded; prompts and checksums missing | yes (Seedream's prompts were in the scratch folder, not the repository) | `lib/models.json` records each model's version; a paid call first checks the model's latest version against it and names it in the request; `generations.jsonl` (51 lines) reconstructs every generation of 16-19 November with inputs by SHA-256, outputs, kept or discarded and its unknowns (no version was recorded at the time; the 17 November schema's latest is given as the candidate); the seven Seedream specs are committed in `replicate/specs/` |
| B-6 | Ledger incomplete, prices assumed, no 17 November ledger | yes | `generation/ledger.md`: every day, lane and model, the 17 November stills and video tests and the 16 November Dreamina presses included: about $23.33 on Replicate (estimate) and 312 Dreamina credits; a new outfit about $15-25. The real amounts are on Replicate's billing page: **Roger to read them** |
| B-27 | Watermarks and SynthID not recorded | yes | Read from every output: every Replicate output carries a C2PA manifest (Veo's says "Applied imperceptible SynthID watermark"; Kling also an `AIGC` label); Dreamina's JPEGs none; no visible mark in any kept clip's corners; the shipped PNGs carry no metadata. Whether SynthID survives the processing is not known. In PROVENANCE.md, "Rights" |
| B-28 | Temporary paths in two committed JSON files; README says "unchanged" | yes (21 in each) | Paths made relative to the work folder (`plan_b.py` now writes them so, `extract.py` records the clip's path relatively); the rebuilt plan and `build.json` equal the edited ones byte for byte; README rewritten |
| B-29 | 476 duplicated lines | yes (`build_loop`, `colours`, `extract`, `preview`, `look` in two or three lanes, three gen scripts' machinery, two clean-ups, an `exec` of another lane's file) | One copy each in `lib/`; the gen scripts keep only their jobs. The two NOTES copies in `drawn-frames/` (earlier snapshots) were left: outside this lane's files |
| B-30 | Paid source clips only in a temporary folder | yes | `sources.sha256`: 156 files, 93 MB (18 kept outputs 41 MB, 26 uploaded inputs, 7 mattes, 8 originals, 17 discarded outputs 44 MB, 80 records). Where to keep them for good: **needs Roger** |
| B-35 | `movemap.py` prints "0, 0" when alignment fails | yes | Prints FAILED and exits 1 (tested with an empty frame) |
| B-36 | Uploads always JPEG; no overall timeout; no retries | yes | MIME type from the extension; a 30-minute deadline with `poll.py` to pick up later; GET retried with back-off, a POST only on 429 (never one that may have started a paid prediction) |
| B-38 | Unused sequence C plan not marked | yes | `"used": false` in `seatedStretch.json` (`plan_c.py` writes it; the rest of the file unchanged) |
| B-41 | Sub-commands without help; exit codes only in comments | yes, for the generation scripts | Every generation script answers `-h` and states its exit codes (0 done, 1 check failed or input missing, 2 usage); `drawn_bake.py` and the widget-sim tools are another lane's |
| B-42 | ~200-character single-line file lists in `Package.swift.linux` | yes | Wrapped; `swift package dump-package` gives the same output before and after |

**Needs Roger:**
1. The Dreamina-made key poses in the shipped standing, knees and seated chains: get Dreamina's commercial permission, or
   regenerate them on a route whose terms allow it (PROVENANCE.md, "Rights", "To decide" 1).
2. The illustrator's written consent and its scope (derivatives, commercial use, credit, review, training), and D-UI-21's
   open point (frames as generated, or after she corrects them). *Settled on 5 December 2026: Roger, "她已经全部授权了不要折腾了"
   (progress, "Owner to-dos", item 3).*
3. The terms of Replicate, Google (Veo) and BytePlus (Seedream, Seedance): replicate.com, policies.google.com and
   docs.byteplus.com do not resolve from this session, so they were not read.
4. The real amounts on Replicate's billing page, to replace the estimates in `ledger.md`.
5. A durable place for the 93 MB of paid source material listed in `sources.sha256`.

**Not done:** the 17 November stills' own crops and mattes were made by hand in November; `replicate/make_asset.py`
(brought in) gives the shipped stills' origins but not their bytes, because they were made with Pillow 12.3.0.
