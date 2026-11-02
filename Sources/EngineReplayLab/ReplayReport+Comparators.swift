import Foundation
import ModelEngine

/// AC-1's section (preregistration `docs/plans/2026-11-02-ac1-external-comparators-preregistration.md`): Longroad's production acute
/// rule beside a NightSignal-style arm and a Snyder-style CuSum arm, detection against alert rate, on the same paired populations.
/// The section number follows the merge order; the markers follow the recommendation ID (`replay-results-ac1`).
extension ReplayReport {

    /// `--comparators`: run information, the matched budgets, every cell per panel and seed set, the look-alikes, and notes.
    public static func comparatorsMarkdown(_ result: ComparatorGrid.Result, command: String) -> String {
        var out = comparatorRunInfo(result, command: command)
        out += "### AC1. Matched alert budgets: each family's best detection at or under Longroad's red-event rate (tuning seeds select, holdout seeds confirm)\n\n"
        for panel in ComparatorGrid.Panel.allCases where result.tuning.panels[panel] != nil {
            out += comparatorMatchTable(result, panel: panel)
        }
        out += "Matched cell = the highest infection detection among a family's cells with a red-event rate at or under the budget; "
            + "detection within 0.5 points is a tie (the lower rate wins), rates within 0.05 too (the cell nearer the published one wins); "
            + "an arm's row is the better of its two families. Interpolated = the family's detection linearly interpolated at the budget "
            + "between the cells just below and just above it, on each seed set with its own budget (— when the grid does not bracket it). "
            + "The holdout columns show the tuning seeds' cells unchanged. vs Longroad = the cell's detection minus Longroad's on the same "
            + "seeds and panel.\n\n"
        let sets: [(label: String, suffix: String, set: ComparatorGrid.SeedSet?)] = [
            ("tuning seeds", "", result.tuning), ("holdout seeds", "h", result.holdout),
        ]
        for (index, panel) in ComparatorGrid.Panel.allCases.enumerated() {
            for (label, suffix, set) in sets {
                guard let set, let counts = set.panels[panel] else { continue }
                out += "### AC\(index + 2)\(suffix). Detection against alert rate, every cell: \(panel.title), \(label)\n\n"
                out += comparatorCellTable(counts)
            }
        }
        out += "### AC4. Look-alikes behind the null run's red nights (tuning seeds)\n\n"
        for panel in ComparatorGrid.Panel.allCases {
            guard let counts = result.tuning.panels[panel] else { continue }
            out += comparatorLookAlikeTable(counts, panel: panel)
        }
        out += comparatorNotes(result)
        return Section.acComparators.prefixingHeadings(out)
    }

    static func comparatorRunInfo(_ result: ComparatorGrid.Result, command: String) -> String {
        let configuration = result.tuning.configuration
        func seeds(_ set: ComparatorGrid.SeedSet) -> String {
            set.configuration.populationSeeds.map(String.init).joined(separator: ", ")
        }
        func exposure(_ set: ComparatorGrid.SeedSet) -> String {
            ComparatorGrid.Panel.allCases.compactMap { panel in
                set.panels[panel].map { "\(panel.title) " + fixed(Double($0[.longroad].exposureDays) / 365.25, 1) }
            }.joined(separator: ", ")
        }
        var out = "### A. Run information\n\n"
        out += "- Engine `ModelEngine` \(ModelEngine.version); command `\(command)`\n"
        out += "- Tuning seeds \(seeds(result.tuning)): \(configuration.populationSeeds.count * configuration.usersPerSeed) users, "
            + "\(fixed(result.tuning.personYears, 1)) person-years (exposure person-years: \(exposure(result.tuning)))\n"
        if let holdout = result.holdout {
            out += "- Holdout seeds \(seeds(holdout)): \(holdout.configuration.populationSeeds.count * holdout.configuration.usersPerSeed) users, "
                + "\(fixed(holdout.personYears, 1)) person-years (exposure person-years: \(exposure(holdout)))\n"
        }
        out += "- \(configuration.dayRange.lowerBound)–\(configuration.dayRange.upperBound) nights per user; AR(1) calibration "
            + "\(configuration.calibrationSimulations) paths; population `\(configuration.population)`; the null and acute runs ("
            + ComparatorGrid.panels(in: configuration).map(\.title).joined(separator: "; ")
            + ") on the production engine, the arms computed offline on its traces\n"
        out += "- Preregistered in `docs/plans/2026-11-02-ac1-external-comparators-preregistration.md`, unchanged: the arms (section 2, "
            + "assumptions A1–A12), the 32-cell grid (section 3), the metrics (section 5) and the matching rule (section 6)\n"
        out += "- Exposure = the null run's rows on which Longroad's confirmation layer is active (the denominator of the lab's red-event rate); "
            + "an arm's red counts only on such rows, in each run. Red events merge reds within 7 rows (Longroad's push count); red days "
            + "per 30 person-days = red nights ÷ exposure × 30. Detection = an infection cluster with a red night in its window (first night "
            + "to last + 2)\n\n"
        return out
    }

    static func comparatorMatchTable(_ result: ComparatorGrid.Result, panel: ComparatorGrid.Panel) -> String {
        guard let tuning = result.tuning.panels[panel] else { return "" }
        let holdout = result.holdout?.panels[panel]
        let budget = tuning[.longroad].redEventRate ?? 0
        let holdoutBudget = holdout?[.longroad].redEventRate ?? 0
        func detection(_ tally: ComparatorTally) -> String {
            percent1(tally.detection) + " (\(tally.infections.detected)/\(tally.infections.total))"
        }
        func difference(_ tally: ComparatorTally, _ reference: ComparatorTally) -> String {
            guard let value = tally.detection, let base = reference.detection else { return "—" }
            return (value >= base ? "+" : "−") + fixed(abs(value - base) * 100, 1) + " pts"
        }
        func row(_ title: String, match: ComparatorSelection.Match?, interpolated: (Double?, Double?)) -> [String] {
            guard let match else { return [title, "—", "—", "—", "—", "—", "—", "—", "—", "—"] }
            let cell = match.arm.title + (match.withinBudget ? "" : " (budget not reached; lowest-rate cell)")
            var cells = [
                title, cell, fixed(tuning[match.arm].redEventRate), detection(tuning[match.arm]),
                difference(tuning[match.arm], tuning[.longroad]), percent1(interpolated.0),
            ]
            if let holdout {
                cells += [
                    fixed(holdout[match.arm].redEventRate), detection(holdout[match.arm]),
                    difference(holdout[match.arm], holdout[.longroad]), percent1(interpolated.1),
                ]
            } else {
                cells += ["—", "—", "—", "—"]
            }
            return cells
        }
        func interpolation(_ family: ComparatorArm.Family) -> (Double?, Double?) {
            (
                ComparatorSelection.interpolatedDetection(family, counts: tuning, budget: budget),
                holdout.flatMap { ComparatorSelection.interpolatedDetection(family, counts: $0, budget: holdoutBudget) }
            )
        }
        var rows: [[String]] = [[
            "Longroad", ComparatorArm.longroad.title, fixed(budget), detection(tuning[.longroad]), "—", "—",
            holdout.map { fixed($0[.longroad].redEventRate) } ?? "—", holdout.map { detection($0[.longroad]) } ?? "—", "—", "—",
        ]]
        let arms: [(title: String, families: [ComparatorArm.Family])] = [
            ("NightSignal-style", [.nightSignalTwoNights, .nightSignalThreeNights]),
            ("CuSum", [.cusumShortTerm, .cusumLongTerm]),
        ]
        for (title, families) in arms {
            for family in families {
                rows.append(row(family.title, match: ComparatorSelection.matched(family, counts: tuning, budget: budget), interpolated: interpolation(family)))
            }
            rows.append(row("**\(title) arm**", match: ComparatorSelection.matched(families, counts: tuning, budget: budget), interpolated: (nil, nil)))
        }
        return "\(panel.title). Budget = Longroad's red events per active person-year on the same seeds: tuning \(fixed(budget)), "
            + "holdout \(holdout == nil ? "—" : fixed(holdoutBudget)).\n\n"
            + table(
                [
                    "Row", "Cell (chosen on the tuning seeds)", "Red events / active person-year", "Infection detection", "vs Longroad",
                    "Detection at the budget, interpolated", "Holdout: red events", "Holdout: detection", "Holdout: vs Longroad",
                    "Holdout: interpolated",
                ],
                rows
            ) + "\n"
    }

    static func comparatorCellTable(_ counts: ComparatorCounts) -> String {
        let rows = ComparatorArm.catalog.map { arm -> [String] in
            let tally = counts[arm]
            let rates = tally.perUserRedEventRates.sorted()
            let delays = tally.infections.delays.map(Double.init).sorted()
            let interval = wilsonInterval(successes: tally.infections.detected, total: tally.infections.total)
            return [
                arm.title,
                fixed(tally.redEventRate),
                fixed(tally.redDaysPer30),
                "\(tally.usersWithRedEvent)/\(tally.users)",
                fixed(quantile(rates, 0.5)) + " [" + fixed(quantile(rates, 0.25)) + "–" + fixed(quantile(rates, 0.75)) + "]",
                percent1(tally.detection) + " (\(tally.infections.detected)/\(tally.infections.total); "
                    + (interval.map(percentRange) ?? "—") + ")",
                fixed(quantile(delays, 0.5), 1) + " [" + fixed(quantile(delays, 0.25), 1) + "–" + fixed(quantile(delays, 0.75), 1) + "]",
                "\(tally.infections.backgroundHits)",
                percent1(tally.vaccines.rate) + " (\(tally.vaccines.detected)/\(tally.vaccines.total))",
                percent1(tally.precision) + " (\(tally.acuteRedEventsInInfection)/\(tally.acuteRedEvents))",
                fixed(tally.meanNullClusterNights, 1) + " / " + fixed(tally.meanInfectionClusterNights, 1),
            ]
        }
        return table(
            [
                "Row", "Red events / active person-year", "Red days / 30 person-days", "Users with a red event",
                "Per-user red events / year, median [IQR]", "Infection detection (95% CI)", "Time to first red, nights, median [IQR]",
                "Background hits", "Vaccine clusters with a red", "Alert precision", "Mean red-cluster nights: null / infection",
            ],
            rows
        ) + "\n"
            + "Null run: red events, red days, users and per-user rates. Acute run: detection (Wilson interval), time to first red from the "
            + "cluster's first night, background hits (the paired null run red in the same window), vaccine clusters (6-night window, "
            + "reported only), alert precision (the acute run's red events whose first night is in an infection window) and red-cluster "
            + "lengths (runs of consecutive red nights; infection = clusters starting in an infection window). Longroad's red is the night "
            + "its confirmation fires (its detector restarts after each red): its red days count "
            + "firing nights and its clusters are mostly one night long, while an arm stays red as long as its condition holds. Red events, "
            + "merged over 7 rows, are the unit that compares across rows.\n\n"
    }

    static func comparatorLookAlikeTable(_ counts: ComparatorCounts, panel: ComparatorGrid.Panel) -> String {
        let budget = counts[.longroad].redEventRate ?? 0
        var arms: [ComparatorArm] = [.longroad] + ComparatorArm.published
        for families in [[ComparatorArm.Family.nightSignalTwoNights, .nightSignalThreeNights], [.cusumShortTerm, .cusumLongTerm]] {
            if let match = ComparatorSelection.matched(families, counts: counts, budget: budget), !arms.contains(match.arm) {
                arms.append(match.arm)
            }
        }
        let items: [(String, KeyPath<AttributionCounts, Int>)] = [
            ("Drinking (that night or the 3 before)", \.drinking),
            ("Drinking on 2 or more of those nights", \.multiNightDrinking),
            ("Hard training (days d−5…d−1)", \.heavyTraining),
            ("Luteal night", \.luteal),
            ("Travel across 2+ time zones or jet lag", \.travel),
            ("Hot night in the window", \.hotNight),
            ("None of drinking, training, luteal, travel, hot night", \.unexplained),
        ]
        let base = counts.exposureNights
        let rows = items.map { title, item -> [String] in
            [title, percent(base.share(item))] + arms.map { arm in
                let red = counts[arm].lookAlikes
                let share = red.share(item)
                let ratio = share.flatMap { value in base.share(item).flatMap { $0 > 0 ? value / $0 : nil } }
                return percent(share) + (ratio.map { " (×" + fixed($0, 1) + ")" } ?? "")
            }
        }
        let header = ["Cause", "All exposure nights"] + arms.map { $0.title + " (\(counts[$0].lookAlikes.total) red nights)" }
        return "\(panel.title):\n\n" + table(header, rows) + "\n"
            + "Causes are not exclusive (`RedAttribution`, table F's definitions); × = share among red nights ÷ share among all exposure "
            + "nights with a value (about 1: that kind of night is no likelier to be red). Arms: Longroad, the three published cells and the "
            + "two matched cells of AC1.\n\n"
    }

    static func comparatorNotes(_ result: ComparatorGrid.Result) -> String {
        var out = "### AC5. What the comparison can and cannot say\n\n"
        if let counts = result.tuning.panels[.whoop] {
            let published = counts[.nightSignal(.published)]
            out += "- NightSignal's published cell (δ 4 bpm, n 2) gives \(fixed(published.redDaysPer30)) red days per 30 person-days on the "
                + "tuning seeds' WHOOP-format null run; Alavi et al. 2022 report 12.3% red days among negative or untested participants "
                + "(about 3.7 per 30); Longroad's \(fixed(counts[.longroad].redDaysPer30)) counts the nights its confirmation fires, not an "
                + "alert state (table AC2's note).\n"
        }
        out += "- The arms read the lab's one nightly sleeping-RHR value (WHOOP's integer resting heart rate; Apple's mean of the lowest "
            + "10% of 5-minute buckets), not the papers' 00:00–07:00 average or hourly resting heart rate (A6); the CuSum is a nightly "
            + "adaptation with a 28-value null. Twelve details the available Methods do not fix are assumptions (preregistration A1–A12).\n"
        out += "- The populations and the infections are synthetic: injected clusters of 4–9 nights at +4…9 bpm peak with matching "
            + "respiratory-rate, skin-temperature and HRV changes, which Longroad's secondary gate can use and the RHR-only arms cannot. "
            + "Detection here is not a clinical sensitivity, and no number in this section is for Methods copy before A1–A12 are checked "
            + "against the full texts.\n"
        out += "- No decision follows from this section (preregistration section 6). A change to the acute layer it motivates is a lane (c) "
            + "item with its own preregistration, new seeds and Roger's decision.\n\n"
        return out
    }
}
