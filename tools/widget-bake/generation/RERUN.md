# Rerun for a new outfit

The November child's frames, step by step, for another outfit (or the same one again). Roger's rule (16 November 2026): a
new outfit is a rerun, not a project, and under about $100 (`ledger.md` estimates $15-25). Read `README.md` first
(work folder, token, exit codes) and settle `Widget/DrawnFigure/PROVENANCE.md`, "Rights", before anything made this way
ships.

## 0. Set up (once)

```sh
python3 -m venv ~/lr-gen-venv && ~/lr-gen-venv/bin/pip install -r tools/widget-bake/generation/requirements.txt
export PY="$HOME/lr-gen-venv/bin/python -I" G=tools/widget-bake/generation
export LONGROAD_GEN_WORK=~/longroad-gen/green-coat      # outside the repository; one folder per outfit
export LONGROAD_GEN_OUTFIT=$G/outfits/green-coat.json
export REPLICATE_API_TOKEN=...                           # typed in the shell, never saved in the repository
mkdir -p $LONGROAD_GEN_WORK/{bake/prep,bake/matte,loops/prep,loops2/prep,seq/prep}
```

## 1. Describe the outfit

Copy `outfits/child-yellow-coat.json` to `outfits/green-coat.json` and change what differs:
- `key`: the background the model paints and the matte cuts. Blue (8, 60, 250) unless the outfit has blue or purple paint,
  then green (`"background": "green"`, an `rgb` whose strongest channel is green, `"word": "green"`). The prep steps stop
  if more than 0.5 % of a still's paint is the key's colour.
- `anchor.hue`: the hue range (degrees) of the largest single-colour garment, which places the frames. Measure it on the
  new stills (`lib/colours.py` prints each region's median hue). The steps stop if they find fewer than 200 pixels of it.
- `regions`: the colour checks' garments.
- `walkColourMatch`: null unless her walking painting must again be brought to the generated stills' colour.
- `promptPhrases`: each November wording that changes, old to new, for example
  `{"the yellow coat": "the green coat", "flat blue background": "flat green background"}`. A prompt that still names the
  other key's colour stops the run.

## 2. The stills (lane `bake/`)

1. Key poses: the November keys came from Dreamina's web page, whose terms do not allow commercial use (PROVENANCE.md);
   make new ones with Seedream 5 Pro on Replicate instead: a spec per pose like `replicate/specs/standing.json` (the pose
   image first, her character sheet second), then `$PY $G/replicate/img.py --dry-run SPEC` and without `--dry-run`.
2. The five stills: `replicate/specs/*.json` with the new outfit's wording; the knees and seated in-betweens with
   `replicate/run.py veo-3.1 s20-sit` (inputs in `bake/prep/`).
3. Matte each kept still on its key (`python3 -I tools/figure-frames/ingest/matte.py IN.png bake/matte/NAME.png
   --background blue|green`), then scale it for the widget with `replicate/make_asset.py` (0.9375 px a unit at 2K, origin
   x 1020.8 as in November) into `Widget/DrawnFigure/` and `drawn-figure.json`.

## 3. The loops

```sh
$PY $G/loops/tools/prep.py                          # walk, stand, seated keys (+ the 9:16 crops for Veo)
$PY $G/loops/tools/gen.py --dry-run walk-v2         # check the request; then without --dry-run (and stand-v2)
$PY $G/lib/extract.py --lane loops walk-v2          # frames and matte
$PY $G/loops/tools/measure.py walk-v2               # pick the gait cycle; then, with its start and length:
$PY $G/loops/tools/build_walk.py walk walk-v2 --start 8 --length 27 --no-snap --ground-src 1125.5 --warp-nearest --flow-sigma 16
$PY $G/lib/preview.py --lane loops walk && $PY $G/loops/tools/write_loops.py walk stand
$PY $G/loops2/tools/verify_stills.py && $PY $G/loops2/tools/prep2.py
$PY $G/loops2/tools/gen2.py knees-v2                # and seated-v1, seatedYawn-v1, standYawn-v1
$PY $G/lib/extract.py --lane loops2 knees-v2
$PY $G/loops2/tools/build2.py knees knees-v2 --length 6 --pin 0.2 --flow-sigma 6 --blend
$PY $G/loops2/tools/anchor.py knees && $PY $G/lib/preview.py --lane loops2 knees
```
The numbers (cycle start and length, pin, flow sigma) are November's: look at each new clip (`lib/look.py`, the previews)
and choose again; `loops/NOTES.md` and `loops2/NOTES.md` say why each was chosen.

## 4. The sequences

```sh
$PY $G/sequences/tools/prep.py 28 14
$PY $G/sequences/tools/gen.py stop-v2               # and stretch-v1, start-v1, yawn-v2; each then:
$PY $G/lib/extract.py --lane seq stop-v2
$PY $G/sequences/tools/reg.py stop-v2 walk28 stand-at28   # reg.py stretch-v1 stand-low stand-low, start-v1 stand-at14 walk14, yawn-v2 stand stand
$PY $G/sequences/tools/plan_a.py && $PY $G/sequences/tools/assemble.py $LONGROAD_GEN_WORK/seq/plans/walkStopStretch.json
$PY $G/sequences/tools/plan_b.py && $PY $G/sequences/tools/assemble.py $LONGROAD_GEN_WORK/seq/plans/tiredYawn.json
$PY $G/sequences/tools/preview.py walkStopStretch && $PY $G/sequences/tools/write_sequences.py walkStopStretch tiredYawn
```
The cut lists in `plan_a.py` and `plan_b.py` are November's frame numbers: set them from the new clips (`sequences/NOTES.md`).

## 5. Bake, record, keep

- Copy the frames into `tools/widget-bake/drawn-frames/` and `drawn-sequences/`, bake with `tools/widget-bake/bake.sh`.
- Fill in `kept` in the new lines of `generations.jsonl` (the scripts leave it null) and add the run to `ledger.md` with the
  amounts from Replicate's billing page.
- Store the kept clips, the uploaded inputs and the mattes somewhere durable, and add their checksums to `sources.sha256`.
- Record the illustrator's approval of the new frames (D-UI-21) in PROVENANCE.md.
