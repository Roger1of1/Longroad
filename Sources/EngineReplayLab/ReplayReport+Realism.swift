import AgeEngine
import Foundation
import Insights
import ModelEngine
import VitalsCore

/// Section 40 (`--realism`): the TS-6 realism variants that passed the gate, every row beside production's row from the same run
/// (preregistration `docs/plans/2026-11-02-replay-realism-generator-preregistration.md`, section 7.2's metrics (a)–(o)).
/// Readings, not decisions: nothing here changes an engine, a budget or the production generator (section 9).
extension ReplayReport {

    public static func realismMarkdown(_ results: RealismResults, command: String, section: Section) -> String {
        let isHoldout = section == .realismHoldout || section == .realismAppleHoldout
        var out = realismRunInfo(results, command: command)
        out += realismReadings(results, isHoldout: isHoldout)
        out += realismNull(results)
        out += realismResets(results)
        out += realismHealthy(results)
        out += realismSubgroups(results)
        out += realismAttribution(results)
        out += realismLabels(results)
        out += realismOffSignal(results, isHoldout: isHoldout)
        out += realismSlopeTiers(results)
        out += realismSRI(results)
        out += realismBehavior(results)
        out += realismDetection(results)
        out += realismRealWear(results)
        out += realismApple(results, isHoldout: isHoldout)
        out += realismGateStatistics(results)
        return section.prefixingHeadings(out)
    }

    // MARK: - A. Run information

    static func realismRunInfo(_ results: RealismResults, command: String) -> String {
        let configuration = results.configuration
        let seeds = configuration.populationSeeds.map(String.init).joined(separator: ", ")
        let days = results.outcomes.reduce(0) { $0 + $1.days }
        let record = RealismGateRecord.current
        let arms = results.arms.map { "\($0.id) (`\($0.data.rawValue)`: \($0.effects.map(realismEffectTitle).joined(separator: ", ")))" }
        let notRun = results.notRun.isEmpty ? "none" : results.notRun.map(\.id).joined(separator: ", ")
        return """
        ### A. Run information

        - Engines `ModelEngine` \(ModelEngine.version), `AgeEngine` \(AgeEngine.version), `Insights` \(Insights.version); command `\(command)`
        - Seeds \(seeds): \(results.outcomes.count) users, \(fixed(Double(days) / 365.25, 1)) person-years; \
        \(configuration.dayRange.lowerBound)–\(configuration.dayRange.upperBound) nights per user; AR(1) calibration \
        \(configuration.calibrationSimulations) paths; population `\(configuration.population.rawValue)`
        - Arms run (\(results.arms.flatMap(\.scenarios).count) scenarios): \(arms.joined(separator: "; "))
        - Not run (gate): \(notRun)
        - Realism levels (the gate's record): `\(record?.levels.description ?? "no record")`; V7's mechanisms \
        \((record?.combinedMechanisms ?? []).sorted().map(\.rawValue).joined(separator: ", ")); record: \(record?.reference ?? "none")
        - Preregistered in `docs/plans/2026-11-02-replay-realism-generator-preregistration.md`, unchanged. Every row is a reading \
        beside production's row of the same run; nothing is selected and no engine parameter changes (section 9).
        - Rates per active person-year of each layer (count ÷ (active days ÷ 365.25)); red events merge reds within 7 rows; \
        no-meaning pushes = red events + weeks whose digest carries a false finding.


        """
    }

    static func realismEffectTitle(_ effects: ReplayScenario.Effects) -> String {
        switch effects {
        case .none: "null"
        case .acute: "acute"
        case .slow(let magnitude): "slow \(magnitude.rawValue)"
        case .hrvDecline: "ln rMSSD −0.12 / 8 weeks"
        default: "\(effects)"
        }
    }

    static func realismKindTitle(_ kind: EffectOutcome.Kind) -> String {
        switch kind {
        case .infection: "infection clusters"
        case .vaccine: "vaccine clusters"
        case .vo2MaxDecline: "VO2 max decline over 8 weeks"
        case .stepsDecline: "steps decline"
        case .sleepIrregularity: "sleep-midpoint SD rise"
        case .restingHeartRateRise: "sleep RHR slow rise"
        case .hrvDecline: "ln rMSSD slow decline (long-term layer)"
        case .hrvFastDecline: "ln rMSSD faster decline (long-term layer)"
        case .hrvRise: "ln rMSSD rise (long-term layer)"
        }
    }

    /// The arms whose null run is on the WHOOP path / the Apple path.
    static func realismArms(_ results: RealismResults, apple: Bool? = nil) -> [RealismReplay.Arm] {
        results.arms.filter { apple == nil || $0.isApple == apple }
    }

    static func realismPushes(_ tally: NullTally) -> Double? {
        let red = NullTally.rate(tally.redEvents, perDays: tally.cusumDays) ?? 0
        let weeks = NullTally.rate(tally.findingWeeks, perDays: tally.behaviorDays) ?? 0
        return tally.days > 0 ? red + weeks : nil
    }

    static func realismInfection(_ outcomes: [EffectOutcome]) -> (hits: Int, clusters: Int, rate: Double?) {
        let infections = outcomes.filter { $0.kind == .infection }
        let hits = infections.filter(\.detected).count
        return (hits, infections.count, infections.isEmpty ? nil : Double(hits) / Double(infections.count))
    }

    // MARK: - Ω. Readings (metric (n))

    static func realismReadings(_ results: RealismResults, isHoldout: Bool) -> String {
        let redLimit = isHoldout ? 3.15 : 3.00
        let possibleLimit = isHoldout ? 13.0 : 12.0
        func within(_ value: Double?, _ limit: Double) -> String {
            guard let value else { return "—" }
            return value <= limit ? "within" : "**above**"
        }
        var rows: [[String]] = []
        for arm in results.arms {
            let outcomes = results.arm(arm.id)
            let null = outcomes.map(\.null).reduce(NullTally(), +)
            let red = NullTally.rate(null.redEvents, perDays: null.cusumDays)
            let pushes = realismPushes(null)
            let longTerm = NullTally.rate(null.longTermTotal, perDays: null.longTermDays)
            let behavior = NullTally.rate(null.behaviorTotal, perDays: null.behaviorDays)
            let infection = realismInfection(outcomes.flatMap(\.effects).filter { $0.scenario == arm.acute })
            let reference = arm.isApple ? "P-Apple" : "P"
            let referenceInfection = realismInfection(results.arm(reference).flatMap(\.effects).filter {
                $0.scenario == ReplayScenario(effects: .acute, data: arm.isApple ? .appleWatch : .production)
            })
            let delta = infection.rate.flatMap { r in referenceInfection.rate.map { 100 * (r - $0) } }
            let offSignal = outcomes.map(\.offSignal).reduce(OffSignalCounts(), +)
            rows.append([
                arm.id,
                fixed(red) + " " + within(red, redLimit),
                percent1(infection.rate) + " (\(infection.hits)/\(infection.clusters))"
                    + (arm.id == reference ? "" : "; " + (delta.map { (($0 >= 0) ? "+" : "") + fixed($0, 1) } ?? "—") + " points vs \(reference)"),
                fixed(pushes) + " " + within(pushes, 6.0),
                fixed(longTerm) + " " + within(longTerm, 2.0),
                fixed(behavior) + " " + within(behavior, 4.0),
                fixed(offSignal.possiblePerYear, 1) + " " + within(offSignal.possiblePerYear, possibleLimit),
            ])
        }
        var notes = ""
        for arm in results.notRun {
            rows.append([arm.id, "not run (gate)", "", "", "", "", ""])
        }
        notes += "Budgets of 37.Ω: red events ≤ \(fixed(redLimit)) per active person-year, no-meaning pushes ≤ 6.00, long-term ≤ 2.00, "
            + "behaviour ≤ 4.00, possible ≤ \(Int(possibleLimit)) per confirmation-active person-year; infection detection against "
            + "production's row of the same path. A budget above its limit on a realism variant is a finding for Roger, not a decision "
            + "(preregistration section 9). The Apple rows' by-sex reading is table AJ.\n\n"
        return "### Ω. Readings against the 37.Ω budgets (metric (n))\n\n"
            + table(["Arm", "Red events / active PY", "Infection detection", "No-meaning pushes / PY", "Long-term / active PY",
                     "Behaviour / active PY", "Possible / active PY"], rows)
            + "\n" + notes
    }

    // MARK: - B. Null rates (metric (a))

    static func realismNull(_ results: RealismResults) -> String {
        var rows: [[String]] = []
        for arm in results.arms {
            let t = results.null(arm.id)
            let calendar = Double(t.days) / 365.25
            func active(_ days: Int) -> String {
                fixed(Double(days) / 365.25, 1) + " (" + percent(calendar > 0 ? Double(days) / 365.25 / calendar : nil) + ")"
            }
            rows.append([
                arm.id, "\(t.users)", fixed(calendar, 1), active(t.acuteRulesDays), active(t.cusumDays), active(t.longTermDays),
                active(t.behaviorDays),
                fixed(NullTally.rate(t.reds, perDays: t.cusumDays)),
                fixed(NullTally.rate(t.redEvents, perDays: t.cusumDays)),
                fixed(NullTally.rate(t.overThresholdEpisodes, perDays: t.cusumDays)),
                fixed(NullTally.rate(t.yellowClusters, perDays: t.acuteRulesDays)),
                fixed(NullTally.rate(t.longTermTotal, perDays: t.longTermDays)),
                fixed(NullTally.rate(t.behaviorTotal, perDays: t.behaviorDays)),
                fixed(NullTally.rate(t.findingWeeks, perDays: t.behaviorDays)),
                fixed(realismPushes(t)),
            ])
        }
        return "### B. Null runs: false alarms and pushes (metric (a), table 37.C's definitions)\n\n"
            + table(["Arm", "Users", "Calendar PY", "Acute rules PY", "Confirmation PY", "Long-term PY", "Behaviour PY", "Red nights",
                     "Red events", "Threshold segments", "Yellow clusters", "Long-term", "Behaviour", "False-finding weeks",
                     "No-meaning pushes / PY"], rows)
            + "\nActive person-years per layer with their share of calendar person-years in brackets. Red nights, red events and "
            + "threshold-crossing segments per confirmation-active person-year; yellow clusters per acute-rules-active person-year; "
            + "long-term and behaviour findings and false-finding weeks per their layer's active person-year.\n\n"
    }

    // MARK: - C. Resets and activation (metric (b))

    static func realismResets(_ results: RealismResults) -> String {
        var rows: [[String]] = []
        for arm in results.arms {
            let t = results.arm(arm.id).map(\.resets).reduce(RealismResetTally(), +)
            let years = Double(t.nights) / 365.25
            let acute = t.firstAcuteRulesNight.map(Double.init).sorted()
            let confirmation = t.firstConfirmationNight.map(Double.init).sorted()
            rows.append([
                arm.id,
                fixed(years > 0 ? Double(t.detectorResets) / years : nil),
                fixed(years > 0 ? Double(t.coldStarts) / years : nil, 3),
                percent(share(t.usersWithReset, of: t.users)),
                fixed(quantile(acute, 0.5), 0) + " / " + fixed(quantile(acute, 0.9), 0),
                fixed(quantile(confirmation, 0.5), 0) + " / " + fixed(quantile(confirmation, 0.9), 0),
                "\(t.neverConfirmation)",
            ])
        }
        return "### C. Resets and activation (metric (b))\n\n"
            + table(["Arm", "Detector resets / PY (gaps > 14 missing days)", "Cold-start re-entries / PY (> 60)", "Users with a reset",
                     "First night of the acute rules: median / P90", "First night of the confirmation layer: median / P90",
                     "Users never confirmation-active"], rows)
            + "\nPer calendar person-year of the null run; one reset per gap (the engine resets on every row of a gap after its "
            + "14th missing day and on the row after it: counted once), a gap past 60 days counted as a cold-start re-entry only. "
            + "The acute rules start on day 28 after the first scored night "
            + "(`Timeline.acuteRulesStartWeek`, a day count, not 28 scored nights); the confirmation layer after 56 scored nights. "
            + "Nights count from the user's first night.\n\n"
    }

    // MARK: - D. Always-healthy users (metric (c))

    static func realismHealthy(_ results: RealismResults) -> String {
        var rows: [[String]] = []
        for arm in results.arms {
            let perUser = results.arm(arm.id).map(\.null)
            let rates = perUser.compactMap { t -> Double? in t.days > 0 ? Double(t.redEvents) / (Double(t.days) / 365.25) : nil }.sorted()
            let any = perUser.filter { $0.redEvents > 0 }.count
            let total = perUser.reduce(NullTally(), +)
            rows.append([
                arm.id, "\(perUser.count)",
                fixed(total.days > 0 ? Double(total.redEvents) / (Double(total.days) / 365.25) : nil),
                percent(share(any, of: perUser.count)),
                fixed(quantile(rates, 0.5)) + " / " + fixed(quantile(rates, 0.9)) + " / " + fixed(rates.last),
            ])
        }
        return "### D. Always-healthy users (metric (c), table 37.AB's reading)\n\n"
            + table(["Arm", "Users", "Red events / user-year", "Users with ≥ 1 red event", "Per user: median / P90 / max"], rows)
            + "\nEvery null user is healthy all along; per calendar user-year.\n\n"
    }

    // MARK: - E. Subgroups (metric (d))

    static func realismSubgroups(_ results: RealismResults) -> String {
        let groups: [(String, (RealismUserOutcome) -> Bool)] = [
            ("male", { $0.cohort == .male }),
            ("female, period records", { $0.cohort == .femaleTracked }),
            ("female, no records", { $0.cohort == .femaleUntracked }),
            ("abstainers", { $0.drinkingNightsPerWeek == 0 }),
            ("drinking ≤ 1.5 nights / week", { $0.drinkingNightsPerWeek > 0 && $0.drinkingNightsPerWeek <= 1.5 }),
            ("drinking > 1.5 nights / week", { $0.drinkingNightsPerWeek > 1.5 }),
        ]
        var rows: [[String]] = []
        for (title, include) in groups {
            var row = [title]
            for arm in results.arms {
                let t = results.null(arm.id, where: include)
                row.append(fixed(NullTally.rate(t.redEvents, perDays: t.cusumDays)) + " / " + fixed(realismPushes(t)))
            }
            rows.append(row)
        }
        return "### E. Subgroups (metric (d), table 37.D's groups): red events per active PY / no-meaning pushes per PY\n\n"
            + table(["Group"] + results.arms.map(\.id), rows) + "\n"
    }

    // MARK: - F. Red attribution (metric (e))

    static func realismAttribution(_ results: RealismResults) -> String {
        let items: [(String, KeyPath<AttributionCounts, Int>)] = [
            ("drinking in the window (that night or the 3 before)", \.drinking),
            ("drinking on ≥ 2 nights of the window", \.multiNightDrinking),
            ("hard training (days d−5 … d−1)", \.heavyTraining),
            ("luteal night", \.luteal),
            ("travel across ≥ 2 time zones / jet lag", \.travel),
            ("hot night in the window", \.hotNight),
            ("holiday in the window", \.holiday),
            ("weekend or late night (that night or the one before)", \.lateOrWeekend),
            ("red with an R0 label (still over × 1.5)", \.hasContextLabel),
            ("none of the physiological look-alikes", \.unexplained),
        ]
        var rows: [[String]] = []
        for (title, item) in items {
            var row = [title]
            for arm in results.arms {
                let outcomes = results.arm(arm.id)
                let reds = outcomes.map(\.redAttributions).reduce(AttributionCounts(), +)
                let nights = outcomes.map(\.nightAttributions).reduce(AttributionCounts(), +)
                row.append(percent(reds.share(item)) + " / " + percent(nights.share(item)))
            }
            rows.append(row)
        }
        var totals = ["red nights / residual nights"]
        for arm in results.arms {
            let outcomes = results.arm(arm.id)
            totals.append("\(outcomes.map(\.redAttributions).reduce(AttributionCounts(), +).total) / "
                + "\(outcomes.map(\.nightAttributions).reduce(AttributionCounts(), +).total)")
        }
        rows.append(totals)
        return "### F. Red attribution (metric (e), table 37.F's rows): share of red nights / base rate among residual nights\n\n"
            + table(["Look-alike"] + results.arms.map(\.id), rows)
            + "\nCauses are not exclusive; the base rate is the same criterion over every residual night of the confirmation layer. "
            + "G6 changes the alcohol look-alike itself, so the drinking rows are V6's main readout.\n\n"
    }

    // MARK: - G. Labels (metric (f))

    static func realismLabels(_ results: RealismResults) -> String {
        var rows: [[String]] = []
        for arm in results.arms {
            let t = results.arm(arm.id).map(\.labels).reduce(RealismLabelTally(), +)
            rows.append([
                arm.id, "\(t.scoredNights)",
                percent(share(t.late, of: t.scoredNights)), percent(share(t.weekend, of: t.scoredNights)),
                percent(share(t.training, of: t.scoredNights)), percent(share(t.travel, of: t.scoredNights)),
                percent(share(t.anyR0, of: t.scoredNights)),
                percent(share(t.redWithR0, of: t.redNights)) + " (\(t.redNights))",
                percent(share(t.yellowWithR0, of: t.yellowNights)) + " (\(t.yellowNights))",
            ])
        }
        return "### G. Context labels on the null run (metric (f))\n\n"
            + table(["Arm", "Scored nights", "LATE", "WEEKEND", "TRAINING", "TRAVEL", "Any R0 label", "Red nights with an R0 label",
                     "Yellow nights with an R0 label"], rows)
            + "\nShares of the null run's scored nights; red and yellow nights with the number of such nights in brackets.\n\n"
    }

    // MARK: - H. Something's off (metric (g))

    static func realismOffSignal(_ results: RealismResults, isHoldout: Bool) -> String {
        var rows: [[String]] = []
        for arm in results.arms {
            let c = results.arm(arm.id).map(\.offSignal).reduce(OffSignalCounts(), +)
            let causes = OffSignalGrader.Cause.allCases.map { "\($0.rawValue) \(c.causes[$0] ?? 0)" }.joined(separator: ", ")
            rows.append([
                arm.id, fixed(c.possiblePerYear, 1), fixed(c.likelyPerYear, 2),
                c.likelyMismatchDays == 0 ? "agree" : "\(c.likelyMismatchDays) days differ",
                percent1(c.earlyHitRate), percent1(c.hitRate), causes,
            ])
        }
        return "### H. \"Something's off\" (metric (g), T21's production setting; sections 30 and 30b)\n\n"
            + table(["Arm", "Possible / confirmation-active PY", "Likely / active PY", "Likely vs red-event periods",
                     "Infection early hit", "Infection hit", "Possible days by source"], rows)
            + "\nT21's budget: possible ≤ \(isHoldout ? 13 : 12) per confirmation-active person-year; likely must agree day by day "
            + "with the red-event periods.\n\n"
    }

    // MARK: - I. Slope tier and band (metric (h))

    static func realismSlopeTiers(_ results: RealismResults) -> String {
        var rows: [[String]] = []
        for arm in results.arms {
            let outcomes = results.arm(arm.id)
            let t = outcomes.map(\.slopeTiers).reduce(SlopeTierTally(), +)
            let null = outcomes.map(\.null).reduce(NullTally(), +)
            let shares = StatusTier.allCases.map { percent(share(t.tierDays[$0] ?? 0, of: t.swcDays)) }.joined(separator: " / ")
            let care = t.careSegmentLengths.map(Double.init).sorted()
            rows.append([
                arm.id, fixed(Double(t.swcDays) / 365.25, 1), shares, percent(share(t.missingTierDays, of: t.swcDays)),
                fixed(t.swcDays > 0 ? Double(t.flips) / (Double(t.swcDays) / 365.25) : nil, 1),
                fixed(quantile(care, 0.5), 0) + " / " + fixed(quantile(care, 0.9), 0),
                percent(null.swcDays > 0 ? Double(null.kiviniemiDays) / Double(null.swcDays) : nil),
            ])
        }
        let order = StatusTier.allCases.map { "\($0)" }.joined(separator: " / ")
        return "### I. Slope tier and band on the null run (metric (h), tables 37.P and 37.Z)\n\n"
            + table(["Arm", "SWC-active PY", "Tier shares (\(order))", "No tier", "Flips / SWC-active PY", "Care segments: median / P90 days",
                     "Kiviniemi trigger days"], rows) + "\n"
    }

    // MARK: - J. SRI (metric (i))

    static func realismSRI(_ results: RealismResults) -> String {
        var rows: [[String]] = []
        for arm in realismArms(results, apple: false) {
            let tally = results.arm(arm.id).map(\.sri).reduce(SRITally(), +)
            let users = tally.users(.production)
            let flat = users.flatMap { $0 }
            let truth = flat.compactMap(\.truthWeekly).sorted()
            let observed = flat.compactMap(\.observedWeekly).sorted()
            let bias = users.map { user in (sum: user.compactMap(\.weeklyBias).reduce(0, +), count: user.compactMap(\.weeklyBias).count) }
            let smoothed = flat.compactMap(\.observedSmoothed)
            let years = users.map { user in (sum: user.compactMap(\.yearsBias).reduce(0, +), count: user.compactMap(\.yearsBias).count) }
            func quantiles(_ values: [Double]) -> String {
                fixed(DeterministicStats.mean(values), 1) + " (" + [0.1, 0.5, 0.9].map { fixed(quantile(values, $0), 1) }.joined(separator: " / ") + ")"
            }
            var irregularity: [String] = []
            for magnitude in ReplayScenario.SlowMagnitude.allCases {
                if let deltas = tally.irregularityTruthDeltasByVariant[.production]?[magnitude], !deltas.isEmpty {
                    let observedDeltas = tally.irregularityObservedDeltasByVariant[.production]?[magnitude] ?? []
                    irregularity.append("\(magnitude.rawValue) \(fixed(DeterministicStats.mean(deltas), 1)) / \(fixed(DeterministicStats.mean(observedDeltas), 1))")
                }
            }
            let bins = (0..<SRITally.weekBinTitles.count).map { bin -> String in
                let binned = users.map { user in
                    let rows = user.filter { SRITally.weekBin($0) == bin }
                    return (sum: rows.compactMap(\.weeklyBias).reduce(0, +), count: rows.compactMap(\.weeklyBias).count)
                }
                return "\(["0", "1", "2", "≥ 3"][bin]) unworn \(fixed(ratio(binned), 1))"
            }
            rows.append([
                arm.id, "\(flat.count)", percent(share(observed.count, of: flat.count)), quantiles(truth), quantiles(observed),
                fixed(ratio(bias), 1), bins.joined(separator: "; "), fixed(DeterministicStats.mean(smoothed), 1),
                fixed(ratio(years), 2), irregularity.isEmpty ? "—" : irregularity.joined(separator: "; "),
            ])
        }
        guard !rows.isEmpty else { return "" }
        return "### J. Sleep regularity (metric (i), table 37.U's production variant; AgeEngine \(AgeEngine.version))\n\n"
            + table(["Arm", "Weekly updates", "Observed evaluable", "Truth weekly SRI: mean (P10 / P50 / P90)",
                     "Observed weekly SRI: mean (P10 / P50 / P90)", "Observed − truth", "Observed − truth by unworn nights in the window",
                     "Four-week smoothed SRI (observed mean)", "Body age's SRI term: observed − truth (years)",
                     "Irregularity injection: truth / observed change"], rows)
            + "\nTruth = every planned sleep, unworn nights included; observed = the arm's sleep records. The irregularity column "
            + "is the change of the weekly SRI in the injection's hold weeks against the paired null (moderate, large).\n\n"
    }

    // MARK: - K. Behaviour (metric (j))

    static func realismBehavior(_ results: RealismResults) -> String {
        var rows: [[String]] = []
        for arm in results.arms {
            let outcomes = results.arm(arm.id)
            let null = outcomes.map(\.null).reduce(NullTally(), +)
            let a = outcomes.map(\.associations).reduce(AssociationTally(), +)
            let years = Double(a.nights) / 365.25
            rows.append([
                arm.id,
                fixed(NullTally.rate(null.behaviorFindings[.steps] ?? 0, perDays: null.behaviorDays)),
                fixed(NullTally.rate(null.behaviorFindings[.sleepOnsetShift] ?? 0, perDays: null.behaviorDays)),
                percent1(share(a.alcoholDetected, of: a.alcoholRuns)) + " (\(a.alcoholDetected)/\(a.alcoholRuns))",
                percent1(quantile(a.alcoholRelativeErrors.sorted(), 0.5)),
                percent1(share(a.coinReported, of: a.coinRuns)),
                percent1(share(a.shortSleepDays, of: a.shortSleepEvaluableDays)),
                fixed(years > 0 ? Double(a.reportedByBehavior[BehaviorKey.shortSleep.rawValue] ?? 0) / years : nil),
            ])
        }
        return "### K. Behaviour layer and associations (metric (j); tables 37.E, 37.AA and section 28's AA2)\n\n"
            + table(["Arm", "Steps findings / behaviour-active PY", "Midpoint-SD findings / active PY",
                     "Logged alcohol → next-night HRV detected", "Alcohol effect: median relative error", "Coin flip reported",
                     "Behaviour days after a night under 6 h", "\"Slept under 6 hours\" pairs reported / PY"], rows)
            + "\nAssociations at the production q ≤ 0.05 on the arm's null run, every 120 behaviour days (section 28's runs).\n\n"
    }

    // MARK: - L. Detection (metric (k))

    static func realismDetection(_ results: RealismResults) -> String {
        var rows: [[String]] = []
        for arm in results.arms {
            let outcomes = results.arm(arm.id).flatMap(\.effects)
            let groups = Dictionary(grouping: outcomes) { EffectGroup(kind: $0.kind, scenario: $0.scenario) }
            for group in groups.keys.sorted() {
                rows.append([arm.id] + effectRow(
                    title: realismKindTitle(group.kind), scenario: realismEffectTitle(group.scenario.effects), groups[group] ?? []
                ))
            }
        }
        return "### L. Detection (metric (k), table 37.G's definitions)\n\n"
            + table(["Arm", "Effect", "Scenario", "Count", "Detected", "95 % interval", "Same-window background", "Delay median (quartiles)",
                     "R2 yellow", "R3 revoked"], rows)
            + "\nInfection and vaccine clusters: a confirmation-layer red in the window (first night to last + 2); the slow "
            + "changes and the ln rMSSD decline as in table 37.G. Wear is forced for three nights either side of each acute "
            + "cluster except on the real-wear arms (table M).\n\n"
    }

    // MARK: - M. Real wear (metric (l))

    static func realismRealWear(_ results: RealismResults) -> String {
        let candidates = results.arms.filter { ["V7", "V7r", "V7a", "V7ar", "P", "P-Apple"].contains($0.id) }
        guard candidates.contains(where: { $0.id == "V7r" || $0.id == "V7ar" }) else { return "" }
        var rows: [[String]] = []
        for arm in candidates {
            let clusters = results.arm(arm.id).flatMap(\.clusterWear)
            func cell(_ subset: [RealismClusterWear]) -> String {
                let hits = subset.filter(\.detected).count
                return percent1(share(hits, of: subset.count)) + " (\(hits)/\(subset.count))"
            }
            rows.append([
                arm.id, cell(clusters), cell(clusters.filter(\.afterGap)), cell(clusters.filter(\.firstThreeUnrecorded)),
            ])
        }
        return "### M. Real wear: infection detection with wear not forced (metric (l))\n\n"
            + table(["Arm", "All infection clusters", "First night within 28 nights after a gap of 8+ nights",
                     "No recorded night in the first three nights"], rows)
            + "\nBoth subsets are defined on the arm's unforced wear (its null run's recorded nights), so the forced-wear rows "
            + "(V7, V7a) and the real-wear rows (V7r, V7ar) count the same clusters.\n\n"
    }

    // MARK: - N. Apple (metric (m))

    static func realismApple(_ results: RealismResults, isHoldout: Bool) -> String {
        let appleArms = realismArms(results, apple: true)
        guard !appleArms.isEmpty else { return "" }
        let groups: [(String, (RealismUserOutcome) -> Bool)] = [
            ("all", { _ in true }), ("male", { $0.cohort == .male }), ("female", { $0.cohort != .male }),
        ]
        var rows: [[String]] = []
        for arm in appleArms {
            let pair = arm.whoopPair.flatMap { id in results.arms.contains { $0.id == id } ? id : nil }
            for (title, include) in groups {
                let apple = results.null(arm.id, where: include)
                let whoop = pair.map { results.null($0, where: include) }
                let appleInfection = realismInfection(results.arm(arm.id, where: include).flatMap(\.effects).filter { $0.scenario == arm.acute })
                let whoopInfection = pair.map { id in
                    realismInfection(results.arm(id, where: include).flatMap(\.effects).filter { $0.kind == .infection && !$0.scenario.isNull && $0.scenario.effects == .acute })
                }
                func pairCell(_ whoopValue: String?, _ appleValue: String) -> String {
                    (whoopValue ?? "—") + " / " + appleValue
                }
                rows.append([
                    arm.id + (pair.map { " (WHOOP: \($0))" } ?? ""), title,
                    pairCell(whoop.map { fixed(NullTally.rate($0.redEvents, perDays: $0.cusumDays)) }, fixed(NullTally.rate(apple.redEvents, perDays: apple.cusumDays))),
                    pairCell(whoopInfection.map { percent1($0.rate) }, percent1(appleInfection.rate) + " (\(appleInfection.hits)/\(appleInfection.clusters))"),
                    pairCell(whoop.map { fixed(realismPushes($0)) }, fixed(realismPushes(apple))),
                    pairCell(whoop.map { fixed(NullTally.rate($0.longTermTotal, perDays: $0.longTermDays)) }, fixed(NullTally.rate(apple.longTermTotal, perDays: apple.longTermDays))),
                ])
            }
        }
        var coverageRows: [[String]] = []
        for arm in appleArms {
            let coverage = results.arm(arm.id).map(\.appleCoverage).reduce(AppleCoverageTally(), +)
            let devices: [(String, AppleCoverageTally.Counts)] = [("all", coverage.total)]
                + AppleDeviceClass.allCases.compactMap { device in coverage.byDevice[device].map { (device.title, $0) } }
            for (title, c) in devices {
                coverageRows.append([
                    arm.id, title, String(c.users), percent(share(c.worn, of: c.nights)), percent(share(c.sleepRHR, of: c.worn)),
                    percent(share(c.rmssd, of: c.worn)), percent(share(c.wristTemperature, of: c.worn)), percent(share(c.scored, of: c.worn)),
                ])
            }
        }
        let redLimit = isHoldout ? 3.15 : 3.00
        var budgetRows: [[String]] = []
        for arm in appleArms {
            for (title, include) in groups.dropFirst() {
                let t = results.null(arm.id, where: include)
                let red = NullTally.rate(t.redEvents, perDays: t.cusumDays)
                let pushes = realismPushes(t)
                let longTerm = NullTally.rate(t.longTermTotal, perDays: t.longTermDays)
                func mark(_ value: Double?, _ limit: Double) -> String {
                    fixed(value) + (value.map { $0 <= limit ? " within" : " **above**" } ?? "")
                }
                budgetRows.append([arm.id, title, mark(red, redLimit), mark(pushes, 6.0), mark(longTerm, 2.0)])
            }
        }
        return "### AG. Apple Watch arms beside WHOOP: pushes and detection (metric (m), table 37a.AG's definitions)\n\n"
            + table(["Arm", "Group", "Red events / active PY (WHOOP / Apple)", "Infection detection (WHOOP / Apple)",
                     "No-meaning pushes / PY (WHOOP / Apple)", "Long-term / active PY (WHOOP / Apple)"], rows)
            + "\nThe WHOOP pair is the same latent person on WHOOP (P for P-Apple, V7 for V7a and V7ar); V1a has no WHOOP pair on "
            + "this preset.\n\n"
            + "### AI. Apple coverage on the null run, by watch class (metric (m), table 37a.AI)\n\n"
            + table(["Arm", "Watch class", "Users", "Worn nights", "Sleep RHR present", "RMSSD present", "Wrist temperature present",
                     "Scored"], coverageRows)
            + "\nShares of all nights for worn nights, of worn nights for the rest.\n\n"
            + "### AJ. By sex against the hard budgets (metric (m), T37's reading, R-P7-I20)\n\n"
            + table(["Arm", "Sex", "Red events / active PY (≤ \(fixed(redLimit)))", "No-meaning pushes / PY (≤ 6.00)",
                     "Long-term / active PY (≤ 2.00)"], budgetRows) + "\n"
    }

    // MARK: - O. Gate statistics (metric (o))

    static func realismGateStatistics(_ results: RealismResults) -> String {
        guard let record = RealismGateRecord.current else { return "" }
        let rows = (results.arms + results.notRun).compactMap { arm -> [String]? in
            guard let summary = record.statistics[arm.id] else { return nil }
            return [arm.id, summary]
        }
        guard !rows.isEmpty else { return "" }
        return "### O. The gate's statistics of each variant (metric (o), from the gate record: \(record.reference))\n\n"
            + table(["Variant", "Gate result and statistics (tuning seeds; holdout in the record)"], rows) + "\n"
    }
}
