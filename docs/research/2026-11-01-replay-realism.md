# Replay realism: synthetic users against open wearable data (TS-6)

1 November 2026. Research recommendation TS-6 of the [backend and prediction research](2026-11-01-backend-and-prediction-research.md)
(row 28, lane a), approved by Roger on 1 November 2026. Tools: [`tools/replay-realism/`](../../tools/replay-realism/README.md).

**This checks realism, not engine validity.** It asks whether the replay lab's synthetic nights look like real wearable nights.
It does not run the engines and says nothing direct about whether they decide well; the expected effects in section 7 are
directions to test, not measured results. Nothing in the generator, an engine or a replay number was changed: a generator change
would change replay output and needs a preregistration and Roger's decision.

## 1. Question

The replay lab's null population (`ReplayConfiguration.full`: the phase 7 population, three tuning seeds, 40 users each, 730 to
1,095 nights) is the background on which every false-alarm budget and detection rate in `docs/replay-results.md` was measured.
Its parameters come from literature where there was literature and from "looks like a real person" ranges where there was not
(`UserTraits`, `LifePlanner`, `PhysiologyModel`, `AppleMeasurementParameters`). TS-6 asks whether its night-to-night variability,
autocorrelation, tails, missing-night structure, weekly rhythm and between-person spread cover what open longitudinal wearable
data show.

## 2. Findings in brief

1. **Missing nights are far burstier in real data.** Median coverage is similar (LifeSnaps 89.6 %, synthetic WHOOP path 92.6 %),
   but 37 % of real records fall below 80 % coverage against 5 % synthetic; a missing night is followed by another 60 % of the
   time against 29 %; and 43 % of real missing nights sit in gaps of 8 or more nights against 13 % (almost none on the Apple
   path, whose wear is independent from night to night). Gaps of 15 nights or more, which reset the detectors after 14, occur about 0.7 times
   per person-year against 0.2.
2. **Random night-to-night noise is too clean, most for sleep and the secondary channels.** Within-person SD, real against
   synthetic WHOOP path: sleep duration 83 against 47 minutes, skin temperature 0.49 against 0.26 °C, respiratory rate 0.83
   against 0.42 rpm, ln RMSSD 0.236 against 0.180, sleep heart rate 4.5 against 3.8 bpm. Real ln RMSSD and respiratory rate
   have about four times as many nights beyond 3 robust SD (2.4 % and 2.5 % against 0.6 % and 0.5 %). Sleep heart rate is the
   exception: its tails (2.45 % against 2.34 %) and lag-1 autocorrelation (0.30 against 0.35) already match.
3. **The weekly rhythm is too strong.** Weekend nights (Friday and Saturday) shift the sleep midpoint by 34 minutes in LifeSnaps
   and 71 minutes in the lab, and raise sleep heart rate by 1.3 bpm (71 % of people) against 2.7 bpm (96 %). The lab's weekend
   drinking and late nights make weekends a cleaner, larger signal than in these data.
4. **People differ more than the synthetic population allows.** Between-person SD of mean sleep onset is 72 minutes against 37,
   of mean sleep duration 43 against 29 minutes, of mean respiratory rate 2.3 against 1.0 rpm, of mean ln RMSSD 0.40 against 0.32.
   Real data also hold things the lab never produces: 2.1 % of recorded nights shorter than 3 hours (the lab clamps at 3 hours)
   and 1.5 % of main sleeps starting outside 18:00 to 06:00.
5. **What already looks right:** sleep heart rate's autocorrelation and tails, ln RMSSD's autocorrelation, sleep duration's lack
   of autocorrelation, the skin temperature spread between people, and median coverage on the WHOOP path. Skin temperature on the
   WHOOP path is too persistent (lag-1 0.50 against 0.23); the Apple path's device noise brings it to 0.24.

Every comparison rests mostly on one dataset (LifeSnaps: Fitbit Sense, 52 participants with usable records, about two months
each, 2021) whose constructs differ from WHOOP's and Apple's (section 6). The direction of findings 1 to 4 is large enough to
survive that; the exact targets in section 7 should be checked again on Apple Watch data before a preregistration fixes them.

## 3. Data

| Dataset | Device, people, length | Used | Licence | Status |
|---|---|---|---|---|
| LifeSnaps (Yfantidou et al. 2022; Zenodo 10.5281/zenodo.7229547, version 4) | Fitbit Sense; 71 participants, two rounds of about two months (May to August 2021, October 2021 to January 2022) | Daily and hourly CSV files; the 4,141 Fitbit sleep logs streamed from the MongoDB dump (start, end, minutes asleep, main-sleep flag) | CC BY 4.0: any use including commercial, with attribution and a note of changes. Versions 1 and 2 of the record are restricted; 3 and 4 are open | **Used** (main comparison) |
| sleep-accel (Walch 2019; PhysioNet 10.13026/hmhs-py35) | Apple Watch; 31 people, a week of wear before one laboratory night | Heart-rate timestamps only (4 MB), from PhysioNet's S3 mirror, checked against SHA256SUMS | ODC-By 1.0: use with attribution; produced works carry a notice | **Used** for one question: overnight wear |
| BIDSleep (Song et al. 2026; PhysioNet 10.13026/rees-1092) | Apple Watch instantaneous heart rate with Dreem 2 EEG; 47 people, up to 7 nights at home | Would use `hr.csv` per night only | ODC-By 1.0 | **Not available**: physionet.org's file server and ZIP endpoint returned HTTP 500 throughout 1 November 2026 and the project is not on the S3 mirror. The loader is written and was checked on a made-up tree only |
| PMData (Thambawita et al. 2020) | Fitbit Versa 2; 16 people, five months | Nothing | **Conflicting**: CC BY 4.0 on the Simula page; CC BY-NC 4.0 in the `license.txt` of the authors' own OSF repository that page links | **Skipped**: Longroad is commercial, so the non-commercial reading may not allow this use. Needs Roger's decision or the authors' answer |

Only derived summary numbers are in the repository. The downloads lived in a scratch directory outside it and were deleted after
the run. Attribution notices are at the end of this document and in the tool's README.

What these data cannot show: WHOOP's own constructs (no open longitudinal WHOOP dataset was found), Apple Watch night-to-night
statistics over weeks (BIDSleep was the candidate), and wear behaviour of people who chose a sleep app for themselves (LifeSnaps
participants were enrolled and given a watch; sleep-accel participants were asked only for daytime steps).

## 4. Method

**Synthetic side.** `tools/replay-realism/dump-synthetic.sh` builds a small tool against the repository's own `EngineReplayLab`
in a scratch package outside the repository and writes every user-night of the `full` preset (120 users, 109,091 nights) through
the generator's public entry points, exactly as the null replay calls them: `SyntheticUser.generate`, then
`PhysiologyModel.observe` with no injected effects for the WHOOP path (production data variant: integer RHR, scored or unscored
recovery, WHOOP missingness) and for the Apple Watch path (`.appleWatch` variant, then `AppleDeviceProfile.sample` and
`AppleReadingModel.readings`), plus `DaytimeHeartModel` for Apple's daytime resting heart rate. The generator is called, never
changed.

**Real side.** LifeSnaps nights are keyed by their evening date (Fitbit files a sleep under the date it ends). Channels: sleep
heart rate = `nremhr` (Fitbit's mean heart rate in non-REM sleep), daily resting heart rate = `resting_hr`, ln RMSSD = ln of
`rmssd`, respiratory rate = `full_sleep_breathing_rate`, skin temperature = `nightly_temperature` (absolute °C), sleep duration
= minutes asleep of the main sleep, onset and wake from the main sleep log (which matched the daily file's minutes asleep on
every night both had). Fitbit writes 0 for "no value": values outside plausible bounds were treated as missing (1.3 % of sleep
heart rates, 1.2 % of RMSSD, 3.2 % of respiratory rates, 0.5 % of skin temperatures). Records were split at gaps of 30 or more
nights, so the break between the two study rounds does not count as a wear gap (sensitivity below). Inclusion on both sides: a
span of at least 28 nights with at least 20 recorded; 54 participation segments from 52 participants qualified (23 women, 29 men,
2 unstated; 37 with Fitbit HRV, respiratory and sleep heart rate values).

**Matching.** Each synthetic user's two to three years were cut into consecutive 68-night windows (the median real span), and
each window was scored as one person (1,540 windows). Slow components (season, slow wander) and the sampling noise of a short
record then weigh the same on both sides.

**Statistics, per person then summarised across people:** within-person SD; SD from successive differences (insensitive to slow
drift); lag-1 autocorrelation over consecutive recorded nights; the share of nights beyond 3 robust SD (|x − median| > 3 × 1.4826
× MAD); weekend (Friday and Saturday evenings) minus weekday (Sunday to Thursday) means; coverage (recorded nights / span),
missing-run lengths and the probability that a night is missing given the previous night. Medians carry a percentile-bootstrap
95 % interval (1,000 resamples, fixed seed). Between-person spread is the SD of the people's means. Definitions in full:
`tools/replay-realism/README.md`.

## 5. Real against synthetic

Medians across people with the bootstrap 95 % interval of the real median; synthetic intervals are narrow (1,540 windows) and are
in the tool's output. "Reading" says whether the synthetic value is below (too clean), above (too strong or too noisy) or within
reach of the real one.

### 5.1 Night-to-night variability, autocorrelation and tails

| Statistic | LifeSnaps (Fitbit Sense) | Synthetic, WHOOP path | Synthetic, Apple path | Reading |
|---|---|---|---|---|
| Sleep heart rate, within-person SD (bpm) | 4.53 [4.27, 5.27] | 3.79 | 4.00 | Too clean (by 16 %; 12 % Apple) |
| Sleep heart rate, SD from successive differences | 3.64 | 3.06 | 3.30 | Too clean |
| Sleep heart rate, lag-1 autocorrelation | 0.30 [0.26, 0.36] | 0.35 | 0.30 | Close |
| Sleep heart rate, nights beyond 3 robust SD (pooled) | 2.45 % | 2.34 % | 1.45 % | Close (Apple thinner) |
| ln RMSSD, within-person SD | 0.236 [0.188, 0.258] | 0.180 | 0.214 | Too clean (by 24 %; Apple close) |
| ln RMSSD, lag-1 autocorrelation | 0.26 [0.19, 0.36] | 0.33 | 0.24 | Close |
| ln RMSSD, nights beyond 3 robust SD (pooled) | 2.40 % | 0.62 % | 0.62 % | Tails too thin (4 ×) |
| Respiratory rate, within-person SD (rpm) | 0.83 [0.71, 0.87] | 0.42 | 0.90 | WHOOP path too clean; Apple close |
| Respiratory rate, lag-1 autocorrelation | 0.23 | 0.29 | 0.05 | Close; Apple too white |
| Respiratory rate, nights beyond 3 robust SD (pooled) | 2.53 % | 0.53 % | 0.64 % | Tails too thin (4–5 ×) |
| Skin temperature, within-person SD (°C) | 0.490 [0.441, 0.533] | 0.259 | 0.358 | Too clean (half; Apple 0.73 ×) |
| Skin temperature, lag-1 autocorrelation | 0.23 [0.20, 0.26] | 0.50 | 0.24 | WHOOP path too persistent |
| Skin temperature, within-person SD, women / men | 0.490 / 0.486 | 0.285 / 0.237 | 0.379 / 0.343 | Real: no sex difference visible |
| Daily resting heart rate, within-person SD (bpm) | 2.30 | 2.78 | 2.78 | Construct differs (below) |
| Daily resting heart rate, lag-1 autocorrelation | 0.86 [0.81, 0.89] | 0.24 | 0.24 | Fitbit's value is smoothed over days |

Fitbit's daily resting heart rate moves by 0.9 bpm from day to day (SD from successive differences) while its SD over two months
is 2.3 bpm: it is a smoothed multi-day estimate, not a nightly reading. The lab's Apple daytime RHR is modelled as a nightly
reading with AR(1) noise. Whether Apple's own `restingHeartRate` is smoothed like Fitbit's is not known from these data.

### 5.2 Sleep timing, duration and the weekly rhythm

| Statistic | LifeSnaps | Synthetic, WHOOP path | Synthetic, Apple path | Reading |
|---|---|---|---|---|
| Sleep duration, within-person SD (min) | 82.6 [76.5, 89.9] | 46.6 | 48.9 | Too clean (0.56 ×) |
| Sleep duration, within-person SD, nights of 3 h or more (min) | 69.1 | 46.6 | 48.9 | Too clean (0.67 ×) |
| Sleep duration, lag-1 autocorrelation | −0.03 | 0.02 | 0.02 | Close |
| Sleep duration, nights beyond 3 robust SD (pooled) | 3.90 % | 0.88 % | 0.95 % | Tails too thin |
| Recorded nights shorter than 3 h (per person, median [IQR]) | 2.1 % [0.0, 4.7] | 0 | 0 | Missing in the lab (clamped at 180 min) |
| Main sleeps starting outside 18:00–06:00 (per person) | 1.5 % [0.0, 4.5] | 0 | 0 | Missing in the lab |
| Sleep onset, within-person SD (min) | 73.9 [64.0, 77.7] | 53.3 | 52.9 | Too clean |
| Sleep midpoint, within-person SD (min) | 59.6 [52.8, 70.2] | 53.4 | 53.4 | Slightly too clean |
| Sleep midpoint, lag-1 autocorrelation | 0.17 | 0.15 | 0.15 | Close |
| Weekend − weekday sleep midpoint (min) | +34.1 [28.1, 45.0]; 94 % > 0 | +71.3; 100 % | +71.1; 100 % | Too strong (2.1 ×) |
| Weekend − weekday sleep onset (min) | +29.4; 85 % > 0 | +62.9; 100 % | +62.4; 100 % | Too strong |
| Weekend − weekday sleep duration (min) | +10.3 [−5.5, 18.5]; 59 % > 0 | +15.7; 78 % | +17.1; 77 % | Somewhat strong |
| Weekend − weekday sleep heart rate (bpm) | +1.30 [0.27, 1.90]; 71 % > 0 | +2.70; 96 % | +2.65; 95 % | Too strong (2.1 ×) |
| Weekend − weekday daily resting heart rate (bpm) | +0.32; 70 % > 0 | +0.95; 80 % | +0.98; 78 % | Too strong |
| Weekend − weekday ln RMSSD | −0.045 [−0.077, −0.013]; 21 % > 0 | −0.075; 12 % | −0.080; 16 % | Too strong (1.7 ×) |

In the lab the variability of sleep timing is mostly the weekly rhythm; in LifeSnaps it is mostly irregular night-to-night
variation with a smaller weekly part. LifeSnaps ran in 2021, when much work and study was remote, which may have shrunk weekday
and weekend differences; the size of the gap (twice) is more than that alone is likely to explain, but the true target is
uncertain.

### 5.3 Missing nights and wear

| Statistic | LifeSnaps | Synthetic, WHOOP path | Synthetic, Apple path | Reading |
|---|---|---|---|---|
| Coverage, median [IQR] | 89.6 % [73.4, 96.3] | 92.6 % [88.2, 95.6] | 77.9 % [69.1, 88.2] | Median close (WHOOP) |
| People below 80 % coverage | 37 % | 5 % | 54 % | WHOOP path too homogeneous |
| Missing nights, pooled share | 19.5 % | 9.0 % | 21.7 % | |
| Mean missing-run length (nights) | 2.53 | 1.41 | 1.39 | Too short |
| P(missing ∣ previous night missing), pooled | 0.60 | 0.29 | 0.28 | Too little persistence |
| P(missing ∣ previous night recorded), pooled | 0.098 | 0.071 | 0.203 | |
| Share of missing nights in runs of 1 / 2–3 / 4–7 / 8+ nights | 25 / 22 / 10 / 43 % | 59 / 26 / 3 / 13 % | 53 / 38 / 8 / 0.3 % | Long gaps too rare |
| Gaps of 8+ nights per person-year | 2.3 (26 gaps, in 11 of 54 records) | 0.35 | 0.02 | Too rare (6 ×) |
| Gaps of 15+ nights per person-year | 0.7 (8 gaps) | 0.22 | 0 | Too rare (3 ×) |
| Coverage in the first / last 30 nights of a record | 91.7 / 88.3 % | 93.3 / 93.3 % | 80.0 / 80.0 % | Slight real decline; lab flat |
| Nights with an HRV value, share of span, median [IQR] | 68 % [0, 90] (15 of 54 records have none) | 91 % | 0 % [0, 70] (Series 12 only) | Feature availability varies in both |

Synthetic figures are for 68-night windows except the gap rates, which use whole records (two to three years). Without the split
at 30-night gaps (that is, counting the break between the two LifeSnaps rounds as missing), the real numbers are larger still:
pooled missing share 23.3 %, P(missing ∣ missing) 0.68, 54 % of missing nights in runs of 8 or more.

LifeSnaps participants wore the watch nearly all the time while enrolled: a median of 24 hours a day with heart rate, 81 % of days
with 20 or more hours, and heart rate in 88 % of the hours from 00:00 to 06:00. Their missing nights are therefore mostly whole
days without the watch, in runs, rather than single nights on the charger. The lab's Apple path does the opposite: each night is
worn or not independently with a per-person rate of 60–97 %, so it has many single missing nights and no long gaps at all.

sleep-accel adds one number on Apple Watch wear at night. In the week before the laboratory night, after a day with the watch on,
it was worn the following night only 31 % of the time (147 such nights, 26 people; per-person median 18 %, IQR 0–50 %; 9 of 26
never wore it at night). These participants were asked only for daytime steps, so this is a lower bound for unselected owners,
not an estimate for people who installed a sleep app; it does say that a low-wear tail exists.

### 5.4 Between-person spread

| Statistic (SD of person means; P10 to P90) | LifeSnaps | Synthetic, WHOOP path | Synthetic, Apple path | Reading |
|---|---|---|---|---|
| Sleep heart rate (bpm) | 6.87 (54.0 to 71.3) | 5.88 (49.8 to 65.3) | 6.06 | Slightly narrow; level differs by construct |
| Daily resting heart rate (bpm) | 6.98 (55.6 to 74.3) | 6.06 (54.8 to 70.5) | 6.07 | Slightly narrow |
| ln RMSSD | 0.401 (3.16 to 4.22) | 0.318 (3.43 to 4.25) | 0.321 | Narrow; no low-HRV tail |
| Respiratory rate (rpm) | 2.31 (12.1 to 17.9) | 1.04 (13.4 to 16.3) | 1.05 | Too narrow (U(13, 17)) |
| Skin temperature (°C) | 0.584 (33.1 to 34.5) | 0.549 (33.0 to 34.5) | 0.633 | Close |
| Sleep duration (min) | 42.8 (344 to 444) | 28.8 (376 to 451) | 28.9 | Too narrow |
| Sleep onset (clock time) | 72 min (23:31 to 02:22) | 37 min (22:46 to 00:25) | 37 min | Too narrow; no late chronotypes |
| Sleep midpoint (clock time) | 66 min (03:13 to 05:48) | 38 min (02:30 to 04:12) | 38 min | Too narrow and early |

## 6. Caveats

- **Constructs.** Fitbit's `nremhr` is a mean over non-REM sleep, WHOOP's resting heart rate a sleep-period estimate and the lab's
  Apple sleep RHR a latent value plus device noise; the levels differ (LifeSnaps median 63.5 bpm) and the SDs need not match
  exactly. Fitbit's breathing rate and skin temperature come from different sensors and algorithms than WHOOP's; WHOOP reports a
  very stable respiratory rate (spec 7.1 cites 0.51 rpm), so the WHOOP path's 0.42 rpm may be closer to WHOOP than the Fitbit
  comparison suggests. The Apple path's 0.90 rpm (with 0.8 rpm device noise) matches Fitbit.
- **Sample.** 52 participants, mostly young adults in Europe, enrolled in a study and given a Fitbit Sense, about two months each,
  in 2021. Two months cannot show long-run engagement decline, which a two-to-three-year app user is likely to show more of.
  Long-gap rates rest on 26 gaps of 8 or more nights in 11 records.
- **Study design.** The 30-night split removes the break between rounds but also any genuine gap that long; the unsplit numbers
  are given as the upper end.
- **Weekend effects** may have been small in 2021 (remote work and study); the lab's are twice as large, but the right target is
  uncertain within that range.
- **Apple Watch evidence is thin.** BIDSleep was not reachable, and sleep-accel speaks only to overnight wear of people not asked
  to wear the watch at night.

## 7. Recommendations for a later, preregistered generator change

None of these is adopted. Each would change replay output, so each needs a preregistration (objectives, constraints, candidates
and tie rules committed before any run) and Roger's decision. The safest route repeats R-F3's slow-wander run: add each change as
a new null data variant drawn from a new random stream (R-P7-43), so every existing scenario stays bitwise the same, measure the
engines on it beside production, and only then decide whether the realistic population becomes the production one. The expected
effects below are directions, not measurements.

**Follow-up (2 November 2026):** G1–G6 are registered, as a draft awaiting Roger's approval, in the
[replay realism generator preregistration](../plans/2026-11-02-replay-realism-generator-preregistration.md): exact
parameterisations as new null data variants on new random streams, a realism gate against the numbers of section 5 before any
replay, and the replay outputs to report. G5 is registered in a different form than the table below suggests (the wake time held on
workday nights; that document's section 3.6 says why). G7 and G8 stay out of scope there. Nothing has run.

| # | Change | Target (from section 5) | Expected effect on replay results |
|---|---|---|---|
| G1 | **Wear as a persistent, heterogeneous process** on both paths: a per-person two-state (worn, unworn) chain with a per-person coverage drawn to match the real spread, and a heavier long-gap tail, in place of independent nightly misses (WHOOP) and independent nightly wear (Apple) | Median coverage about 90 % with about a third of people below 80 %; P(missing ∣ missing) about 0.6; about 40 % of missing nights in gaps of 8 or more; gaps of 15+ nights about 0.5–1 per person-year | About three times as many detector resets (more than 14 missing nights reset CUSUM, the acute state machine and the baseline); later activation of the acute rules (28 scored nights) and the confirmation layer (56) for low-coverage users, so fewer active person-years; lower infection detection for clusters that follow a gap (the null runs force wear around clusters, so keep that metric and add a "real wear" one); lower coverage in the Apple tables (AI). Red and pushes per active person-year could move either way |
| G2 | **Heavier tails** for ln RMSSD, respiratory rate, skin temperature and sleep duration (Student-t innovations or a small contamination share); leave sleep heart rate as it is | Nights beyond 3 robust SD: ln RMSSD about 2.4 %, respiratory rate about 2.5 %, skin temperature about 1.5 %, sleep duration about 3.9 % | More yellow nights and more "possible" off-signal days: T21's budget (12 / 13 possible per active person-year) was set on thin tails and could be exceeded; the R2 secondary-channel gate opens more often on noise; red (CUSUM on RHR z) changes little, because RHR tails already match |
| G3 | **More nightly noise in ln RMSSD** on the WHOOP path: residual SD from U(0.10, 0.20) to about U(0.13, 0.27) | Within-person SD about 0.23 in a two-month window | Lower power for the HRV changes (−0.12 over 8 weeks against an MCID of 0.075; the long-term ln rMSSD tables): the per-person filters scale to the noise, so false findings should move less than detection |
| G4 | **Skin temperature: less persistence, more nightly noise** on the WHOOP path (φ from 0.3–0.6 to about 0.1–0.3; total SD about 0.45 °C), pending any WHOOP data; raise the Apple path's noise moderately | Lag-1 about 0.23; within-person SD about 0.49 °C | Weaker luteal-phase signal (the menstrual tables) and fewer infection confirmations through skin temperature; in the real data women's and men's skin temperature SDs are equal, so the luteal signal is small against the noise |
| G5 | **Sleep: more irregular, less weekly**: sleep-duration SD from U(30, 50) to about U(50, 80) minutes with about 2 % of nights under 3 h (lift the 180-minute clamp); habitual onset spread from SD 37 to about 70 minutes, with late chronotypes to about 02:30; weekend onset delay from U(20, 80) to about U(0, 60) | Within-person SD: duration about 70–80 min, onset about 74 min; weekend midpoint shift about +35 min | Lower and wider SRI (the SRI tables); the sleep-irregularity injection (+40 / +80 min midpoint SD) is detected less often against a noisier background; more nights carry the LATE label, an R0 context label (the confirmation layer's threshold × 1.5 and no single-night trigger), so sensitivity falls on more nights |
| G6 | **Weaker weekend physiology**: weekend drinking multiplier from U(2, 4) to about U(1.2, 2.5), with G5's smaller weekend delay | Weekend − weekday sleep heart rate about +1.3 bpm with about 70 % of people positive; ln RMSSD about −0.045 | Fewer weekend nights with raised RHR z: fewer null yellow and red nights attributed to alcohol (table F, `RedAttribution`); the behaviour layer's alcohol association (T25's AA table, drink detection about 62 %) may weaken |
| G7 | **Wider between-person spread**: respiratory rate mean from U(13, 17) to about 11–19 rpm; a lower ln RMSSD tail; sleep duration means SD about 40 min | Section 5.4 | Small for the per-person engines, which standardise within person; it matters for population constants: cold-start defaults, the absolute floors in robust z, AgeEngine's population mapping. Lowest priority |
| G8 | **Daily resting heart rate**: no change until device data show whether Apple's `restingHeartRate` is smoothed over days as Fitbit's is (lag-1 0.86) | A device-week check | If it is smoothed, the cross-source RHR check (table X) sees slower, smaller day-to-day differences than the lab gives it |

Keep as they are: sleep heart rate's autocorrelation and tails, ln RMSSD's autocorrelation, sleep duration's lack of
autocorrelation, the between-person spread of skin temperature, and the WHOOP path's median coverage.

Taken together, a more realistic population is likely to lower detection rates (more noise, more gaps), raise the counts that
depend on single-night thresholds in the secondary channels (heavier tails), and lower weekend and alcohol attributions; the net
effect on red per active person-year is not predictable from here.

**Data to get before fixing the targets.** BIDSleep once PhysioNet answers (`fetch.py bidsleep`, then `realism.py --bidsleep`:
Apple Watch nightly heart-rate SD and sleep timing over a week); PMData once its licence is settled; and Longroad's own device
weeks, the only source for Apple Watch wear patterns of people who chose a sleep app.

## 8. Reproduction

```sh
DATA=/path/outside/the/repository
python3 -I tools/replay-realism/fetch.py lifesnaps --sleep-times --out "$DATA"
python3 -I tools/replay-realism/fetch.py sleep-accel --out "$DATA"
tools/replay-realism/dump-synthetic.sh "$DATA/synthetic-full.csv"
python3 -I tools/replay-realism/realism.py --synthetic "$DATA/synthetic-full.csv" --lifesnaps "$DATA" --sleep-accel "$DATA"
```

Run on Linux (Swift 6.2.4, x86_64) from `154e6d8c` on 1 November 2026. Linux and macOS round some math-library results
differently in the last place (B3); that reaches only the last bits of a few generated values, so a macOS run is expected to give
the same numbers to the digits shown. That was not checked.

## Attribution

- LifeSnaps: Yfantidou S, Karagianni C, Efstathiou S, Vakali A, Palotti J, Giakatos DP, Marchioro T, Kazlouski A, Ferrari E,
  Girdzijauskas Š. LifeSnaps, a 4-month multi-modal dataset capturing unobtrusive snapshots of our lives in the wild. *Scientific
  Data* 9, 663 (2022), doi:10.1038/s41597-022-01764-x. Data: Zenodo, doi:10.5281/zenodo.7229547, CC BY 4.0
  (https://creativecommons.org/licenses/by/4.0/). Changes: only summary statistics were computed from the data.
- sleep-accel: Walch O. Motion and heart rate from a wrist-worn wearable and labeled sleep from polysomnography (version 1.0.0).
  PhysioNet (2019), doi:10.13026/hmhs-py35; Walch O, Huang Y, Forger D, Goldstein C. *SLEEP* 42(12), zsz180 (2019); Pollard T et
  al., PhysioNet as a global platform for biomedical research, *Nature Health* (2026), doi:10.1038/s44360-026-00096-z. Contains
  information from sleep-accel, which is made available under the ODC Attribution License
  (https://opendatacommons.org/licenses/by/1-0/).
