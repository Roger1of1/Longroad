# How the drawn widget frames were generated, and how to run it again

These scripts made the frames in `tools/widget-bake/drawn-frames/` and `tools/widget-bake/drawn-sequences/` between 16 and
19 November 2026 in a cloud session's scratch folder. They were committed on 20 November 2026 as they ran, then made
runnable from a clean checkout the same day (the review of 19 November, items B-2 to B-6, B-28 to B-30, B-35, B-36, B-38,
B-41). The ages lane (`ages/`) made the grown-up's and the older man's loops and the runs in `tools/widget-bake/drawn-ages/`
from 26 November 2026; its tools, notes and ledger were brought into the repository on 27 November 2026. Nothing in the app, the widget or `bake.sh` imports them; their
output is the input of `drawn_bake.py`.
A new outfit: [RERUN.md](RERUN.md). Rights in what they made: `Widget/DrawnFigure/PROVENANCE.md`, "Rights".

| Path | What |
| --- | --- |
| `lib/` | shared: `workdir.py` (`--work`, paths, exit codes), `replicate.py` (the API: token, versions, retries, records), `outfit.py` (the outfit's colours), `models.json` (model versions and prices), `extract.py` (decode and matte a clip), `build_loop.py` (frame helpers, the clean-up), `preview.py`, `colours.py`, `look.py` (checks) |
| `outfits/` | one JSON file per outfit: the key colour, the coat's hue range, the colour-check regions, prompt wording (`child-yellow-coat.json`: the November child) |
| `replicate/` | the stills lane of 17 November: `run.py` (the four-model video comparison and the Seedance in-betweens), `img.py` (Seedream 5 Pro) with its seven `specs/`, `poll.py` (pick up a prediction later), `make_asset.py` (crop a matted still, scale it to the widget's resolution and record where figure space's origin falls: the lane's last step), `brighten_walk.py` (bring the illustrator's walking child to the generated drawings' colour) |
| `loops/`, `loops2/`, `sequences/` | the lanes of 18 and 19 November: each `tools/` (its own steps), `NOTES.md` (every decision and measure), `ledger.md` (its paid generations); `sequences/plans/` the cut lists (`seatedStretch.json` is sequence C: made, `"used": false`, not baked) |
| `ages/` | the ages lane, from 26 November 2026 (the grown-up, the older man and the runs; work folder `ages/`): `tools/` (first frames from the parts lab's rig, `keyposes.js` and `prep.py`; the paid clips, `gen.py`; then the rounds' clean-up and fixes), `review/` (the frame checks and the still-scarf note of 2 December 2026), `NOTES.md` (every decision and measure), `ledger.md` (its paid generations, a $40 budget) |
| `generations.jsonl` | every paid generation, one JSON line: service, model, version, prediction, time, inputs by name and SHA-256, outputs, kept or discarded. The November lines are reconstructed (`"reconstructed": true`, unknowns listed); new runs append their own |
| `ledger.md` | what the first outfit cost, by day, lane and model (estimates), and what a new one should |
| `sources.sha256` | checksums and sizes of the paid source material (kept clips, uploaded inputs, mattes, records) as it lies in the scratch folder |
| `requirements.txt` | the Python packages, pinned to the versions that made the frames |
| `../../figure-frames/ingest/matte.py`, `fflib.py` | the matte, copied unchanged from branch `claude/v3-figure-frames` (commit `4dfb3765`) to the path it has there |

## Running

- **A work folder outside the repository** holds one run: `--work DIR` on every script (or `LONGROAD_GEN_WORK=DIR`). Inside
  it each lane has its folder, named as in November: `bake/` (the stills lane), `loops/`, `loops2/`, `seq/`. A script
  refuses a work folder inside the repository. The November one is the cloud session's scratch folder, listed in
  `sources.sha256`; it is not durable.
- **Python 3.13 and the packages in `requirements.txt`**, plus `ffmpeg` and `ffprobe` on the PATH. Run every script with
  `python3 -I` (isolated: nothing is imported from the working folder).
- **The Replicate token** is read from the environment variable `REPLICATE_API_TOKEN` and only put in the request header;
  a script without it stops before sending anything. Never put the token in a file inside the repository
  (`tools/widget-bake/generation/rep/`, `*.token` and `.token` are in `.gitignore` all the same).
- **Paid steps** are the `gen*.py` scripts and `replicate/run.py`, `img.py`. Each takes `--dry-run` (prints the request with
  every input's name and SHA-256 and spends nothing), refuses to pass its lane's budget, checks before spending that the
  model's latest version is the one `lib/models.json` records (`--accept-version ID` to go on with a new one), names that
  version in the request (`--no-pin-in-request` if Replicate refuses a version for an official model: not checked), waits
  at most 30 minutes (then `replicate/poll.py` picks it up), retries a status check but never a request that may have
  started a prediction, uploads PNG as PNG and JPEG as JPEG, and appends to `generations.jsonl` and the lane's `ledger.md`.
- **Exit codes**, every script: 0 done; 1 a check failed or an input is missing (the message says which); 2 wrong usage.
  `-h` prints a script's usage.
- **The outfit** (`--outfit FILE`, default `outfits/child-yellow-coat.json`): the key colour (blue or green, the two
  `matte.py` keys), the coat's hue range that places the frames, the colour-check regions and prompt wording. The prep
  steps stop when a still has key-coloured paint, the placing stops when it finds too few coat pixels, a prompt stops
  when it names the other key's colour.

## Checked (20 November 2026, in a fresh work folder, nothing paid)

- **The paid requests:** each gen script's `--dry-run` for every one of the 23 loop and sequence requests of 18-19 November
  gives the recorded request (model, every parameter, prompt and negative prompt, input files), but for `seated-v2`, whose
  seed 7 was given on the command line as NOTES.md says.
- **Inputs:** `loops/tools/prep.py`, `loops2/tools/verify_stills.py` and `prep2.py`, `sequences/tools/prep.py` rebuild the
  inputs Veo was sent byte for byte (the 9:16 crops of the first lane included, which had been made by hand), from the 2K
  mattes and her original parts.
- **Frames:** from the clips, `lib/extract.py` (96 raw frames and 96 mattes of `walk-v2`) and the lanes' steps rebuild
  byte for byte the committed frames and records: the walk loop (30 frames, `build_walk.py`), the knees loop (30,
  `build2.py` and `anchor.py`), sequence A (120, `reg.py`, `plan_a.py`, `assemble.py`) and sequence B (72, `plan_b.py`,
  `assemble.py`), and their `build.json`.
- **Errors:** no `--work`, no token, a green outfit with blue prompts, a key colour that is not its key, a coat range that
  finds no coat, a still painted in the key's colour, an alignment that does not converge (`movemap.py`): each stops with
  a message and exit 1 or 2.
- **AI marks** on every output (`Widget/DrawnFigure/PROVENANCE.md`, "Rights").
- Not checked: the Replicate calls themselves (no paid call was made), the stills lane's Seedream and Seedance steps
  after `run.py` and `img.py` (the 17 November crops and mattes were made by hand with `tools/figure-frames/ingest/` and
  `bake/tools/make_asset.py`, committed as `replicate/make_asset.py`; `loops2/tools/verify_stills.py` reproduces the shipped
  stills from the mattes).
