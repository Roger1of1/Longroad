# tools/replay-realism

Research TS-6: do the replay lab's synthetic users look like real wearable users? These tools compute the same realism statistics
on open longitudinal wearable data and on the lab's synthetic population, so the two can be compared. The findings are in
[docs/research/2026-11-01-replay-realism.md](../../docs/research/2026-11-01-replay-realism.md).

This checks **realism, not engine validity**: it says how the synthetic nights look, not whether the engines decide well on them.
Nothing here changes the generator, an engine or a replay number. Changing the generator would change replay output and needs a
preregistration and Roger's decision.

**Raw data never enters the repository.** `fetch.py` and `dump-synthetic.sh` refuse an output path inside it. Only the summary
numbers `realism.py` prints (medians and quartiles across people, pooled shares) may be copied into documents.

| File | What it does |
|---|---|
| `fetch.py` | Downloads the smallest useful subset of each dataset into a directory you name (standard library; run with `python3 -I`) |
| `dump-synthetic.sh` | Builds `synthetic-dump/main.swift` against the repository's `EngineReplayLab` in a scratch SwiftPM package outside the repository, and writes the synthetic population as one CSV row per user-night |
| `synthetic-dump/main.swift` | The dump: the null replay's nights through the generator's public entry points (WHOOP path and Apple Watch path) |
| `realism.py` | The statistics, on real and synthetic data alike (standard library; run with `python3 -I`) |

## Datasets and licences

Checked on 1 November 2026. Attribution for any document that uses the numbers is given at the end of this file.

| Dataset | What is used | Licence and terms | Status |
|---|---|---|---|
| **LifeSnaps** (Yfantidou et al. 2022, *Scientific Data*; Zenodo record 7229547, version 4, DOI 10.5281/zenodo.7229547): 71 people with a Fitbit Sense, two rounds of about two months each (May to August 2021, October 2021 to January 2022) | The daily and hourly CSV files (23 MB) and the sleep logs streamed out of the MongoDB dump (`fitbit.bson`, kept: 4,141 rows of start, end, minutes asleep, main-sleep flag) | **CC BY 4.0** (Zenodo metadata; versions 3 and 4 are open, versions 1 and 2 are restricted). Share and adapt for any purpose, including commercial, with attribution: credit the creators, link the licence, say what was changed; no additional restrictions | Used |
| **BIDSleep** (Song, Zhang, Zhou & Dutta 2026, PhysioNet, version 1.0.1, DOI 10.13026/rees-1092): 47 people, Apple Watch instantaneous heart rate and Dreem 2 EEG labels, up to 7 nights at home | Only `hr.csv` per subject-night | **ODC-By 1.0** (Open Data Commons Attribution License). Use, share and adapt with attribution; a publicly used produced work (such as these summary numbers) must carry a notice that content came from the database and is available under ODC-By | **Not available:** physionet.org's file server and ZIP endpoint returned HTTP 500 all through 1 November 2026, and the project is not on PhysioNet's S3 mirror. `realism.py --bidsleep` was run only on a made-up tree to check that it parses; retry when PhysioNet answers |
| **sleep-accel** (Walch 2019, PhysioNet, version 1.0.0, DOI 10.13026/hmhs-py35; Walch et al. 2019, *SLEEP*): 31 people with an Apple Watch for a week, then one night of polysomnography | Only the 31 `heart_rate/*_heartrate.txt` files (4 MB), from PhysioNet's open-data mirror on S3 (`physionet-open`), checked against the project's SHA256SUMS | **ODC-By 1.0** (the project's `LICENSE.txt`), terms as above | Used, for one question only (overnight wear in the week before the laboratory night) |
| **PMData** (Thambawita et al. 2020, MMSys): 16 people, Fitbit Versa 2, five months | Nothing | **Conflicting statements:** the Simula dataset page says CC BY 4.0; the authors' own OSF repository that the page links (osf.io/vx4bk) has a `license.txt` that says CC BY-NC 4.0 (Attribution-NonCommercial). Longroad is a commercial product, so the non-commercial reading may not permit this use | **Skipped** until the licence is settled (Roger's decision, or a question to the authors). The Simula server also sent an incomplete certificate chain (missing intermediate "Sectigo Public Server Authentication CA DV R36") on 1 November 2026 |

## Run

```sh
DATA=/path/outside/the/repository            # for example $TMPDIR/longroad-realism-data
python3 -I tools/replay-realism/fetch.py lifesnaps --sleep-times --out "$DATA"   # 23 MB written; --sleep-times streams 611 MB once (about 10 min)
python3 -I tools/replay-realism/fetch.py sleep-accel --out "$DATA"               # 4 MB
python3 -I tools/replay-realism/fetch.py bidsleep --out "$DATA"                  # hr.csv only, when PhysioNet answers
tools/replay-realism/dump-synthetic.sh "$DATA/synthetic-full.csv"                 # Linux toolchain (tools/linux-check/setup-swift.sh); about 3 min to build, seconds to run
python3 -I tools/replay-realism/realism.py --synthetic "$DATA/synthetic-full.csv" \
    --lifesnaps "$DATA" --sleep-accel "$DATA" [--bidsleep "$DATA"] --json "$DATA/realism.json"
```

`dump-synthetic.sh` takes `--preset full` (default: `ReplayConfiguration.full`, the phase 7 population on the three tuning seeds,
40 users each, 730 to 1,095 nights: about 109,000 user-nights, 16 MB) or `--preset holdout`, and `--users N`. Its scratch package is
`REPLAY_REALISM_DIR` (default `$TMPDIR/longroad-replay-realism`). `realism.py` takes about 30 seconds and prints Markdown tables;
`--json` writes every summary number. Delete `$DATA` when done.

### The realism gate (TS-6 generator preregistration)

The [replay realism generator preregistration](../../docs/plans/2026-11-02-replay-realism-generator-preregistration.md) (approved
by Roger on 2 November 2026) adds realism data variants to the lab and a gate that each must pass on these statistics before any
replay. Without the flags below both tools behave exactly as before.

- `dump-synthetic.sh --variant CASE [--levels SPEC] [--mechanisms G1,…]` dumps a realism variant's null nights instead of
  production's: `CASE` is `realismWear`, `realismTails`, `realismHRVNoise`, `realismSkinTemperature`, `realismSleep`,
  `realismSleepWeekend` or `realismAll`. The WHOOP columns are the variant; `realismWear` and `realismAll` also fill the Apple
  columns with V1a and V7a (the other variants leave them production's). `--levels` is `primary` or a comma-separated list of
  `key=level` overrides (`g1.s`, `g1.c`, `g1.qs`, `g1.qa`, `g2.hrv`, `g2.resp`, `g2.skin`, `g3.sd`, `g4.sd`, `g4.phi`, `g5.e`,
  `g5.d`, `g5.b`, `g5.g`, `g5.c`, `g5.f`, `g5.a`, `g6.m` = `primary`, `stronger` or `weaker`; `apple.lnrmssd`, `apple.wrist` =
  `primary` or `alternative`). `--mechanisms` sets V7's mechanisms while the gate runs.
- `realism.py --gate VARIANT [--mechanisms …] [--levels …]` (with `--lifesnaps`) prints the targets and guards it used (typed in
  from the preregistration's sections 4.3 and 4.4), every statistic against its tolerance, the gaps of 8+ and 15+ nights per
  person-year on whole records split at 30-night runs, and, for the settings the variant fixes, the level section 4.5 item 3's
  rule reads off this dump. `--gate production` prints the same table for a production dump (nothing is tested).

```sh
tools/replay-realism/dump-synthetic.sh --preset full --variant realismWear --levels primary "$DATA/V1-primary.csv"
python3 -I tools/replay-realism/realism.py --synthetic "$DATA/V1-primary.csv" --lifesnaps "$DATA" \
    --gate realismWear --levels primary --json "$DATA/V1-primary.json"
```

Downloaded files are untrusted data: keep them in their own directory, run Python with `-I`, and never execute anything from
them. `fetch.py` only decompresses and parses (ZIP, BSON, CSV); it imports and executes nothing from the archives.

## Definitions

- **Night**: the main sleep that starts on the evening of a calendar date (the evening date). Fitbit files a sleep under the
  date it ends (`dateOfSleep`), so a Fitbit row dated D is the night of evening D − 1, and the daily resting heart rate of D is
  paired with that night, as the lab pairs night d with the day after it. A main sleep starting outside 18:00–06:00 keeps the
  night recorded but carries no clock times (the same rule on both sides).
- **Recorded night**: Fitbit: a main sleep with minutes asleep; synthetic WHOOP path: `isRecorded`; synthetic Apple path: a worn
  night (`AppleReadingModel` returned a reading). A channel's values count only on recorded nights.
- **Real channels** (LifeSnaps): sleep heart rate = `nremhr` (Fitbit's average heart rate in non-REM sleep, from its HRV summary);
  daily resting heart rate = `resting_hr`; ln RMSSD = ln of `rmssd`; respiratory rate = `full_sleep_breathing_rate`; skin
  temperature = `nightly_temperature` (absolute, °C); sleep duration = `minutesAsleep`. Zero placeholders and implausible values
  are treated as missing and counted: sleep and daily heart rate outside 30–120 bpm, RMSSD outside 5–250 ms, respiratory rate
  outside 6–30 rpm, skin temperature outside 30–38 °C.
- **Synthetic channels**: WHOOP path = the production data variant of the null scenario (integer RHR, recovery scored or not);
  Apple path = the `.appleWatch` variant through `AppleDeviceProfile` and `AppleReadingModel` (sleep RHR with device noise, RMSSD
  on Series 12 only, wrist temperature after five worn nights on models that have it); daily resting heart rate = the lab's
  Apple daytime RHR (`DaytimeHeartModel`), on both paths.
- **Span**: first to last recorded night of a person. Real records are split into participation segments at runs of 30 or more
  missing nights (`--split-gap`): LifeSnaps ran in two rounds, and a person in both has a two-month break that is the study's
  design. The lab's longest designed gap is 25 nights, so the split hardly touches the synthetic side.
- **Windows**: each synthetic user (two to three years) is cut into consecutive windows as long as the median real span
  (68 nights for LifeSnaps), and each window is scored as one person, so that slow components (season, slow wander) and the
  sampling noise of a short record weigh the same on both sides. Inclusion, on both sides: span ≥ 28 nights and ≥ 20 recorded
  nights; a channel needs ≥ 20 values and ≥ 10 consecutive pairs.
- **Per-person statistics**: within-person SD (sample SD over the span); SD from successive differences
  √(Σ(x_{t+1} − x_t)² / 2n), which ignores slow drift; lag-1 autocorrelation over consecutive pairs (gaps allowed, the person's
  mean removed); the share of nights beyond 3 robust SD (|x − median| > 3 × 1.4826 × MAD); weekend minus weekday mean (weekend
  nights are Friday and Saturday evenings); coverage (recorded nights / span); missing runs (maximal runs of unrecorded nights
  inside the span) and their transition probabilities.
- **Summaries**: median and quartiles across people (with a percentile-bootstrap 95 % interval for the median, 1,000 resamples,
  fixed seed), pooled shares over all nights, and the between-person SD of the people's means.

## Attribution

- LifeSnaps: Yfantidou S, Karagianni C, Efstathiou S, Vakali A, Palotti J, Giakatos DP, Marchioro T, Kazlouski A, Ferrari E,
  Girdzijauskas Š. LifeSnaps, a 4-month multi-modal dataset capturing unobtrusive snapshots of our lives in the wild. *Scientific
  Data* 9, 663 (2022), doi:10.1038/s41597-022-01764-x. Data: Zenodo, doi:10.5281/zenodo.7229547, licensed under CC BY 4.0
  (https://creativecommons.org/licenses/by/4.0/). Changes: only summary statistics were computed; no data are redistributed.
- sleep-accel: Walch O. Motion and heart rate from a wrist-worn wearable and labeled sleep from polysomnography (version 1.0.0).
  PhysioNet (2019), doi:10.13026/hmhs-py35; Walch O, Huang Y, Forger D, Goldstein C. Sleep stage prediction with raw acceleration
  and photoplethysmography heart rate data derived from a consumer wearable device. *SLEEP* 42(12), zsz180 (2019); and PhysioNet's
  standard citation, Pollard T et al., PhysioNet as a global platform for biomedical research, *Nature Health* (2026),
  doi:10.1038/s44360-026-00096-z. Contains information from sleep-accel, which is made available under the ODC Attribution
  License (https://opendatacommons.org/licenses/by/1-0/).
- BIDSleep (when used): Song T, Zhang Y, Zhou Z, Dutta J. A Multi-Night Instantaneous Heart Rate and Accelerometry Dataset with
  EEG Sleep Stage Labels (version 1.0.1). PhysioNet (2026), doi:10.13026/rees-1092, made available under the ODC Attribution
  License.
