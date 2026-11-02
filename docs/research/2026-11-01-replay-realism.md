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
workday nights; that document's section 3.6 says why). G7 and G8 stay out of scope there. Roger approved it on 2 November 2026;
the realism gate's record is [section 9](#9-the-realism-gate-of-the-generator-preregistration-2-november-2026).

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

## 9. The realism gate of the generator preregistration (2 November 2026)

The gate of the [replay realism generator preregistration](../plans/2026-11-02-replay-realism-generator-preregistration.md)
(approved by Roger on 2 November 2026), run exactly as its section 4.5 declares, before any replay of a realism variant.
Preregistered in `docs/plans/2026-11-02-replay-realism-generator-preregistration.md`, unchanged: the targets, tolerances,
levels and fallback rule were typed into `realism.py --gate` in the Stage A commit (`898cbb8d`) before any variant was dumped.
Run on Linux (Swift 6.2.4, x86_64) from `898cbb8d`. LifeSnaps was fetched again as in section 8 (Zenodo record 7229547,
version 4, `fetch.py lifesnaps --sleep-times`; 23.2 MB of CSV and 4,141 sleep logs) into a scratch directory outside the
repository and deleted afterwards; only the summary numbers below come from it. The gate reads null nights and LifeSnaps
summaries only: no engine ran and no injected effect is involved.

**In plain words.** Five of the realism variants look like the LifeSnaps data within the declared margins on both seed sets and
go on to the replay: the Apple Watch form of the persistent wear (V1a), the noisier ln RMSSD (V3), the noisier and less persistent
skin temperature (V4), the irregular sleep (V5), the irregular sleep with weaker weekend drinking (V6), and their combination on
the WHOOP path (V7, with its real-wear twin V7r). Three fail and are not replayed: the WHOOP form of the wear (V1), the heavier
tails (V2) and the combination on the Apple path (V7a, and so V7ar).

### 9.1 Production first (check S0g)

`realism.py` on a fresh production dump reproduces sections 5.1 to 5.4 to the digits shown, every row of them (for example ln
RMSSD within-person SD 0.236 [0.188, 0.258] / 0.180 / 0.214, skin temperature lag-1 0.23 / 0.50 / 0.24, weekend − weekday
midpoint +34.1 / +71.3 / +71.1, between-person SD of mean onset 72 / 37 / 37 minutes, coverage below 80 % 37 / 5 / 54 %). The
gaps per person-year on whole records split at 30-night runs, the new output of `--gate`: LifeSnaps 2.26 / 0.70 (26 / 8 gaps
over 11.5 person-years, 54 records), WHOOP path 0.35 / 0.22, Apple path 0.02 / 0, as section 5.3 printed them. The statistics
the preregistration names on windows (T5.8's onset spread, K5's skin-temperature spread) match section 5.4 on the 68-night
windows, which is where the gate reads them.

### 9.2 Result per variant

Tuning seeds 20260923–25 (`--preset full`) choose the level, holdout seeds 20260926–28 confirm (120 users each). The levels
fixed: `g1.s=stronger`, every other setting at primary (`RealismGateRecord.current`).

| Variant | Result | Levels | Why |
|---|---|---|---|
| V1 (G1, WHOOP) | **Fails** | s stronger (0.22) | Tuning seeds: at primary T1.5 was 1.34 per person-year, below [1.53, 3.45]; at s 0.22 every target and guard is inside (T1.1 89.7 %, T1.2 25.4 %, T1.3 0.543, T1.4 34.9 %, T1.5 2.01, T1.6 0.617). Holdout: T1.6 1.045 per person-year, above [0.5, 1.0] |
| V1a (G1, Apple) | **Passes** | s stronger, q_a primary (0.40) | Tuning / holdout: T1a.1 77.6 / 76.9 %, T1a.2 0.513 / 0.563, T1a.3 2.06 / 3.07, T1a.4 0.586 / 0.995 |
| V2 (G2) | **Fails** | — | T2.1 1.314 % at ln RMSSD ν 4, below [1.60, 3.60] %; at the stronger ν 3, 1.593 %, still below (T2.2 2.67 % and T2.3 1.65 % were inside) |
| V3 (G3) | **Passes** | primary | T3.1 0.226 / 0.214; guards inside |
| V4 (G4) | **Passes** | primary | T4.1 0.482 / 0.504 °C, T4.2 0.219 / 0.217 |
| V5 (G5) | **Passes** | primary, all seven settings | T5.1 65.8 / 65.5, T5.2 78.9 / 79.1, T5.3 1.69 / 1.75 %, T5.4 3.24 / 3.29 %, T5.5 72.8 / 71.8, T5.6 63.3 / 62.2, T5.7 36.9 / 37.1, T5.8 66.0 / 72.3, T5.9 10.6 / 7.7 minutes |
| V6 (G5 + G6) | **Passes** | primary | T6.1 1.29 / 1.52 bpm, T6.2 −0.038 / −0.043; T5.7 33.7 / 33.6, T5.9 14.7 / 13.3; R6.1 (reported) in the tables below |
| V7 (G3, G4, G5, G6) | **Passes** | as the single variants | Every target of G3–G6 and every guard inside on both seed sets (T3.1 0.224 / 0.213, T4.1 0.481 / 0.504, T4.2 0.220 / 0.220, T6.1 1.29 / 1.52) |
| V7r | Runs with V7 | as V7 | Its null run equals V7's bit for bit (check S5); not gated separately |
| V7a (the same mechanisms, Apple) | **Fails** | ln RMSSD device noise primary; wrist temperature alternative tried | At production's wrist noise (0.25 °C) T4.1a 0.541 °C was above [0.441, 0.533] and T4.2a 0.158 below [0.20, 0.26]; with the declared alternative 0.15 °C T4.1a 0.502 is inside but T4.2a 0.187 is still below |
| V7ar | Not run | — | Follows V7a |

V7 holds the mechanisms whose single variant passed: G3, G4, G5 and G6 (V6 passed, so G6 enters); not G1 (V1 failed) and not
G2 (V2 failed). V7a holds the same mechanisms on the Apple path (section 4.5 item 5), so it holds no G1 either although V1a
passed (section 9.4).

### 9.3 The steps, in order

1. V1 at primary (`full`): s judged by T1.5, 1.337, below → s stronger. V1 with `g1.s=stronger`: T1.5 2.008 inside, keep;
   c by T1.1 89.7 % inside, keep primary; q_s by T1.3 0.543 inside, keep; q_a by T1a.2 0.513 inside, keep. Every V1 and V1a
   target and V1's guards inside. Holdout at those levels: V1's T1.6 1.045 above → **V1 fails**; V1a inside → **V1a passes**.
2. V2 at primary: T2.1 1.314 % below → ln RMSSD ν stronger (3); T2.2 2.670 % and T2.3 1.647 % inside, keep. V2 with
   `g2.hrv=stronger`: T2.1 1.593 % below → **V2 fails** (no other level is tried).
3. V3 at primary: T3.1 0.2255 inside. Holdout 0.214 inside → **passes**.
4. V4 at primary: T4.1 0.482 inside, then T4.2 0.219 inside. Holdout inside → **passes**.
5. V5 at primary: (e) T5.8 66.0, (d) T5.3 1.69 %, (b) T5.5 72.8, (g) T5.6 63.3, (c) T5.1 65.8, (f) T5.9 10.6, (a) T5.7 36.9,
   each inside; every other G5 target and the guards inside. Holdout inside → **passes**.
6. V6 (G5 at V5's levels, G6 primary): T6.1 1.29 inside; every G5 and G6 target and the guards inside. Holdout inside →
   **passes**.
7. V7 / V7a with G3–G6 (`--mechanisms G3,G4,G5,G6`): V7 inside everywhere. V7a's ln RMSSD device noise: T3.1a 0.251 inside,
   keep 0.12. Wrist temperature: T4.1a 0.541 above and T4.2a 0.158 below → the alternative 0.15 °C: T4.1a 0.502 inside, T4.2a
   0.187 below → **V7a fails**. V7 on the holdout seeds: inside everywhere → **V7 passes**.

Seventeen dumps in all (the production check, ten on the tuning seeds, six on the holdout seeds), each followed by
`realism.py --gate`; the V7 holdout dump's Apple columns (V7a at primary) were printed but not judged, V7a having failed. The JSON of every dump stayed in the scratch directory with the data and was deleted with it.

### 9.4 Checks and things the preregistration did not foresee

Reported here; none of them changed a level, a target, a tolerance or a rule.

- **Check S3 does not hold as stated.** In the V2 dump the within-person SD medians are −2.0 % (ln RMSSD), −4.2 % (respiratory
  rate) and +0.2 % (skin temperature) against production at ν 4 / 4 / 6, and −5.5 % for ln RMSSD at ν 3; S3 asks for 3 %. The
  code does what section 3.3 says: pooled over every night, the mean square of the rebuilt unit-variance residual series is
  0.960 for respiratory rate at ν 4 and 0.886 for ln RMSSD at ν 3 (1 by construction in production). Two things the section did not take into account lower the SD: the
  declared clamp at |e'| ≤ 6 removes about 4 % of a unit-variance Student-t's variance at ν 4 and about 14 % at ν 3, and the
  median of 68-night sample SDs falls further under heavy tails at the same variance (the residual series' own median window SD
  moves −4.3 % for respiratory rate). G2's "the SD stays the same" holds only without the clamp and only for the pooled
  variance. V2 failed the gate anyway, so no replay contains G2.
- **V1 fails and V1a passes; the preregistration has no rule for that combination.** Section 4.5 item 5 says V7 holds every
  mechanism whose single variant passed and V7a "the same mechanisms on the Apple path, with V1a's q_a if V1a passed". Read as
  written, V7a holds V7's mechanisms, so no G1; that is what was run. The other reading (G1 in V7a because its Apple single
  variant passed) would be a decision for Roger. It would not have saved V7a: its failure is the wrist temperature, which G1
  does not touch.
- **G1's population gap rate rests on a per-person class draw over 120 users.** The draw makes 11 of the tuning seeds' 120
  users intermittent at s 0.15 (9 %; 18 at s 0.22) and 21 of the holdout seeds' (27 at s 0.22). That is why T1.5 was low at
  primary on the tuning seeds and T1.6 high at the stronger level on the holdout seeds: the binomial spread of the class alone
  moves the gap rates by about ± 30 % between seed sets, wider than T1.6's band. A new attempt would need a larger population or
  a class quota (a new preregistration).
- **G2's ln RMSSD tails are diluted by the shared part of the innovation.** Section 3.3 keeps the part of the HRV innovation
  shared with RHR Gaussian; with ρ from −0.7 to −0.3 the Student-t part carries √(1 − ρ²) of it, so even ν 3 reached only
  1.59 % of nights beyond 3 robust SD.
- **V7a's wrist temperature cannot reach both bands with white device noise.** Lowering the noise to the alternative brings the
  SD inside but lag-1 stays below 0.20: G4's latent lag-1 is 0.22, and any white device noise lowers it further.
- **On a phone, a short Apple Watch night is not a night** (Stage A's check of section 3.6 (d)): `SleepSessionBuilder` keeps a
  main sleep only from 3 hours asleep, so the 60–180-minute nights of G5 would be a nap or nothing. The lab's Apple assembler
  builds the session itself and keeps them, which the preregistration expected production to do. It concerns V7a, which failed;
  V1a has no G5.
- **The Mac round** repeats the production and V7 dumps for the record (preregistration section 10); a statistic that differs at
  the digits shown is a defect to explain, and the gate decision is not reopened.

### 9.5 Every dump's statistics

Every statistic of sections 4.3 and 4.4 for every dump, per variant; "(in)", "**below**" and "**above**" mark the targets and
guards the variant is tested on, the rest are printed for the record. Shares are of nights or of windows as in section 5.

#### V1 (G1, WHOOP path)

| Id | Statistic | Tolerance | V1 full, primary | V1 full, g1.s=stronger | V1 holdout, g1.s=stronger |
|---|---|---|---|---|---|
| T1.1 | Median coverage | [84.00, 95.00] % | 91.176 % (in) | 89.706 % (in) | 86.765 % (in) |
| T1.2 | Windows below 80 % coverage | [25.00, 50.00] % | 22.398 % (**below**) | 25.433 % (in) | 33.311 % (in) |
| T1.3 | P(missing ∣ previous missing), pooled | [0.5, 0.7] | 0.4833 (**below**) | 0.5429 (in) | 0.5966 (in) |
| T1.4 | Missing nights in runs of 8 or more | [30.00, 55.00] % | 24.546 % (**below**) | 34.938 % (in) | 43.780 % (in) |
| T1.5 | Gaps of 8+ nights per person-year | [1.53, 3.45] | 1.3374 (**below**) | 2.0084 (in) | 3.0114 (in) |
| T1.6 | Gaps of 15+ nights per person-year | [0.5, 1.0] | 0.4099 (**below**) | 0.6167 (in) | 1.0447 (**above**) |
| T2.1 | ln RMSSD nights beyond 3 robust SD, pooled | [1.60, 3.60] % | 0.588 % | 0.602 % | 0.632 % |
| T2.2 | Respiratory rate nights beyond 3 robust SD, pooled | [1.69, 3.80] % | 0.562 % | 0.570 % | 0.604 % |
| T2.3 | Skin temperature nights beyond 3 robust SD, pooled | [1.00, 2.25] % | 0.967 % | 0.997 % | 1.012 % |
| T3.1 | ln RMSSD within-person SD | [0.188, 0.258] | 0.1790 | 0.1787 | 0.1740 |
| T4.1 | Skin temperature within-person SD (deg C) | [0.441, 0.533] | 0.2593 | 0.2587 | 0.2749 |
| T4.2 | Skin temperature lag-1 autocorrelation | [0.2, 0.26] | 0.4938 | 0.4938 | 0.4776 |
| T5.1 | Sleep-duration within-person SD, nights of 3 h or more (min) | [62.2, 76.0] | 46.2286 | 46.2286 | 46.9779 |
| T5.2 | Sleep-duration within-person SD, all nights (min) | [76.5, 89.9] | 46.2286 | 46.2286 | 46.9779 |
| T5.3 | Recorded nights shorter than 3 h, per person (median) | [1.40, 3.20] % | 0.000 % | 0.000 % | 0.000 % |
| T5.4 | Sleep duration nights beyond 3 robust SD, pooled | [2.60, 5.85] % | 0.878 % | 0.885 % | 0.924 % |
| T5.5 | Sleep-onset within-person SD (min) | [64.0, 77.7] | 53.1166 | 53.0450 | 53.4651 |
| T5.6 | Sleep-midpoint within-person SD (min) | [52.8, 70.2] | 53.2313 | 53.2154 | 53.1252 |
| T5.7 | Weekend - weekday sleep midpoint, median (min) | [28.1, 45.0] | 70.7029 | 71.1006 | 71.9895 |
| T5.8 | Between-person SD of mean sleep onset (min) | [58.0, 86.0] | 36.5554 | 36.6206 | 39.8456 |
| T5.9 | Weekend - weekday sleep duration, median (min) | [-5.5, 18.5] | 16.0935 | 15.9263 | 13.1721 |
| T6.1 | Weekend - weekday sleep heart rate, median (bpm) | [0.27, 1.9] | 2.7306 | 2.7083 | 3.1655 |
| T6.2 | Weekend - weekday ln RMSSD, median | [-0.077, -0.013] | -0.0769 | -0.0761 | -0.0855 |
| R6.1 | Share of people with weekend - weekday sleep heart rate > 0 | reported | 95.781 % | 95.670 % | 95.063 % |
| K1 | Sleep heart rate lag-1 autocorrelation | [0.26, 0.36] | 0.3449 (in) | 0.3449 (in) | 0.3290 (in) |
| K2 | Sleep heart rate nights beyond 3 robust SD, pooled | [1.63, 3.68] % | 2.215 % (in) | 2.211 % (in) | 2.535 % (in) |
| K3 | ln RMSSD lag-1 autocorrelation | [0.19, 0.36] | 0.3220 (in) | 0.3222 (in) | 0.3145 (in) |
| K4 | Sleep-duration lag-1 autocorrelation | [-0.1, 0.1] | 0.0208 (in) | 0.0191 (in) | 0.0103 (in) |
| K5 | Between-person SD of mean skin temperature (deg C) | [0.47, 0.7] | 0.5492 (in) | 0.5509 (in) | 0.5796 (in) |
| K6 | Weekend - weekday sleep duration, median (min); variants without G5 | [-5.5, 18.5] | 16.0935 (in) | 15.9263 (in) | 13.1721 (in) |

Gap counts on whole records: V1 full, primary: 398 / 122 gaps of 8+ / 15+ nights over 297.6 person-years; V1 full, g1.s=stronger: 596 / 183 gaps of 8+ / 15+ nights over 296.8 person-years; V1 holdout, g1.s=stronger: 908 / 315 gaps of 8+ / 15+ nights over 301.5 person-years.

#### V1a (G1, Apple path)

| Id | Statistic | Tolerance | V1 full, primary | V1 full, g1.s=stronger | V1 holdout, g1.s=stronger |
|---|---|---|---|---|---|
| T1a.1 | Apple median coverage | [73.90, 81.90] % | 78.462 % (in) | 77.612 % (in) | 76.923 % (in) |
| T1a.2 | Apple P(missing ∣ previous missing), pooled | [0.5, 0.7] | 0.4731 (**below**) | 0.5133 (in) | 0.5633 (in) |
| T1a.3 | Apple gaps of 8+ nights per person-year | [1.53, 3.45] | 1.3813 (**below**) | 2.0621 (in) | 3.0700 (in) |
| T1a.4 | Apple gaps of 15+ nights per person-year | [0.5, 1.0] | 0.3932 (**below**) | 0.5863 (in) | 0.9946 (in) |
| T2.1a | ln RMSSD nights beyond 3 robust SD, pooled | [1.60, 3.60] % | 0.626 % | 0.649 % | 0.735 % |
| T2.2a | Respiratory rate nights beyond 3 robust SD, pooled | [1.69, 3.80] % | 0.685 % | 0.674 % | 0.710 % |
| T2.3a | Skin temperature nights beyond 3 robust SD, pooled | [1.00, 2.25] % | 0.714 % | 0.723 % | 0.747 % |
| T3.1a | ln RMSSD within-person SD | [0.188, 0.258] | 0.2131 | 0.2131 | 0.2158 |
| T4.1a | Skin temperature within-person SD (deg C) | [0.441, 0.533] | 0.3573 | 0.3570 | 0.3658 |
| T4.2a | Skin temperature lag-1 autocorrelation | [0.2, 0.26] | 0.2367 | 0.2365 | 0.2500 |
| T5.1a | Sleep-duration within-person SD, nights of 3 h or more (min) | [62.2, 76.0] | 48.8875 | 48.8715 | 48.9445 |
| T5.2a | Sleep-duration within-person SD, all nights (min) | [76.5, 89.9] | 48.8875 | 48.8715 | 48.9445 |
| T5.3a | Recorded nights shorter than 3 h, per person (median) | [1.40, 3.20] % | 0.000 % | 0.000 % | 0.000 % |
| T5.4a | Sleep duration nights beyond 3 robust SD, pooled | [2.60, 5.85] % | 0.902 % | 0.901 % | 0.936 % |
| T5.5a | Sleep-onset within-person SD (min) | [64.0, 77.7] | 52.7361 | 52.7462 | 53.3096 |
| T5.6a | Sleep-midpoint within-person SD (min) | [52.8, 70.2] | 53.4440 | 53.3565 | 52.7408 |
| T5.7a | Weekend - weekday sleep midpoint, median (min) | [28.1, 45.0] | 71.1772 | 71.2697 | 71.6137 |
| T5.8a | Between-person SD of mean sleep onset (min) | [58.0, 86.0] | 36.7301 | 36.7872 | 40.0849 |
| T5.9a | Weekend - weekday sleep duration, median (min) | [-5.5, 18.5] | 16.7504 | 16.8277 | 13.9000 |
| T6.1a | Weekend - weekday sleep heart rate, median (bpm) | [0.27, 1.9] | 2.6689 | 2.6472 | 3.0994 |
| T6.2a | Weekend - weekday ln RMSSD, median | [-0.077, -0.013] | -0.0770 | -0.0755 | -0.0887 |
| R6.1 | Share of people with weekend - weekday sleep heart rate > 0 | reported | 95.207 % | 94.977 % | 93.758 % |
| K1 | Sleep heart rate lag-1 autocorrelation | [0.26, 0.36] | 0.2985 (reported) | 0.2985 (reported) | 0.2846 (reported) |
| K2 | Sleep heart rate nights beyond 3 robust SD, pooled | [1.63, 3.68] % | 1.367 % (reported) | 1.380 % (reported) | 1.598 % (reported) |
| K3 | ln RMSSD lag-1 autocorrelation | [0.19, 0.36] | 0.2408 (reported) | 0.2404 (reported) | 0.2017 (reported) |
| K4 | Sleep-duration lag-1 autocorrelation | [-0.1, 0.1] | 0.0145 (reported) | 0.0114 (reported) | 0.0050 (reported) |
| K5 | Between-person SD of mean skin temperature (deg C) | [0.47, 0.7] | 0.6359 (reported) | 0.6378 (reported) | 0.6801 (reported) |
| K6 | Weekend - weekday sleep duration, median (min); variants without G5 | [-5.5, 18.5] | 16.7504 (reported) | 16.8277 (reported) | 13.9000 (reported) |

Gap counts on whole records: V1 full, primary: 411 / 117 gaps of 8+ / 15+ nights over 297.5 person-years; V1 full, g1.s=stronger: 612 / 174 gaps of 8+ / 15+ nights over 296.8 person-years; V1 holdout, g1.s=stronger: 926 / 300 gaps of 8+ / 15+ nights over 301.6 person-years.

#### V2 (G2)

| Id | Statistic | Tolerance | V2 full, primary | V2 full, g2.hrv=stronger |
|---|---|---|---|---|
| T1.1 | Median coverage | [84.00, 95.00] % | 92.647 % | 92.647 % |
| T1.2 | Windows below 80 % coverage | [25.00, 50.00] % | 4.805 % | 4.805 % |
| T1.3 | P(missing ∣ previous missing), pooled | [0.5, 0.7] | 0.2886 | 0.2886 |
| T1.4 | Missing nights in runs of 8 or more | [30.00, 55.00] % | 12.685 % | 12.685 % |
| T1.5 | Gaps of 8+ nights per person-year | [1.53, 3.45] | 0.3484 | 0.3484 |
| T1.6 | Gaps of 15+ nights per person-year | [0.5, 1.0] | 0.2244 | 0.2244 |
| T2.1 | ln RMSSD nights beyond 3 robust SD, pooled | [1.60, 3.60] % | 1.314 % (**below**) | 1.593 % (**below**) |
| T2.2 | Respiratory rate nights beyond 3 robust SD, pooled | [1.69, 3.80] % | 2.670 % (in) | 2.670 % (in) |
| T2.3 | Skin temperature nights beyond 3 robust SD, pooled | [1.00, 2.25] % | 1.647 % (in) | 1.647 % (in) |
| T3.1 | ln RMSSD within-person SD | [0.188, 0.258] | 0.1760 | 0.1698 |
| T4.1 | Skin temperature within-person SD (deg C) | [0.441, 0.533] | 0.2597 | 0.2597 |
| T4.2 | Skin temperature lag-1 autocorrelation | [0.2, 0.26] | 0.4995 | 0.4995 |
| T5.1 | Sleep-duration within-person SD, nights of 3 h or more (min) | [62.2, 76.0] | 46.5974 | 46.5974 |
| T5.2 | Sleep-duration within-person SD, all nights (min) | [76.5, 89.9] | 46.5974 | 46.5974 |
| T5.3 | Recorded nights shorter than 3 h, per person (median) | [1.40, 3.20] % | 0.000 % | 0.000 % |
| T5.4 | Sleep duration nights beyond 3 robust SD, pooled | [2.60, 5.85] % | 0.875 % | 0.875 % |
| T5.5 | Sleep-onset within-person SD (min) | [64.0, 77.7] | 53.3030 | 53.3030 |
| T5.6 | Sleep-midpoint within-person SD (min) | [52.8, 70.2] | 53.3832 | 53.3832 |
| T5.7 | Weekend - weekday sleep midpoint, median (min) | [28.1, 45.0] | 71.3034 | 71.3034 |
| T5.8 | Between-person SD of mean sleep onset (min) | [58.0, 86.0] | 36.5197 | 36.5197 |
| T5.9 | Weekend - weekday sleep duration, median (min) | [-5.5, 18.5] | 15.7477 | 15.7477 |
| T6.1 | Weekend - weekday sleep heart rate, median (bpm) | [0.27, 1.9] | 2.6972 | 2.6972 |
| T6.2 | Weekend - weekday ln RMSSD, median | [-0.077, -0.013] | -0.0746 | -0.0757 |
| R6.1 | Share of people with weekend - weekday sleep heart rate > 0 | reported | 95.844 % | 95.844 % |
| K1 | Sleep heart rate lag-1 autocorrelation | [0.26, 0.36] | 0.3475 (in) | 0.3475 (in) |
| K2 | Sleep heart rate nights beyond 3 robust SD, pooled | [1.63, 3.68] % | 2.339 % (in) | 2.339 % (in) |
| K3 | ln RMSSD lag-1 autocorrelation | [0.19, 0.36] | 0.3295 (in) | 0.3304 (in) |
| K4 | Sleep-duration lag-1 autocorrelation | [-0.1, 0.1] | 0.0224 (in) | 0.0224 (in) |
| K5 | Between-person SD of mean skin temperature (deg C) | [0.47, 0.7] | 0.5495 (in) | 0.5495 (in) |
| K6 | Weekend - weekday sleep duration, median (min); variants without G5 | [-5.5, 18.5] | 15.7477 (in) | 15.7477 (in) |
| K7 | Median coverage; variants without G1 (other than V1 and V7) | [84.00, 95.00] % | 92.647 % (in) | 92.647 % (in) |

Gap counts on whole records: V2 full, primary: 104 / 67 gaps of 8+ / 15+ nights over 298.5 person-years; V2 full, g2.hrv=stronger: 104 / 67 gaps of 8+ / 15+ nights over 298.5 person-years.

#### V3 (G3)

| Id | Statistic | Tolerance | V3 full, primary | V3 holdout, primary |
|---|---|---|---|---|
| T1.1 | Median coverage | [84.00, 95.00] % | 92.647 % | 92.537 % |
| T1.2 | Windows below 80 % coverage | [25.00, 50.00] % | 4.805 % | 5.079 % |
| T1.3 | P(missing ∣ previous missing), pooled | [0.5, 0.7] | 0.2886 | 0.2768 |
| T1.4 | Missing nights in runs of 8 or more | [30.00, 55.00] % | 12.685 % | 12.653 % |
| T1.5 | Gaps of 8+ nights per person-year | [1.53, 3.45] | 0.3484 | 0.3582 |
| T1.6 | Gaps of 15+ nights per person-year | [0.5, 1.0] | 0.2244 | 0.2169 |
| T2.1 | ln RMSSD nights beyond 3 robust SD, pooled | [1.60, 3.60] % | 0.562 % | 0.591 % |
| T2.2 | Respiratory rate nights beyond 3 robust SD, pooled | [1.69, 3.80] % | 0.529 % | 0.566 % |
| T2.3 | Skin temperature nights beyond 3 robust SD, pooled | [1.00, 2.25] % | 0.948 % | 1.035 % |
| T3.1 | ln RMSSD within-person SD | [0.188, 0.258] | 0.2255 (in) | 0.2145 (in) |
| T4.1 | Skin temperature within-person SD (deg C) | [0.441, 0.533] | 0.2591 | 0.2745 |
| T4.2 | Skin temperature lag-1 autocorrelation | [0.2, 0.26] | 0.4967 | 0.4811 |
| T5.1 | Sleep-duration within-person SD, nights of 3 h or more (min) | [62.2, 76.0] | 46.5974 | 46.6727 |
| T5.2 | Sleep-duration within-person SD, all nights (min) | [76.5, 89.9] | 46.5974 | 46.6727 |
| T5.3 | Recorded nights shorter than 3 h, per person (median) | [1.40, 3.20] % | 0.000 % | 0.000 % |
| T5.4 | Sleep duration nights beyond 3 robust SD, pooled | [2.60, 5.85] % | 0.875 % | 0.931 % |
| T5.5 | Sleep-onset within-person SD (min) | [64.0, 77.7] | 53.3030 | 53.6415 |
| T5.6 | Sleep-midpoint within-person SD (min) | [52.8, 70.2] | 53.3832 | 52.8784 |
| T5.7 | Weekend - weekday sleep midpoint, median (min) | [28.1, 45.0] | 71.3034 | 71.7104 |
| T5.8 | Between-person SD of mean sleep onset (min) | [58.0, 86.0] | 36.5197 | 39.9033 |
| T5.9 | Weekend - weekday sleep duration, median (min) | [-5.5, 18.5] | 15.7477 | 12.8351 |
| T6.1 | Weekend - weekday sleep heart rate, median (bpm) | [0.27, 1.9] | 2.6972 | 3.1478 |
| T6.2 | Weekend - weekday ln RMSSD, median | [-0.077, -0.013] | -0.0745 | -0.0879 |
| R6.1 | Share of people with weekend - weekday sleep heart rate > 0 | reported | 95.844 % | 95.683 % |
| K1 | Sleep heart rate lag-1 autocorrelation | [0.26, 0.36] | 0.3475 (in) | 0.3296 (in) |
| K2 | Sleep heart rate nights beyond 3 robust SD, pooled | [1.63, 3.68] % | 2.339 % (in) | 2.559 % (in) |
| K3 | ln RMSSD lag-1 autocorrelation | [0.19, 0.36] | 0.3283 (in) | 0.3323 (in) |
| K4 | Sleep-duration lag-1 autocorrelation | [-0.1, 0.1] | 0.0224 (in) | 0.0135 (in) |
| K5 | Between-person SD of mean skin temperature (deg C) | [0.47, 0.7] | 0.5491 (in) | 0.5770 (in) |
| K6 | Weekend - weekday sleep duration, median (min); variants without G5 | [-5.5, 18.5] | 15.7477 (in) | 12.8351 (in) |
| K7 | Median coverage; variants without G1 (other than V1 and V7) | [84.00, 95.00] % | 92.647 % (in) | 92.537 % (in) |

Gap counts on whole records: V3 full, primary: 104 / 67 gaps of 8+ / 15+ nights over 298.5 person-years; V3 holdout, primary: 109 / 66 gaps of 8+ / 15+ nights over 304.3 person-years.

#### V4 (G4)

| Id | Statistic | Tolerance | V4 full, primary | V4 holdout, primary |
|---|---|---|---|---|
| T1.1 | Median coverage | [84.00, 95.00] % | 92.647 % | 92.537 % |
| T1.2 | Windows below 80 % coverage | [25.00, 50.00] % | 4.805 % | 5.079 % |
| T1.3 | P(missing ∣ previous missing), pooled | [0.5, 0.7] | 0.2886 | 0.2768 |
| T1.4 | Missing nights in runs of 8 or more | [30.00, 55.00] % | 12.685 % | 12.653 % |
| T1.5 | Gaps of 8+ nights per person-year | [1.53, 3.45] | 0.3484 | 0.3582 |
| T1.6 | Gaps of 15+ nights per person-year | [0.5, 1.0] | 0.2244 | 0.2169 |
| T2.1 | ln RMSSD nights beyond 3 robust SD, pooled | [1.60, 3.60] % | 0.615 % | 0.614 % |
| T2.2 | Respiratory rate nights beyond 3 robust SD, pooled | [1.69, 3.80] % | 0.529 % | 0.566 % |
| T2.3 | Skin temperature nights beyond 3 robust SD, pooled | [1.00, 2.25] % | 0.609 % | 0.589 % |
| T3.1 | ln RMSSD within-person SD | [0.188, 0.258] | 0.1796 | 0.1752 |
| T4.1 | Skin temperature within-person SD (deg C) | [0.441, 0.533] | 0.4819 (in) | 0.5039 (in) |
| T4.2 | Skin temperature lag-1 autocorrelation | [0.2, 0.26] | 0.2194 (in) | 0.2172 (in) |
| T5.1 | Sleep-duration within-person SD, nights of 3 h or more (min) | [62.2, 76.0] | 46.5974 | 46.6727 |
| T5.2 | Sleep-duration within-person SD, all nights (min) | [76.5, 89.9] | 46.5974 | 46.6727 |
| T5.3 | Recorded nights shorter than 3 h, per person (median) | [1.40, 3.20] % | 0.000 % | 0.000 % |
| T5.4 | Sleep duration nights beyond 3 robust SD, pooled | [2.60, 5.85] % | 0.875 % | 0.931 % |
| T5.5 | Sleep-onset within-person SD (min) | [64.0, 77.7] | 53.3030 | 53.6415 |
| T5.6 | Sleep-midpoint within-person SD (min) | [52.8, 70.2] | 53.3832 | 52.8784 |
| T5.7 | Weekend - weekday sleep midpoint, median (min) | [28.1, 45.0] | 71.3034 | 71.7104 |
| T5.8 | Between-person SD of mean sleep onset (min) | [58.0, 86.0] | 36.5197 | 39.9033 |
| T5.9 | Weekend - weekday sleep duration, median (min) | [-5.5, 18.5] | 15.7477 | 12.8351 |
| T6.1 | Weekend - weekday sleep heart rate, median (bpm) | [0.27, 1.9] | 2.6972 | 3.1478 |
| T6.2 | Weekend - weekday ln RMSSD, median | [-0.077, -0.013] | -0.0750 | -0.0877 |
| R6.1 | Share of people with weekend - weekday sleep heart rate > 0 | reported | 95.844 % | 95.683 % |
| K1 | Sleep heart rate lag-1 autocorrelation | [0.26, 0.36] | 0.3475 (in) | 0.3296 (in) |
| K2 | Sleep heart rate nights beyond 3 robust SD, pooled | [1.63, 3.68] % | 2.339 % (in) | 2.559 % (in) |
| K3 | ln RMSSD lag-1 autocorrelation | [0.19, 0.36] | 0.3294 (in) | 0.3251 (in) |
| K4 | Sleep-duration lag-1 autocorrelation | [-0.1, 0.1] | 0.0224 (in) | 0.0135 (in) |
| K5 | Between-person SD of mean skin temperature (deg C) | [0.47, 0.7] | 0.5516 (in) | 0.5791 (in) |
| K6 | Weekend - weekday sleep duration, median (min); variants without G5 | [-5.5, 18.5] | 15.7477 (in) | 12.8351 (in) |
| K7 | Median coverage; variants without G1 (other than V1 and V7) | [84.00, 95.00] % | 92.647 % (in) | 92.537 % (in) |

Gap counts on whole records: V4 full, primary: 104 / 67 gaps of 8+ / 15+ nights over 298.5 person-years; V4 holdout, primary: 109 / 66 gaps of 8+ / 15+ nights over 304.3 person-years.

#### V5 (G5)

| Id | Statistic | Tolerance | V5 full, primary | V5 holdout, primary |
|---|---|---|---|---|
| T1.1 | Median coverage | [84.00, 95.00] % | 92.647 % | 92.537 % |
| T1.2 | Windows below 80 % coverage | [25.00, 50.00] % | 4.805 % | 5.079 % |
| T1.3 | P(missing ∣ previous missing), pooled | [0.5, 0.7] | 0.2886 | 0.2768 |
| T1.4 | Missing nights in runs of 8 or more | [30.00, 55.00] % | 12.685 % | 12.653 % |
| T1.5 | Gaps of 8+ nights per person-year | [1.53, 3.45] | 0.3484 | 0.3582 |
| T1.6 | Gaps of 15+ nights per person-year | [0.5, 1.0] | 0.2244 | 0.2169 |
| T2.1 | ln RMSSD nights beyond 3 robust SD, pooled | [1.60, 3.60] % | 0.595 % | 0.596 % |
| T2.2 | Respiratory rate nights beyond 3 robust SD, pooled | [1.69, 3.80] % | 0.529 % | 0.566 % |
| T2.3 | Skin temperature nights beyond 3 robust SD, pooled | [1.00, 2.25] % | 0.948 % | 1.035 % |
| T3.1 | ln RMSSD within-person SD | [0.188, 0.258] | 0.1788 | 0.1735 |
| T4.1 | Skin temperature within-person SD (deg C) | [0.441, 0.533] | 0.2591 | 0.2745 |
| T4.2 | Skin temperature lag-1 autocorrelation | [0.2, 0.26] | 0.4967 | 0.4811 |
| T5.1 | Sleep-duration within-person SD, nights of 3 h or more (min) | [62.2, 76.0] | 65.8054 (in) | 65.5199 (in) |
| T5.2 | Sleep-duration within-person SD, all nights (min) | [76.5, 89.9] | 78.8825 (in) | 79.0838 (in) |
| T5.3 | Recorded nights shorter than 3 h, per person (median) | [1.40, 3.20] % | 1.695 % (in) | 1.754 % (in) |
| T5.4 | Sleep duration nights beyond 3 robust SD, pooled | [2.60, 5.85] % | 3.245 % (in) | 3.293 % (in) |
| T5.5 | Sleep-onset within-person SD (min) | [64.0, 77.7] | 72.8366 (in) | 71.7915 (in) |
| T5.6 | Sleep-midpoint within-person SD (min) | [52.8, 70.2] | 63.2820 (in) | 62.2172 (in) |
| T5.7 | Weekend - weekday sleep midpoint, median (min) | [28.1, 45.0] | 36.8553 (in) | 37.0966 (in) |
| T5.8 | Between-person SD of mean sleep onset (min) | [58.0, 86.0] | 65.9632 (in) | 72.3456 (in) |
| T5.9 | Weekend - weekday sleep duration, median (min) | [-5.5, 18.5] | 10.6355 (in) | 7.6978 (in) |
| T6.1 | Weekend - weekday sleep heart rate, median (bpm) | [0.27, 1.9] | 2.1205 | 2.5852 |
| T6.2 | Weekend - weekday ln RMSSD, median | [-0.077, -0.013] | -0.0590 | -0.0702 |
| R6.1 | Share of people with weekend - weekday sleep heart rate > 0 | reported | 88.766 % | 90.984 % |
| K1 | Sleep heart rate lag-1 autocorrelation | [0.26, 0.36] | 0.3318 (in) | 0.3219 (in) |
| K2 | Sleep heart rate nights beyond 3 robust SD, pooled | [1.63, 3.68] % | 2.108 % (in) | 2.379 % (in) |
| K3 | ln RMSSD lag-1 autocorrelation | [0.19, 0.36] | 0.3247 (in) | 0.3227 (in) |
| K4 | Sleep-duration lag-1 autocorrelation | [-0.1, 0.1] | -0.0005 (in) | -0.0080 (in) |
| K5 | Between-person SD of mean skin temperature (deg C) | [0.47, 0.7] | 0.5491 (in) | 0.5770 (in) |
| K7 | Median coverage; variants without G1 (other than V1 and V7) | [84.00, 95.00] % | 92.647 % (in) | 92.537 % (in) |

Gap counts on whole records: V5 full, primary: 104 / 67 gaps of 8+ / 15+ nights over 298.5 person-years; V5 holdout, primary: 109 / 66 gaps of 8+ / 15+ nights over 304.3 person-years.

#### V6 (G5 + G6)

| Id | Statistic | Tolerance | V6 full, primary | V6 holdout, primary |
|---|---|---|---|---|
| T1.1 | Median coverage | [84.00, 95.00] % | 92.647 % | 92.537 % |
| T1.2 | Windows below 80 % coverage | [25.00, 50.00] % | 4.805 % | 5.079 % |
| T1.3 | P(missing ∣ previous missing), pooled | [0.5, 0.7] | 0.2886 | 0.2768 |
| T1.4 | Missing nights in runs of 8 or more | [30.00, 55.00] % | 12.685 % | 12.653 % |
| T1.5 | Gaps of 8+ nights per person-year | [1.53, 3.45] | 0.3484 | 0.3582 |
| T1.6 | Gaps of 15+ nights per person-year | [0.5, 1.0] | 0.2244 | 0.2169 |
| T2.1 | ln RMSSD nights beyond 3 robust SD, pooled | [1.60, 3.60] % | 0.590 % | 0.614 % |
| T2.2 | Respiratory rate nights beyond 3 robust SD, pooled | [1.69, 3.80] % | 0.527 % | 0.578 % |
| T2.3 | Skin temperature nights beyond 3 robust SD, pooled | [1.00, 2.25] % | 0.937 % | 1.007 % |
| T3.1 | ln RMSSD within-person SD | [0.188, 0.258] | 0.1778 | 0.1721 |
| T4.1 | Skin temperature within-person SD (deg C) | [0.441, 0.533] | 0.2589 | 0.2743 |
| T4.2 | Skin temperature lag-1 autocorrelation | [0.2, 0.26] | 0.4972 | 0.4794 |
| T5.1 | Sleep-duration within-person SD, nights of 3 h or more (min) | [62.2, 76.0] | 66.0633 (in) | 66.1581 (in) |
| T5.2 | Sleep-duration within-person SD, all nights (min) | [76.5, 89.9] | 79.1861 (in) | 79.3406 (in) |
| T5.3 | Recorded nights shorter than 3 h, per person (median) | [1.40, 3.20] % | 1.724 % (in) | 1.786 % (in) |
| T5.4 | Sleep duration nights beyond 3 robust SD, pooled | [2.60, 5.85] % | 3.200 % (in) | 3.251 % (in) |
| T5.5 | Sleep-onset within-person SD (min) | [64.0, 77.7] | 72.6095 (in) | 71.2069 (in) |
| T5.6 | Sleep-midpoint within-person SD (min) | [52.8, 70.2] | 62.9441 (in) | 61.8426 (in) |
| T5.7 | Weekend - weekday sleep midpoint, median (min) | [28.1, 45.0] | 33.7013 (in) | 33.6187 (in) |
| T5.8 | Between-person SD of mean sleep onset (min) | [58.0, 86.0] | 65.9918 (in) | 72.3209 (in) |
| T5.9 | Weekend - weekday sleep duration, median (min) | [-5.5, 18.5] | 14.6561 (in) | 13.2812 (in) |
| T6.1 | Weekend - weekday sleep heart rate, median (bpm) | [0.27, 1.9] | 1.2935 (in) | 1.5222 (in) |
| T6.2 | Weekend - weekday ln RMSSD, median | [-0.077, -0.013] | -0.0378 (in) | -0.0434 (in) |
| R6.1 | Share of people with weekend - weekday sleep heart rate > 0 | reported | 84.286 % | 87.048 % |
| K1 | Sleep heart rate lag-1 autocorrelation | [0.26, 0.36] | 0.3335 (in) | 0.3153 (in) |
| K2 | Sleep heart rate nights beyond 3 robust SD, pooled | [1.63, 3.68] % | 2.077 % (in) | 2.370 % (in) |
| K3 | ln RMSSD lag-1 autocorrelation | [0.19, 0.36] | 0.3300 (in) | 0.3214 (in) |
| K4 | Sleep-duration lag-1 autocorrelation | [-0.1, 0.1] | -0.0031 (in) | -0.0089 (in) |
| K5 | Between-person SD of mean skin temperature (deg C) | [0.47, 0.7] | 0.5492 (in) | 0.5768 (in) |
| K7 | Median coverage; variants without G1 (other than V1 and V7) | [84.00, 95.00] % | 92.647 % (in) | 92.537 % (in) |

Gap counts on whole records: V6 full, primary: 104 / 67 gaps of 8+ / 15+ nights over 298.5 person-years; V6 holdout, primary: 109 / 66 gaps of 8+ / 15+ nights over 304.3 person-years.

#### V7 (G3, G4, G5, G6; WHOOP path)

| Id | Statistic | Tolerance | V7 / V7a full, primary | V7 holdout |
|---|---|---|---|---|
| T1.1 | Median coverage | [84.00, 95.00] % | 92.647 % | 92.537 % |
| T1.2 | Windows below 80 % coverage | [25.00, 50.00] % | 4.805 % | 5.079 % |
| T1.3 | P(missing ∣ previous missing), pooled | [0.5, 0.7] | 0.2886 | 0.2768 |
| T1.4 | Missing nights in runs of 8 or more | [30.00, 55.00] % | 12.685 % | 12.653 % |
| T1.5 | Gaps of 8+ nights per person-year | [1.53, 3.45] | 0.3484 | 0.3582 |
| T1.6 | Gaps of 15+ nights per person-year | [0.5, 1.0] | 0.2244 | 0.2169 |
| T2.1 | ln RMSSD nights beyond 3 robust SD, pooled | [1.60, 3.60] % | 0.552 % | 0.589 % |
| T2.2 | Respiratory rate nights beyond 3 robust SD, pooled | [1.69, 3.80] % | 0.527 % | 0.578 % |
| T2.3 | Skin temperature nights beyond 3 robust SD, pooled | [1.00, 2.25] % | 0.606 % | 0.612 % |
| T3.1 | ln RMSSD within-person SD | [0.188, 0.258] | 0.2244 (in) | 0.2131 (in) |
| T4.1 | Skin temperature within-person SD (deg C) | [0.441, 0.533] | 0.4811 (in) | 0.5042 (in) |
| T4.2 | Skin temperature lag-1 autocorrelation | [0.2, 0.26] | 0.2201 (in) | 0.2198 (in) |
| T5.1 | Sleep-duration within-person SD, nights of 3 h or more (min) | [62.2, 76.0] | 66.0633 (in) | 66.1581 (in) |
| T5.2 | Sleep-duration within-person SD, all nights (min) | [76.5, 89.9] | 79.1861 (in) | 79.3406 (in) |
| T5.3 | Recorded nights shorter than 3 h, per person (median) | [1.40, 3.20] % | 1.724 % (in) | 1.786 % (in) |
| T5.4 | Sleep duration nights beyond 3 robust SD, pooled | [2.60, 5.85] % | 3.200 % (in) | 3.251 % (in) |
| T5.5 | Sleep-onset within-person SD (min) | [64.0, 77.7] | 72.6095 (in) | 71.2069 (in) |
| T5.6 | Sleep-midpoint within-person SD (min) | [52.8, 70.2] | 62.9441 (in) | 61.8426 (in) |
| T5.7 | Weekend - weekday sleep midpoint, median (min) | [28.1, 45.0] | 33.7013 (in) | 33.6187 (in) |
| T5.8 | Between-person SD of mean sleep onset (min) | [58.0, 86.0] | 65.9918 (in) | 72.3209 (in) |
| T5.9 | Weekend - weekday sleep duration, median (min) | [-5.5, 18.5] | 14.6561 (in) | 13.2812 (in) |
| T6.1 | Weekend - weekday sleep heart rate, median (bpm) | [0.27, 1.9] | 1.2935 (in) | 1.5222 (in) |
| T6.2 | Weekend - weekday ln RMSSD, median | [-0.077, -0.013] | -0.0378 (in) | -0.0449 (in) |
| R6.1 | Share of people with weekend - weekday sleep heart rate > 0 | reported | 84.286 % | 87.048 % |
| K1 | Sleep heart rate lag-1 autocorrelation | [0.26, 0.36] | 0.3335 (in) | 0.3153 (in) |
| K2 | Sleep heart rate nights beyond 3 robust SD, pooled | [1.63, 3.68] % | 2.077 % (in) | 2.370 % (in) |
| K3 | ln RMSSD lag-1 autocorrelation | [0.19, 0.36] | 0.3292 (in) | 0.3288 (in) |
| K4 | Sleep-duration lag-1 autocorrelation | [-0.1, 0.1] | -0.0031 (in) | -0.0089 (in) |
| K5 | Between-person SD of mean skin temperature (deg C) | [0.47, 0.7] | 0.5518 (in) | 0.5789 (in) |
| K7 | Median coverage; variants without G1 (other than V1 and V7) | [84.00, 95.00] % | 92.647 % (in) | 92.537 % (in) |

Gap counts on whole records: V7 / V7a full, primary: 104 / 67 gaps of 8+ / 15+ nights over 298.5 person-years; V7 holdout: 109 / 66 gaps of 8+ / 15+ nights over 304.3 person-years.

#### V7a (the same mechanisms on the Apple path)

| Id | Statistic | Tolerance | V7 / V7a full, primary | V7 / V7a full, apple.wrist=alternative |
|---|---|---|---|---|
| T1a.1 | Apple median coverage | [73.90, 81.90] % | 77.941 % | 77.941 % |
| T1a.2 | Apple P(missing ∣ previous missing), pooled | [0.5, 0.7] | 0.2786 | 0.2786 |
| T1a.3 | Apple gaps of 8+ nights per person-year | [1.53, 3.45] | 0.0235 | 0.0235 |
| T1a.4 | Apple gaps of 15+ nights per person-year | [0.5, 1.0] | 0.0000 | 0.0000 |
| T2.1a | ln RMSSD nights beyond 3 robust SD, pooled | [1.60, 3.60] % | 0.562 % | 0.562 % |
| T2.2a | Respiratory rate nights beyond 3 robust SD, pooled | [1.69, 3.80] % | 0.646 % | 0.646 % |
| T2.3a | Skin temperature nights beyond 3 robust SD, pooled | [1.00, 2.25] % | 0.699 % | 0.670 % |
| T3.1a | ln RMSSD within-person SD | [0.188, 0.258] | 0.2506 (in) | 0.2506 (in) |
| T4.1a | Skin temperature within-person SD (deg C) | [0.441, 0.533] | 0.5410 (**above**) | 0.5022 (in) |
| T4.2a | Skin temperature lag-1 autocorrelation | [0.2, 0.26] | 0.1576 (**below**) | 0.1874 (**below**) |
| T5.1a | Sleep-duration within-person SD, nights of 3 h or more (min) | [62.2, 76.0] | 68.4933 (in) | 68.4933 (in) |
| T5.2a | Sleep-duration within-person SD, all nights (min) | [76.5, 89.9] | 80.3417 (in) | 80.3417 (in) |
| T5.3a | Recorded nights shorter than 3 h, per person (median) | [1.40, 3.20] % | 1.961 % (in) | 1.961 % (in) |
| T5.4a | Sleep duration nights beyond 3 robust SD, pooled | [2.60, 5.85] % | 3.169 % (in) | 3.169 % (in) |
| T5.5a | Sleep-onset within-person SD (min) | [64.0, 77.7] | 71.9773 (in) | 71.9773 (in) |
| T5.6a | Sleep-midpoint within-person SD (min) | [52.8, 70.2] | 62.6862 (in) | 62.6862 (in) |
| T5.7a | Weekend - weekday sleep midpoint, median (min) | [28.1, 45.0] | 34.0431 (in) | 34.0431 (in) |
| T5.8a | Between-person SD of mean sleep onset (min) | [58.0, 86.0] | 66.3019 (in) | 66.3019 (in) |
| T5.9a | Weekend - weekday sleep duration, median (min) | [-5.5, 18.5] | 16.3108 (in) | 16.3108 (in) |
| T6.1a | Weekend - weekday sleep heart rate, median (bpm) | [0.27, 1.9] | 1.3011 (in) | 1.3011 (in) |
| T6.2a | Weekend - weekday ln RMSSD, median | [-0.077, -0.013] | -0.0368 (in) | -0.0368 (in) |
| R6.1 | Share of people with weekend - weekday sleep heart rate > 0 | reported | 81.818 % | 81.818 % |
| K1 | Sleep heart rate lag-1 autocorrelation | [0.26, 0.36] | 0.2885 (reported) | 0.2885 (reported) |
| K2 | Sleep heart rate nights beyond 3 robust SD, pooled | [1.63, 3.68] % | 1.233 % (reported) | 1.233 % (reported) |
| K3 | ln RMSSD lag-1 autocorrelation | [0.19, 0.36] | 0.2693 (reported) | 0.2693 (reported) |
| K4 | Sleep-duration lag-1 autocorrelation | [-0.1, 0.1] | -0.0056 (reported) | -0.0056 (reported) |
| K5 | Between-person SD of mean skin temperature (deg C) | [0.47, 0.7] | 0.6350 (reported) | 0.6346 (reported) |
| K7 | Median coverage; variants without G1 (other than V1 and V7) | [84.00, 95.00] % | 77.941 % (reported) | 77.941 % (reported) |

Gap counts on whole records: V7 / V7a full, primary: 7 / 0 gaps of 8+ / 15+ nights over 298.4 person-years; V7 / V7a full, apple.wrist=alternative: 7 / 0 gaps of 8+ / 15+ nights over 298.4 person-years.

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
