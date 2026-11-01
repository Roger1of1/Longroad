#!/usr/bin/env python3
"""
Realism statistics for the replay lab's synthetic population against open longitudinal wearable data (research TS-6).
Standard library only; run with `python3 -I`. Raw data stays in the directories outside the repository that fetch.py and
dump-synthetic.sh wrote; this script prints only summary numbers (medians and quartiles across people, pooled shares), never
one person's or one night's values.

    python3 -I tools/replay-realism/realism.py --synthetic SYN.csv [--lifesnaps DIR] [--bidsleep DIR] [--sleep-accel DIR]
                                                [--json OUT.json]

DIR is the --out directory given to fetch.py; SYN.csv is the CSV dump-synthetic.sh wrote. It checks realism, not engine
validity: how the synthetic nights look, not whether the engines decide well on them.

Conventions (README.md has the full list):
- A night is the main sleep that starts on the evening of a calendar date (the evening date). Fitbit files a sleep under the
  date it ends (`dateOfSleep`), so a Fitbit row dated D is the night of evening D - 1; the daily resting heart rate of D is
  paired with that night too, as the lab pairs a night with the day after it.
- Weekend nights are Friday and Saturday evenings (the lab's `nightWeekday` 4 and 5); weekday nights are Sunday to Thursday.
- A person's span runs from the first to the last recorded night; missing runs are counted inside it.
- Synthetic users (two to three years each) are cut into consecutive windows as long as the median real span, and each
  window is scored as one person, so that slow components (season, slow wander) and the sampling noise of a short record
  weigh the same on both sides.
"""
import argparse
import collections
import csv
import datetime
import json
import math
import os
import random
import statistics
import zoneinfo

DAY = datetime.timedelta(days=1)
CHANNELS = ["rhr_sleep", "rhr_day", "ln_rmssd", "resp", "skin_temp", "tst", "onset", "midpoint"]
MIN_SPAN = 28
MIN_RECORDED = 20
# Night timing: a main sleep counts as a night's sleep when it starts between 18:00 on the evening date and 06:00 the next
# morning (minutes from the evening date's midnight). Main sleeps outside it (daytime sleep, shift work) keep the night
# recorded but carry no clock times. The same rule applies to the synthetic nights.
NIGHT_ONSET = (18 * 60, 30 * 60)
# Plausibility bounds for the real data: Fitbit writes 0 for "no value", and the odd reading is off the wrist. Such values
# are treated as missing and counted; the synthetic data never produces them.
BOUNDS = {"rhr_sleep": (30, 120), "rhr_day": (30, 120), "rmssd": (5, 250), "resp": (6, 30), "skin_temp": (30, 38)}
MIN_VALUES = 20
MIN_PAIRS = 10
RUN_CLASSES = [(1, 1, "1"), (2, 2, "2"), (3, 3, "3"), (4, 7, "4-7"), (8, 14, "8-14"), (15, 10 ** 9, "15+")]


# MARK: - Small statistics


def number(text):
    if text is None:
        return None
    text = str(text).strip()
    if text in ("", "nan", "NaN", "None"):
        return None
    try:
        value = float(text)
    except ValueError:
        return None
    return value if math.isfinite(value) else None


def quantile(values, q):
    values = sorted(values)
    if not values:
        return None
    position = (len(values) - 1) * q
    lower = math.floor(position)
    upper = min(lower + 1, len(values) - 1)
    return values[lower] + (values[upper] - values[lower]) * (position - lower)


def summary(values):
    values = [v for v in values if v is not None]
    if not values:
        return None
    return {
        "n": len(values), "median": quantile(values, 0.5), "p25": quantile(values, 0.25), "p75": quantile(values, 0.75),
        "p10": quantile(values, 0.10), "p90": quantile(values, 0.90),
        "mean": statistics.fmean(values), "sd": statistics.stdev(values) if len(values) > 1 else None,
        "median_ci95": bootstrap_median(values),
    }


def bootstrap_median(values, resamples=1000):
    """Percentile bootstrap 95 % interval of the median across people (fixed seed: the same data give the same interval)."""
    if len(values) < 5:
        return None
    rng = random.Random(20261101)
    n = len(values)
    medians = sorted(statistics.median(rng.choices(values, k=n)) for _ in range(resamples))
    return [medians[int(0.025 * resamples)], medians[int(0.975 * resamples) - 1]]


def series_statistics(values):
    """Mean, SD, lag-1 autocorrelation (gaps allowed), SD from successive differences, robust 3-sigma exceedances."""
    present = [v for v in values if v is not None]
    pairs = [(a, b) for a, b in zip(values, values[1:]) if a is not None and b is not None]
    if len(present) < MIN_VALUES or len(pairs) < MIN_PAIRS:
        return None
    mean = statistics.fmean(present)
    variance = sum((v - mean) ** 2 for v in present) / len(present)
    lag1 = None
    if variance > 0:
        lag1 = (sum((a - mean) * (b - mean) for a, b in pairs) / len(pairs)) / variance
    successive = math.sqrt(sum((b - a) ** 2 for a, b in pairs) / (2 * len(pairs)))
    median = statistics.median(present)
    mad = statistics.median(abs(v - median) for v in present) * 1.4826
    exceed = sum(1 for v in present if mad > 0 and abs(v - median) > 3 * mad) / len(present)
    return {"n": len(present), "mean": mean, "sd": statistics.stdev(present), "lag1": lag1, "sd_successive": successive,
            "robust_mad": mad, "exceed3": exceed}


# MARK: - People


def new_person(pid, sex=None, group=None):
    return {"id": pid, "sex": sex, "group": group, "nights": {}}


def night(person, evening):
    return person["nights"].setdefault(evening, {})


def add_midpoints(people):
    """Midpoint of each night's sleep period; clock times outside the night window are dropped (and flagged)."""
    for person in people.values():
        for record in person["nights"].values():
            onset = record.get("onset")
            if onset is not None and not NIGHT_ONSET[0] <= onset <= NIGHT_ONSET[1]:
                record["onset_outside_night"] = True
                record["onset"] = None
                record["wake"] = None
            if record.get("onset") is not None and record.get("wake") is not None:
                record["midpoint"] = (record["onset"] + record["wake"]) / 2


def bounded(value, channel, rejected):
    if value is None:
        return None
    low, high = BOUNDS[channel]
    if low <= value <= high:
        return value
    rejected[channel] += 1
    return None


def windows(people, length):
    """Each person cut into consecutive full windows of `length` evening dates; each window becomes one person."""
    out = {}
    for person in people.values():
        dates = sorted(person["nights"])
        if not dates:
            continue
        first = dates[0]
        total = (dates[-1] - first).days + 1
        for k in range(total // length):
            start = first + k * length * DAY
            window = new_person(f"{person['id']}#{k}", person["sex"], person["group"])
            for i in range(length):
                record = person["nights"].get(start + i * DAY)
                if record is not None:
                    window["nights"][start + i * DAY] = record
            out[window["id"]] = window
    return out


def split_at_gaps(people, gap):
    """Each person split into participation segments at runs of `gap` or more missing nights (0 = no split).

    LifeSnaps ran in two rounds (May to August and October to January 2021-22); a person in both has a break of two months
    that is the study's design, not wear behaviour. Splitting at 30 nights removes it (and any genuine gap that long, which is
    longer than the lab's longest designed gap of 25 nights anyway).
    """
    if not gap:
        return people
    out = {}
    for person in people.values():
        recorded = sorted(d for d, r in person["nights"].items() if r.get("recorded"))
        if not recorded:
            continue
        segments = [[recorded[0]]]
        for previous, current in zip(recorded, recorded[1:]):
            if (current - previous).days - 1 >= gap:
                segments.append([current])
            else:
                segments[-1].append(current)
        for k, segment in enumerate(segments):
            piece = new_person(f"{person['id']}~{k}", person["sex"], person["group"])
            piece["source"] = person.get("source", person["id"])
            first, last = segment[0], segment[-1]
            piece["nights"] = {d: r for d, r in person["nights"].items() if first <= d <= last}
            out[piece["id"]] = piece
    return out


def person_statistics(person):
    recorded_dates = sorted(d for d, r in person["nights"].items() if r.get("recorded"))
    if not recorded_dates:
        return None
    first, last = recorded_dates[0], recorded_dates[-1]
    span = (last - first).days + 1
    sequence = [person["nights"].get(first + i * DAY) or {} for i in range(span)]
    recorded = [bool(r.get("recorded")) for r in sequence]
    result = {"span": span, "recorded": sum(recorded), "coverage": sum(recorded) / span, "sex": person["sex"],
              "group": person["group"]}
    runs = []
    length = 0
    for flag in recorded:
        if flag:
            if length:
                runs.append(length)
            length = 0
        else:
            length += 1
    result["runs"] = runs
    after_missing = [b for a, b in zip(recorded, recorded[1:]) if not a]
    after_recorded = [b for a, b in zip(recorded, recorded[1:]) if a]
    nights = [r for r in sequence if r.get("recorded")]
    result["share_short_nights"] = sum(1 for r in nights if r.get("tst") is not None and r["tst"] < 180) / len(nights)
    result["share_onset_outside_night"] = sum(1 for r in nights if r.get("onset_outside_night")) / len(nights)
    long_enough = [r.get("tst") if r.get("recorded") and (r.get("tst") or 0) >= 180 else None for r in sequence]
    result["tst_3h_or_more"] = series_statistics(long_enough)
    result["pairs_after_missing"] = len(after_missing)
    result["missing_after_missing"] = sum(1 for b in after_missing if not b)
    result["pairs_after_recorded"] = len(after_recorded)
    result["missing_after_recorded"] = sum(1 for b in after_recorded if not b)
    result["p_miss_after_miss"] = (sum(1 for b in after_missing if not b) / len(after_missing)) if after_missing else None
    result["p_miss_after_recorded"] = (sum(1 for b in after_recorded if not b) / len(after_recorded)) if after_recorded else None
    head = recorded[:30]
    tail = recorded[-30:]
    result["coverage_first30"] = sum(head) / len(head)
    result["coverage_last30"] = sum(tail) / len(tail)
    for channel in CHANNELS:
        values = [r.get(channel) if r.get("recorded") else None for r in sequence]
        result[channel] = series_statistics(values)
        result[channel + "_coverage"] = sum(1 for v in values if v is not None) / span
    weekday_effects = {}
    for channel in ["midpoint", "onset", "tst", "rhr_sleep", "rhr_day", "ln_rmssd"]:
        weekend = []
        weekday = []
        for i, r in enumerate(sequence):
            value = r.get(channel) if r.get("recorded") else None
            if value is None:
                continue
            (weekend if (first + i * DAY).weekday() in (4, 5) else weekday).append(value)
        if len(weekend) >= 4 and len(weekday) >= 10:
            weekday_effects[channel] = statistics.fmean(weekend) - statistics.fmean(weekday)
    result["weekend_minus_weekday"] = weekday_effects
    return result


def analyse(people, label):
    """Per-person statistics for every person whose span and recorded nights pass the inclusion rule, and their summary."""
    rows = []
    for person in people.values():
        stats = person_statistics(person)
        if stats and stats["span"] >= MIN_SPAN and stats["recorded"] >= MIN_RECORDED:
            rows.append(stats)
    return summarise(rows, label)


def summarise(rows, label):
    out = {"label": label, "people": len(rows)}
    if not rows:
        return out
    out["span"] = summary([r["span"] for r in rows])
    out["coverage"] = summary([r["coverage"] for r in rows])
    out["coverage_first30"] = summary([r["coverage_first30"] for r in rows])
    out["coverage_last30"] = summary([r["coverage_last30"] for r in rows])
    out["p_miss_after_miss"] = summary([r["p_miss_after_miss"] for r in rows])
    out["p_miss_after_recorded"] = summary([r["p_miss_after_recorded"] for r in rows])
    out["share_coverage_below_80"] = sum(1 for r in rows if r["coverage"] < 0.8) / len(rows)
    pairs = sum(r["pairs_after_missing"] for r in rows)
    out["p_miss_after_miss_pooled"] = sum(r["missing_after_missing"] for r in rows) / pairs if pairs else None
    pairs = sum(r["pairs_after_recorded"] for r in rows)
    out["p_miss_after_recorded_pooled"] = sum(r["missing_after_recorded"] for r in rows) / pairs if pairs else None
    out["share_short_nights"] = summary([r["share_short_nights"] for r in rows])
    out["share_onset_outside_night"] = summary([r["share_onset_outside_night"] for r in rows])
    out["tst_3h_or_more_within_sd"] = summary([r["tst_3h_or_more"]["sd"] for r in rows if r["tst_3h_or_more"]])
    runs = [run for r in rows for run in r["runs"]]
    span_total = sum(r["span"] for r in rows)
    missing_total = sum(runs)
    out["missing_share_pooled"] = missing_total / span_total
    out["runs_per_100_nights"] = 100 * len(runs) / span_total
    out["run_mean"] = statistics.fmean(runs) if runs else None
    out["long_run_share"] = sum(run for run in runs if run >= 8) / missing_total if missing_total else None
    out["run_classes"] = {}
    for low, high, name in RUN_CLASSES:
        selected = [run for run in runs if low <= run <= high]
        out["run_classes"][name] = {
            "share_of_runs": len(selected) / len(runs) if runs else None,
            "share_of_missing_nights": sum(selected) / missing_total if missing_total else None,
        }
    for channel in CHANNELS:
        per_person = [r[channel] for r in rows if r[channel]]
        if not per_person:
            continue
        out[channel] = {
            "people": len(per_person),
            "within_sd": summary([p["sd"] for p in per_person]),
            "sd_successive": summary([p["sd_successive"] for p in per_person]),
            "lag1": summary([p["lag1"] for p in per_person]),
            "exceed3": summary([p["exceed3"] for p in per_person]),
            "between_person_means": summary([p["mean"] for p in per_person]),
            "coverage": summary([r[channel + "_coverage"] for r in rows]),
        }
        # Pooled robust 3-sigma exceedance share: all values beyond 3 MAD-sigmas over all values.
        exceed = sum(p["exceed3"] * p["n"] for p in per_person)
        out[channel]["exceed3_pooled"] = exceed / sum(p["n"] for p in per_person)
    out["weekend_minus_weekday"] = {}
    for channel in ["midpoint", "onset", "tst", "rhr_sleep", "rhr_day", "ln_rmssd"]:
        values = [r["weekend_minus_weekday"][channel] for r in rows if channel in r["weekend_minus_weekday"]]
        if values:
            entry = summary(values)
            entry["share_positive"] = sum(1 for v in values if v > 0) / len(values)
            out["weekend_minus_weekday"][channel] = entry
    for sex in ["female", "male"]:
        subset = [r for r in rows if r["sex"] == sex]
        if subset:
            out[f"skin_temp_within_sd_{sex}"] = summary([r["skin_temp"]["sd"] for r in subset if r["skin_temp"]])
            out[f"rhr_sleep_within_sd_{sex}"] = summary([r["rhr_sleep"]["sd"] for r in subset if r["rhr_sleep"]])
    return out


# MARK: - Loaders


def local_minutes(stamp, evening):
    """Minutes from local midnight at the start of the evening date to a naive local timestamp."""
    return (stamp - datetime.datetime.combine(evening, datetime.time())).total_seconds() / 60


def load_lifesnaps(root):
    base = os.path.join(root, "lifesnaps")
    daily = os.path.join(base, "rais_anonymized", "csv_rais_anonymized", "daily_fitbit_sema_df_unprocessed.csv")
    people = {}
    present = collections.Counter()
    rejected = collections.Counter()
    with open(daily, newline="") as handle:
        for row in csv.DictReader(handle):
            pid = row["id"]
            person = people.setdefault(pid, new_person(pid))
            if row.get("gender") in ("MALE", "FEMALE"):
                person["sex"] = row["gender"].lower()
            evening = datetime.date.fromisoformat(row["date"]) - DAY
            record = night(person, evening)
            tst = number(row.get("minutesAsleep"))
            if number(row.get("sleep_duration")) and tst and tst > 0:
                record["recorded"] = True
                record["tst"] = tst
            for channel, column in [("rhr_sleep", "nremhr"), ("resp", "full_sleep_breathing_rate"),
                                    ("skin_temp", "nightly_temperature"), ("rhr_day", "resting_hr"), ("rmssd", "rmssd")]:
                value = number(row.get(column))
                if value is not None:
                    present[channel] += 1
                record[channel] = bounded(value, channel, rejected)
            rmssd = record.pop("rmssd")
            record["ln_rmssd"] = math.log(rmssd) if rmssd else None
    diagnostics = {"sleep_logs": 0, "main_sleep_matches_daily_minutes": None,
                   "rejected_share": {c: rejected[c] / present[c] for c in BOUNDS if present[c]}}
    sessions = os.path.join(base, "sleep_sessions.csv")
    if os.path.exists(sessions):
        by_night = collections.defaultdict(list)
        with open(sessions, newline="") as handle:
            for row in csv.DictReader(handle):
                diagnostics["sleep_logs"] += 1
                by_night[(row["id"], row["dateOfSleep"])].append(row)
        matches = 0
        compared = 0
        for (pid, date_of_sleep), logs in by_night.items():
            main = [log for log in logs if str(log.get("mainSleep", "")).lower() == "true"]
            chosen = main[0] if main else max(logs, key=lambda log: number(log.get("duration")) or 0)
            evening = datetime.date.fromisoformat(date_of_sleep) - DAY
            person = people.setdefault(pid, new_person(pid))
            record = night(person, evening)
            start = datetime.datetime.fromisoformat(chosen["startTime"][:19])
            end = datetime.datetime.fromisoformat(chosen["endTime"][:19])
            record["onset"] = local_minutes(start, evening)
            record["wake"] = local_minutes(end, evening)
            if record.get("tst") is not None:
                compared += 1
                matches += number(chosen.get("minutesAsleep")) == record["tst"]
            elif (number(chosen.get("minutesAsleep")) or 0) > 0:
                # A main sleep the daily file lacks still makes the night recorded.
                record["recorded"] = True
                record["tst"] = number(chosen.get("minutesAsleep"))
                diagnostics["nights_only_in_sleep_logs"] = diagnostics.get("nights_only_in_sleep_logs", 0) + 1
        diagnostics["main_sleep_matches_daily_minutes"] = matches / compared if compared else None
    add_midpoints(people)
    hourly = os.path.join(base, "rais_anonymized", "csv_rais_anonymized", "hourly_fitbit_sema_df_unprocessed.csv")
    worn = None
    if os.path.exists(hourly):
        worn = collections.defaultdict(set)
        with open(hourly, newline="") as handle:
            for row in csv.DictReader(handle):
                hour = number(row.get("hour"))
                if hour is not None and number(row.get("bpm")) is not None:
                    worn[(row["id"], row["date"])].add(int(hour))
    return people, diagnostics, worn


def lifesnaps_wear(people, worn):
    """Hourly heart-rate presence inside each person's span: hours worn per day, and the night hours 00-06."""
    per_person_hours = []
    per_person_full_days = []
    per_person_night = []
    for person in people.values():
        stats = person_statistics(person)
        if not stats or stats["span"] < MIN_SPAN or stats["recorded"] < MIN_RECORDED:
            continue
        recorded = sorted(d for d, r in person["nights"].items() if r.get("recorded"))
        first, last = recorded[0], recorded[-1]
        hours = []
        night_hours = []
        for i in range((last - first).days + 1):
            evening = first + i * DAY
            wake_day = (evening + DAY).isoformat()
            source = person.get("source", person["id"])
            hours.append(len(worn.get((source, evening.isoformat()), set())))
            night_hours.append(len({h for h in worn.get((source, wake_day), set()) if h < 6}) / 6)
        per_person_hours.append(statistics.median(hours))
        per_person_full_days.append(sum(1 for h in hours if h >= 20) / len(hours))
        per_person_night.append(statistics.fmean(night_hours))
    return {
        "median_hours_worn_per_day": summary(per_person_hours),
        "share_days_20h_or_more": summary(per_person_full_days),
        "night_hours_00_06_worn": summary(per_person_night),
    }


def load_synthetic(path):
    whoop = {}
    apple = {}
    with open(path, newline="") as handle:
        for row in csv.DictReader(handle):
            pid = f"{row['seed']}-{row['user']}"
            sex = row["sex"]
            evening = datetime.date.fromisoformat(row["date"])
            w = whoop.setdefault(pid, new_person(pid, sex, row["cohort"]))
            a = apple.setdefault(pid, new_person(pid, sex, row["apple_device"]))
            onset = number(row["onset_min"])
            wake = number(row["wake_min"])
            day_rhr = number(row["apple_day_rhr"])
            record = night(w, evening)
            if row["whoop_recorded"] == "1":
                record.update({
                    "recorded": True, "rhr_sleep": number(row["rhr"]), "ln_rmssd": number(row["ln_rmssd"]),
                    "resp": number(row["resp"]), "skin_temp": number(row["skin_temp"]), "tst": number(row["tst_min"]),
                    "onset": onset, "wake": wake, "rhr_day": day_rhr,
                })
            record = night(a, evening)
            if row["apple_worn"] == "1":
                record.update({
                    "recorded": True, "rhr_sleep": number(row["apple_rhr"]), "ln_rmssd": number(row["apple_ln_rmssd"]),
                    "resp": number(row["apple_resp"]), "skin_temp": number(row["apple_wrist_temp"]),
                    "tst": number(row["apple_tst_min"]), "onset": onset, "wake": wake, "rhr_day": day_rhr,
                })
    add_midpoints(whoop)
    add_midpoints(apple)
    return whoop, apple


def load_bidsleep(root):
    """One night per hr.csv: evening date and clock times in US Eastern time, night-mean and 10th-percentile heart rate."""
    base = os.path.join(root, "bidsleep")
    eastern = zoneinfo.ZoneInfo("America/New_York")
    people = {}
    for directory, _, files in os.walk(base):
        if "hr.csv" not in files:
            continue
        relative = os.path.relpath(directory, base).split(os.sep)
        subject = relative[0]
        samples = []
        with open(os.path.join(directory, "hr.csv"), newline="") as handle:
            for row in csv.reader(handle):
                if len(row) < 2:
                    continue
                t = number(row[0])
                bpm = number(row[1])
                if t is not None and bpm is not None and 25 <= bpm <= 220:
                    samples.append((t, bpm))
        if len(samples) < 60:
            continue
        samples.sort()
        start = datetime.datetime.fromtimestamp(samples[0][0], eastern).replace(tzinfo=None)
        end = datetime.datetime.fromtimestamp(samples[-1][0], eastern).replace(tzinfo=None)
        evening = start.date() - DAY if start.hour < 12 else start.date()
        core = [bpm for t, bpm in samples if samples[0][0] + 1800 <= t <= samples[-1][0] - 1800]
        if len(core) < 60:
            continue
        person = people.setdefault(subject, new_person(subject))
        person["nights"][evening] = {
            "recorded": True, "rhr_sleep": statistics.fmean(core), "rhr_low": quantile(core, 0.10),
            "onset": local_minutes(start, evening), "wake": local_minutes(end, evening),
            "tst": (samples[-1][0] - samples[0][0]) / 60,
        }
    add_midpoints(people)
    return people


def short_record_statistics(people, channels, min_nights=3):
    """For records of a week: per-person SD (n - 1) and mean of each channel over its nights, and nights per person."""
    out = {"people": 0}
    per_channel = {c: {"sd": [], "mean": []} for c in channels}
    nights = []
    spans = []
    for person in people.values():
        recorded = sorted(d for d, r in person["nights"].items() if r.get("recorded"))
        if len(recorded) < min_nights:
            continue
        out["people"] += 1
        nights.append(len(recorded))
        spans.append((recorded[-1] - recorded[0]).days + 1)
        for channel in channels:
            values = [person["nights"][d].get(channel) for d in recorded]
            values = [v for v in values if v is not None]
            if len(values) >= min_nights:
                per_channel[channel]["sd"].append(statistics.stdev(values))
                per_channel[channel]["mean"].append(statistics.fmean(values))
    out["nights_per_person"] = summary(nights)
    out["span"] = summary(spans)
    for channel in channels:
        out[channel] = {"within_sd": summary(per_channel[channel]["sd"]),
                        "between_person_means": summary(per_channel[channel]["mean"])}
    return out


def load_sleep_accel(root):
    """Nights before the laboratory night: was the watch worn overnight on days it was worn by day?

    Times are seconds from the start of the laboratory recording (lights out, clock time unknown). Night k before the
    laboratory night is the window [-k days, -k days + 6 h); the day before it is [-k days - 14 h, -k days - 2 h). A day
    counts as worn with 10 or more heart-rate samples, a night with 24 or more (four an hour; background sampling while
    worn gives roughly 10 to 30 an hour in these files).
    """
    base = os.path.join(root, "sleep-accel", "heart_rate")
    per_subject = []
    nights_total = 0
    nights_worn = 0
    for name in sorted(os.listdir(base)):
        if not name.endswith("_heartrate.txt"):
            continue
        times = []
        with open(os.path.join(base, name), newline="") as handle:
            for row in csv.reader(handle):
                if len(row) >= 2 and number(row[0]) is not None:
                    times.append(number(row[0]))
        worn_days = 0
        worn_nights = 0
        for k in range(1, 7):
            night_start = -k * 86400
            day_samples = sum(1 for t in times if night_start - 14 * 3600 <= t < night_start - 2 * 3600)
            night_samples = sum(1 for t in times if night_start <= t < night_start + 6 * 3600)
            if day_samples >= 10:
                worn_days += 1
                if night_samples >= 24:
                    worn_nights += 1
        if worn_days:
            per_subject.append(worn_nights / worn_days)
            nights_total += worn_days
            nights_worn += worn_nights
    return {
        "subjects": len(per_subject), "nights_after_worn_days": nights_total,
        "share_worn_overnight_pooled": nights_worn / nights_total if nights_total else None,
        "share_worn_overnight_per_subject": summary(per_subject),
        "subjects_never_overnight": sum(1 for s in per_subject if s == 0),
    }


# MARK: - Output


def fmt(entry, key="median", digits=2, scale=1.0):
    if not entry or entry.get(key) is None:
        return "n/a"
    return f"{entry[key] * scale:.{digits}f}"


def iqr(entry, digits=2, scale=1.0):
    if not entry or entry.get("median") is None:
        return "n/a"
    return f"{entry['median'] * scale:.{digits}f} [{entry['p25'] * scale:.{digits}f}, {entry['p75'] * scale:.{digits}f}]"


def spread(entry, digits=2):
    if not entry or entry.get("sd") is None:
        return "n/a"
    return f"{entry['sd']:.{digits}f} (P10-P90 {entry['p10']:.{digits}f} to {entry['p90']:.{digits}f})"


def print_table(columns):
    labels = [c["label"] for c in columns]
    print("| Statistic | " + " | ".join(labels) + " |")
    print("|---|" + "---|" * len(columns))

    def row(name, render):
        print(f"| {name} | " + " | ".join(render(c) for c in columns) + " |")

    row("People (person-windows for synthetic)", lambda c: str(c.get("people", 0)))
    row("Span, nights: median [IQR]", lambda c: iqr(c.get("span"), 0))
    row("Coverage (recorded / span nights)", lambda c: iqr(c.get("coverage"), 1, 100) + " %")
    row("People with coverage below 80 %", lambda c: f"{100 * c.get('share_coverage_below_80', 0):.0f} %")
    row("Coverage, first 30 nights of span", lambda c: iqr(c.get("coverage_first30"), 1, 100) + " %")
    row("Coverage, last 30 nights of span", lambda c: iqr(c.get("coverage_last30"), 1, 100) + " %")
    row("Missing nights, pooled share", lambda c: f"{100 * c.get('missing_share_pooled', 0):.1f} %")
    row("Missing runs per 100 nights", lambda c: f"{c.get('runs_per_100_nights', 0):.2f}")
    row("Mean missing-run length, nights", lambda c: f"{c['run_mean']:.2f}" if c.get("run_mean") else "n/a")
    for _, _, name in RUN_CLASSES:
        row(f"Runs of {name} nights: share of runs / of missing nights", lambda c, n=name: (
            f"{100 * c['run_classes'][n]['share_of_runs']:.0f} % / {100 * c['run_classes'][n]['share_of_missing_nights']:.0f} %"
            if c.get("run_classes") and c["run_classes"][n]["share_of_runs"] is not None else "n/a"))
    row("Recorded nights shorter than 3 h, per person", lambda c: iqr(c.get("share_short_nights"), 1, 100) + " %")
    row("Main sleeps starting outside 18:00-06:00, per person", lambda c: iqr(c.get("share_onset_outside_night"), 1, 100) + " %")
    row("Sleep duration within-person SD, nights of 3 h or more (min)", lambda c: iqr(c.get("tst_3h_or_more_within_sd"), 1))
    row("P(missing | previous night missing), pooled", lambda c: fmt(c, "p_miss_after_miss_pooled", 3))
    row("P(missing | previous night recorded), pooled", lambda c: fmt(c, "p_miss_after_recorded_pooled", 3))
    row("P(missing | previous night missing)", lambda c: iqr(c.get("p_miss_after_miss"), 2))
    row("P(missing | previous night recorded)", lambda c: iqr(c.get("p_miss_after_recorded"), 3))
    units = {"rhr_sleep": "bpm", "rhr_day": "bpm", "ln_rmssd": "ln ms", "resp": "rpm", "skin_temp": "deg C", "tst": "min",
             "onset": "min", "midpoint": "min"}
    names = {"rhr_sleep": "Sleep heart rate", "rhr_day": "Daily resting heart rate", "ln_rmssd": "ln RMSSD",
             "resp": "Respiratory rate", "skin_temp": "Skin temperature", "tst": "Sleep duration", "onset": "Sleep onset",
             "midpoint": "Sleep midpoint"}
    for channel in CHANNELS:
        label = f"{names[channel]} ({units[channel]})"
        digits = 3 if channel in ("ln_rmssd", "skin_temp") else 2
        if channel in ("tst", "onset", "midpoint"):
            digits = 1
        row(f"{label}: people with values", lambda c, ch=channel: str(c[ch]["people"]) if c.get(ch) else "n/a")
        row(f"{label}: nights with a value / span", lambda c, ch=channel: iqr(c[ch]["coverage"], 1, 100) + " %" if c.get(ch) else "n/a")
        row(f"{label}: within-person SD", lambda c, ch=channel, d=digits: iqr(c[ch]["within_sd"], d) if c.get(ch) else "n/a")
        row(f"{label}: SD from successive differences", lambda c, ch=channel, d=digits: iqr(c[ch]["sd_successive"], d) if c.get(ch) else "n/a")
        row(f"{label}: lag-1 autocorrelation", lambda c, ch=channel: iqr(c[ch]["lag1"], 2) if c.get(ch) else "n/a")
        row(f"{label}: nights beyond 3 robust SD (pooled)", lambda c, ch=channel: f"{100 * c[ch]['exceed3_pooled']:.2f} %" if c.get(ch) else "n/a")
        row(f"{label}: between-person SD of means", lambda c, ch=channel, d=digits: spread(c[ch]["between_person_means"], d) if c.get(ch) else "n/a")
    for channel, unit in [("midpoint", "min"), ("onset", "min"), ("tst", "min"), ("rhr_sleep", "bpm"), ("rhr_day", "bpm"),
                          ("ln_rmssd", "ln ms")]:
        digits = 1 if unit == "min" else (3 if unit == "ln ms" else 2)
        row(f"Weekend minus weekday nights: {names[channel]} ({unit}), median [IQR]; share > 0", lambda c, ch=channel, d=digits: (
            iqr(c["weekend_minus_weekday"][ch], d) + f"; {100 * c['weekend_minus_weekday'][ch]['share_positive']:.0f} %"
            if c.get("weekend_minus_weekday", {}).get(ch) else "n/a"))
    for sex in ["female", "male"]:
        row(f"Skin temperature within-person SD, {sex}", lambda c, s=sex: iqr(c.get(f"skin_temp_within_sd_{s}"), 3))
        row(f"Sleep heart rate within-person SD, {sex}", lambda c, s=sex: iqr(c.get(f"rhr_sleep_within_sd_{s}"), 2))


HEADLINES = [
    ("Sleep heart rate, within-person SD (bpm)", ("rhr_sleep", "within_sd"), 2),
    ("Sleep heart rate, lag-1 autocorrelation", ("rhr_sleep", "lag1"), 2),
    ("ln RMSSD, within-person SD", ("ln_rmssd", "within_sd"), 3),
    ("ln RMSSD, lag-1 autocorrelation", ("ln_rmssd", "lag1"), 2),
    ("ln RMSSD, share of nights beyond 3 robust SD, pooled", ("ln_rmssd", "exceed3_pooled"), 4),
    ("Respiratory rate, within-person SD (rpm)", ("resp", "within_sd"), 2),
    ("Skin temperature, within-person SD (deg C)", ("skin_temp", "within_sd"), 3),
    ("Skin temperature, lag-1 autocorrelation", ("skin_temp", "lag1"), 2),
    ("Sleep duration, within-person SD (min)", ("tst", "within_sd"), 1),
    ("Sleep onset, within-person SD (min)", ("onset", "within_sd"), 1),
    ("Sleep midpoint, within-person SD (min)", ("midpoint", "within_sd"), 1),
    ("Coverage (share of span nights recorded)", ("coverage",), 3),
    ("P(missing | previous night missing), pooled over people", ("p_miss_after_miss_pooled",), 2),
    ("Missing nights in runs of 8 or more, pooled", ("long_run_share",), 2),
    ("Weekend - weekday sleep midpoint (min)", ("weekend_minus_weekday", "midpoint"), 1),
    ("Weekend - weekday sleep duration (min)", ("weekend_minus_weekday", "tst"), 1),
    ("Weekend - weekday sleep heart rate (bpm)", ("weekend_minus_weekday", "rhr_sleep"), 2),
    ("Weekend - weekday ln RMSSD", ("weekend_minus_weekday", "ln_rmssd"), 3),
]


def dig(result, path):
    entry = result
    for key in path:
        entry = entry.get(key) if isinstance(entry, dict) else None
        if entry is None:
            return None
    return entry


def print_headlines(real, synthetic):
    """Medians across people with bootstrap 95 % intervals, real against each synthetic column."""
    print("| Statistic (median across people [95 % CI]) | " + " | ".join(c["label"] for c in [real] + synthetic) + " |")
    print("|---|" + "---|" * (1 + len(synthetic)))
    for name, path, digits in HEADLINES:
        cells = []
        for column in [real] + synthetic:
            entry = dig(column, path)
            if isinstance(entry, float):
                cells.append(f"{entry:.{digits}f}")
                continue
            if not entry or entry.get("median") is None:
                cells.append("n/a")
                continue
            ci = entry.get("median_ci95")
            text = f"{entry['median']:.{digits}f}"
            if ci:
                text += f" [{ci[0]:.{digits}f}, {ci[1]:.{digits}f}]"
            cells.append(text)
        print(f"| {name} | " + " | ".join(cells) + " |")


def median_span(result):
    return int(round(result["span"]["median"])) if result.get("span") else 60


def main():
    parser = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    parser.add_argument("--synthetic", required=True, help="CSV from dump-synthetic.sh")
    parser.add_argument("--lifesnaps", help="fetch.py --out directory holding lifesnaps/")
    parser.add_argument("--bidsleep", help="fetch.py --out directory holding bidsleep/")
    parser.add_argument("--sleep-accel", help="fetch.py --out directory holding sleep-accel/")
    parser.add_argument("--window", type=int, help="synthetic window length in nights (default: the median real span)")
    parser.add_argument("--split-gap", type=int, default=30,
                        help="split real records at missing runs this long (study breaks; 0 = never; default 30)")
    parser.add_argument("--json", help="write every summary number to this file")
    args = parser.parse_args()

    whoop, apple = load_synthetic(args.synthetic)
    report = {"synthetic_users": len(whoop)}
    window = args.window
    columns = []
    if args.lifesnaps:
        people, diagnostics, worn = load_lifesnaps(args.lifesnaps)
        report["lifesnaps_unsplit"] = analyse(people, "LifeSnaps (Fitbit Sense), records not split")
        people = split_at_gaps(people, args.split_gap)
        report["split_gap_nights"] = args.split_gap
        real = analyse(people, "LifeSnaps (Fitbit Sense)")
        report["lifesnaps"] = real
        report["lifesnaps_diagnostics"] = diagnostics
        report["lifesnaps_wear"] = lifesnaps_wear(people, worn) if worn is not None else None
        window = window or median_span(real)
        columns.append(real)
    window = window or 64
    report["window_nights"] = window
    # The same segment rule on the synthetic side (it almost never applies: the lab's longest designed gap is 25 nights).
    whoop_result = analyse(split_at_gaps(windows(whoop, window), args.split_gap), f"Synthetic, WHOOP path ({window}-night windows)")
    apple_result = analyse(split_at_gaps(windows(apple, window), args.split_gap), f"Synthetic, Apple path ({window}-night windows)")
    report["synthetic_whoop"] = whoop_result
    report["synthetic_apple"] = apple_result
    columns += [whoop_result, apple_result]
    # The synthetic users over their whole two to three years (no windows): run lengths and between-person spread of means.
    report["synthetic_whoop_full"] = analyse(whoop, "Synthetic, WHOOP path (whole record)")
    report["synthetic_apple_full"] = analyse(apple, "Synthetic, Apple path (whole record)")

    print(f"# Replay realism statistics (TS-6)\n\nSynthetic users: {len(whoop)}; window: {window} nights.\n")
    if args.lifesnaps:
        print_headlines(columns[0], [whoop_result, apple_result])
        print()
    print_table(columns)
    print()
    print_table([report["synthetic_whoop_full"], report["synthetic_apple_full"]])
    if args.lifesnaps:
        print("\nLifeSnaps diagnostics:", json.dumps(report["lifesnaps_diagnostics"]))
        print("LifeSnaps wear (hourly heart-rate presence, per person):")
        for key, value in (report["lifesnaps_wear"] or {}).items():
            print(f"  {key}: {iqr(value, 2)}")
    if args.bidsleep:
        bidsleep = load_bidsleep(args.bidsleep)
        short = short_record_statistics(bidsleep, ["rhr_sleep", "rhr_low", "midpoint", "onset", "tst"])
        report["bidsleep"] = short
        synthetic_week = short_record_statistics(windows(apple, 7), ["rhr_sleep", "midpoint", "onset", "tst"])
        report["synthetic_apple_week"] = synthetic_week
        print("\nBIDSleep (Apple Watch, up to 7 nights) against synthetic Apple 7-night windows:")
        print(f"  people: {short['people']} vs {synthetic_week['people']}; nights per person {iqr(short['nights_per_person'], 0)}"
              f" vs {iqr(synthetic_week['nights_per_person'], 0)}")
        for channel in ["rhr_sleep", "rhr_low", "midpoint", "onset", "tst"]:
            other = synthetic_week.get(channel, {}) if channel != "rhr_low" else synthetic_week.get("rhr_sleep", {})
            print(f"  {channel}: within-person SD {iqr(short[channel]['within_sd'], 2)} vs {iqr(other.get('within_sd'), 2)};"
                  f" between-person SD of means {spread(short[channel]['between_person_means'], 2)}"
                  f" vs {spread(other.get('between_person_means'), 2)}")
    if args.sleep_accel:
        accel = load_sleep_accel(args.sleep_accel)
        report["sleep_accel"] = accel
        print("\nsleep-accel (Apple Watch, the week before a laboratory night):", json.dumps(accel))
    if args.json:
        with open(args.json, "w") as handle:
            json.dump(report, handle, indent=1, default=str)


if __name__ == "__main__":
    main()
