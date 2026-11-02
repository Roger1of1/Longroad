import Foundation
import ModelEngine

/// RD-2's section (`LevelShiftEvaluation`; `--level-shift`): the shadow changepoint detector beside production on unlabelled steps
/// injected into synthetic people's readings. Numbered 41 by merge order; the markers follow the recommendation ID
/// (`replay-results-rd2`).
extension ReplayReport {

    public static func levelShiftMarkdown(_ set: LevelShiftEvaluation.SeedSet, command: String) -> String {
        let panels = LevelShiftEvaluation.panels(in: set.configuration).filter { set.panels[$0] != nil }
        var out = levelShiftRunInfo(set, command: command, panels: panels)
        out += "### LS1. False alarms: the detector on the null runs\n\n"
        for panel in panels {
            out += levelShiftNullTable(set.panels[panel] ?? LevelShiftTally(), panel: panel)
        }
        out += "### LS2. Injected steps: the detector against production's long-term layer\n\n"
        for panel in panels {
            out += levelShiftDetectionTable(set.panels[panel] ?? LevelShiftTally(), panel: panel)
        }
        out += "### LS3. Production during the transition: the slope's tier and the acute layer in the "
            + "\(LevelShiftInjection.transitionNights) nights after the start\n\n"
        for panel in panels {
            out += levelShiftTransitionTable(set.panels[panel] ?? LevelShiftTally(), panel: panel)
        }
        out += levelShiftNotes()
        return Section.rd2LevelShift.prefixingHeadings(out)
    }

    static func levelShiftRunInfo(
        _ set: LevelShiftEvaluation.SeedSet, command: String, panels: [ComparatorGrid.Panel]
    ) -> String {
        let configuration = set.configuration
        let settings = LevelShiftShadow.Settings.declared
        var out = "### A. Run information\n\n"
        out += "- Engine `ModelEngine` \(ModelEngine.version); detector `\(LevelShiftShadow.method)`; command `\(command)`\n"
        let seeds: String = configuration.populationSeeds.map(String.init).joined(separator: ", ")
        let users: Int = configuration.populationSeeds.count * configuration.usersPerSeed
        let nights = "\(configuration.dayRange.lowerBound)–\(configuration.dayRange.upperBound)"
        out += "- Seeds \(seeds): \(users) users, \(fixed(set.personYears, 1)) person-years; \(nights) nights per user; "
        out += "AR(1) calibration \(configuration.calibrationSimulations) paths; population `\(configuration.population)`\n"
        out += "- Panels: " + panels.map(\.title).joined(separator: "; ") + " (the same people)\n"
        out += "- Detector settings (design note `docs/plans/2026-11-02-rd2-changepoint-shadow.md`, declared before any run): hazard 1/"
            + fixed(settings.expectedSegmentNights, 0) + ", at most \(settings.maximumHypotheses) hypotheses, warm-up "
            + "\(settings.warmUpNights) clean nights, κ₀ " + fixed(settings.priorKappa, 1) + ", α₀ " + fixed(settings.priorAlpha, 0)
            + "; alarm when P(a change \(settings.minimumChangeAge)–\(settings.maximumChangeAge) nights ago) ≥ "
            + fixed(settings.probabilityThreshold, 2) + ", |Δ| ≥ " + fixed(settings.minimumShiftInSDs, 1)
            + " σ of the \(settings.referenceWindowRows) rows before the change, held on \(settings.holdNights) clean nights\n"
        out += "- Steps: from life-plan night \(LevelShiftInjection.nominalStartNight) + (\(LevelShiftInjection.startStride) × user index "
            + "mod \(LevelShiftInjection.startSpread)), added to every reading from then on; detection within "
            + "\(LevelShiftInjection.horizonNights) nights, the transition read over \(LevelShiftInjection.transitionNights)\n\n"
        return out
    }

    static func levelShiftGroupTitle(_ group: LevelShiftTally.Group) -> String {
        switch group {
        case .all: "Everyone"
        case .record(let status):
            switch status {
            case .male: "Men"
            case .femaleTracked: "Women recording their cycle"
            case .femaleUntracked: "Women not recording it"
            case .femaleHormonal: "Women on hormonal contraception"
            }
        case .device(let device): acuteGapDeviceTitle(device)
        }
    }

    static func levelShiftSeriesTitle(_ series: LevelShiftShadow.Series) -> String {
        switch series {
        case .sleepingRHR: "Sleeping RHR"
        case .nightlyHRV: "Nightly HRV (ln RMSSD or ln SDNN)"
        }
    }

    static func levelShiftStratumTitle(_ stratum: LevelShiftTally.Stratum) -> String {
        switch stratum {
        case .all: "everyone"
        case .rmssd: "Series 12 (ln RMSSD)"
        case .sdnnOnly: "SDNN-only watches"
        }
    }

    static func levelShiftNullTable(_ tally: LevelShiftTally, panel: ComparatorGrid.Panel) -> String {
        var out = "**\(panel.title).** Alarms per person-year of running nights (after the warm-up), people with at least one, the "
            + "median |Δ| / σ of the alarms, and two look-alikes: the share of the alarms' new-segment nights (ĉ to the alarm) with "
            + "drinking in the life plan or a TRAINING label, against their share of all running nights.\n\n"
        out += "| Series | People | Running person-years | Alarms | Per person-year | People with ≥ 1 | Median abs(Δ)/σ | "
            + "Drinking: alarm segments / all | TRAINING: alarm segments / all |\n"
        out += "|---|---|---|---|---|---|---|---|---|\n"
        for series in LevelShiftShadow.Series.allCases {
            let groups = tally.null[series] ?? [:]
            for group in groups.keys.sorted() {
                guard let rate = groups[group] else { continue }
                let label = group == .all ? levelShiftSeriesTitle(series) : "· " + levelShiftGroupTitle(group)
                out += "| \(label) | \(rate.people) | " + fixed(Double(rate.runningNights) / 365.25, 1) + " | \(rate.alarms) | "
                    + fixed(rate.perPersonYear, 2) + " | " + acuteGapCount(rate.peopleWithAlarm, of: rate.people) + " | "
                    + fixed(quantile(rate.shiftsInSDs.sorted(), 0.5), 2) + " | "
                    + percent(share(rate.alarmSegmentDrinkingNights, of: rate.alarmSegmentNights)) + " / "
                    + percent(share(rate.drinkingNights, of: rate.runningNights)) + " | "
                    + percent(share(rate.alarmSegmentTrainingNights, of: rate.alarmSegmentNights)) + " / "
                    + percent(share(rate.trainingNights, of: rate.runningNights)) + " |\n"
            }
        }
        return out + "\n"
    }

    static func levelShiftNights(_ values: [Int]) -> String {
        acuteGapMedian(values.map(Double.init), 0)
    }

    static func levelShiftDetectionTable(_ tally: LevelShiftTally, panel: ComparatorGrid.Panel) -> String {
        var out = "**\(panel.title).** Detected: a same-signed alarm on the step's series within \(LevelShiftInjection.horizonNights) "
            + "nights; chance: the same rule on the person's null run. Delays and ĉ's error in nights, median [quartiles]. The long-term "
            + "layer: a same-signed 8-week finding on the step's key (sleeping RHR, ln RMSSD) in the same window.\n\n"
        out += "| Step | People | Detector: detected | Chance | Delay | ĉ − start | Long-term layer: caught | Chance | Delay | "
            + "Both / detector first / long-term first | Detector only | Long-term only |\n"
        out += "|---|---|---|---|---|---|---|---|---|---|---|---|\n"
        for injection in LevelShiftInjection.allCases {
            let strata = tally.responses[injection] ?? [:]
            for stratum in strata.keys.sorted() {
                guard let r = strata[stratum] else { continue }
                let label = injection.title + (stratum == .all ? "" : " · " + levelShiftStratumTitle(stratum))
                out += "| \(label) | \(r.people) | " + acuteGapCount(r.detected, of: r.people) + " | "
                    + acuteGapCount(r.chance, of: r.people) + " | " + levelShiftNights(r.delays) + " | "
                    + levelShiftNights(r.startErrors) + " | " + acuteGapCount(r.longTermCaught, of: r.people) + " | "
                    + acuteGapCount(r.longTermChance, of: r.people) + " | " + levelShiftNights(r.longTermDelays) + " | "
                    + "\(r.bothCaught) / \(r.detectorEarlier) / \(r.longTermEarlier) | \(r.detectorOnly) | \(r.longTermOnly) |\n"
            }
        }
        return out + "\n"
    }

    static func levelShiftTransitionTable(_ tally: LevelShiftTally, panel: ComparatorGrid.Panel) -> String {
        var out = "**\(panel.title).** Tier: nights whose sustained band position differs from the null run's (per person), the share "
            + "of them on the step's side (below for a fall, above for a rise), and the people with any. Acute layer: red, yellow and "
            + "gate-withheld nights per 100 people, the shifted run against the null run.\n\n"
        out += "| Step | People | Tier nights changed per person | On the step's side | People with a change | Red (shifted / null) | "
            + "Yellow (shifted / null) | Withheld (shifted / null) |\n"
        out += "|---|---|---|---|---|---|---|---|\n"
        for injection in LevelShiftInjection.allCases {
            let strata = tally.responses[injection] ?? [:]
            for stratum in strata.keys.sorted() {
                guard let r = strata[stratum] else { continue }
                let label = injection.title + (stratum == .all ? "" : " · " + levelShiftStratumTitle(stratum))
                let perPerson = r.people > 0 ? Double(r.tierNightsChanged) / Double(r.people) : nil
                func per100(_ count: Int) -> String {
                    fixed(r.people > 0 ? 100 * Double(count) / Double(r.people) : nil, 1)
                }
                out += "| \(label) | \(r.people) | " + fixed(perPerson, 1) + " | "
                    + percent(share(r.tierNightsTowardStep, of: r.tierNightsChanged)) + " | "
                    + acuteGapCount(r.peopleWithTierChange, of: r.people) + " | "
                    + per100(r.injectedRedNights) + " / " + per100(r.nullRedNights) + " | "
                    + per100(r.injectedYellowNights) + " / " + per100(r.nullYellowNights) + " | "
                    + per100(r.injectedWithheldNights) + " / " + per100(r.nullWithheldNights) + " |\n"
            }
        }
        return out + "\n"
    }

    static func levelShiftNotes() -> String {
        "### N. Reading notes\n\n"
            + "- Lab only: no engine output, existing section, scenario, data variant or random stream changes. Each shifted run is the "
            + "production engine on the person's null-run rows with the step added to the readings (`ReadingShift`); the null runs are "
            + "bitwise the lab's `.null` and `.appleNull`.\n"
            + "- The detector restarts at labelled resets (a hardware change, a construct switch, more than 60 rows without data) and "
            + "skips the nights the lagged baseline skips and LUTEAL nights; it reads each night's labels as the engine had them.\n"
            + "- On an SDNN-only Apple Watch ln SDNN reaches only the slope's band, so the long-term layer cannot report an HRV step "
            + "there by construction.\n"
            + "- An alarm needs a new segment at least \(EngineParameters.LevelShift.minimumChangeAge) nights old plus "
            + "\(EngineParameters.LevelShift.holdNights) held nights; an alarm sooner than that after the start places ĉ before the "
            + "start (the ĉ − start column). Chance columns are the same rule on the null run at the same start night.\n"
            + "- Nothing is selected or adopted (design note, last section): a promotion is lane (c), with Roger's decision and a "
            + "preregistration on fresh seeds.\n"
    }
}
