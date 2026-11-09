import Foundation
import ModelEngine

/// Section 42: the Apple acute-gap grid (`AppleAcuteGapGrid`, `--apple-acute-gap`; preregistration
/// `docs/plans/2026-11-02-apple-acute-gap-preregistration.md`, approved by Roger on 3 November 2026). Numbered 42 by merge order (39–41
/// are taken); the markers follow the preregistration (`replay-results-apple-acute-gap-grid`, `-holdout`, `-fresh`).
extension ReplayReport {

    /// The line the holdout and fresh runs read the tuning seeds' selection from (`selectedCellID(in:)`).
    static let appleAcuteGapSelectedPrefix = "- Selected cell id: `"

    /// The tuning seeds' (or smoke) section: every cell, the checks, the combination step, the decision and the robustness rows.
    public static func appleAcuteGapGridMarkdown(_ set: AppleAcuteGapGrid.SeedSet, command: String) -> String {
        let decision = AppleAcuteGapSelection.decision(set)
        var out = appleAcuteGapRunInfo(set, command: command, stage: .selection, selected: nil)
        out += "### AA1. Every cell on Apple Watch data: detection against what it costs\n\n" + appleAcuteGapCellTable(set)
        out += "### AA2. The decision rule's checks against C0 on the same seeds (section 9, unrounded)\n\n"
            + appleAcuteGapFeasibilityTable(set, stage: .selection)
        out += "### AA3. By sex: the hard budgets of (c) (R-P7-I20)\n\n" + appleAcuteGapSexTable(set, stage: .selection)
        out += "### AA4. By Apple Watch class: detection and red events\n\n" + appleAcuteGapDeviceTable(set)
        out += "### AA5. Look-alikes behind the null run's red nights (the rows of table 38.AC4)\n\n" + appleAcuteGapLookAlikeTable(set)
        out += "### AA6. Each family's detection interpolated at C0's red-event rate (AC-1's secondary row; reported)\n\n"
            + appleAcuteGapInterpolationTable(set)
        out += "### AA7. The registered combination step\n\n" + appleAcuteGapCombinationTable(set)
        out += "### AA8. Selection and decision on the tuning seeds\n\n" + appleAcuteGapDecision(set, decision: decision)
        out += "### AA9. Robustness rows (section 9): R-a′ binding, R-b reported\n\n" + appleAcuteGapRobustnessTable(set, decision: decision)
        out += appleAcuteGapNotes()
        return Section.appleAcuteGapGrid.prefixingHeadings(out)
    }

    /// A confirmation section (holdout or fresh seeds): C0 and the cell the tuning seeds selected, the binding confirmation.
    public static func appleAcuteGapConfirmationMarkdown(
        _ set: AppleAcuteGapGrid.SeedSet, selected: AppleAcuteGapCell, command: String, section: Section
    ) -> String {
        let label = section == .appleAcuteGapFresh ? "fresh" : "holdout"
        var out = appleAcuteGapRunInfo(set, command: command, stage: .confirmation, selected: selected)
        out += "### AA1. C0 and the selected cell on Apple Watch data (\(label) seeds)\n\n" + appleAcuteGapCellTable(set)
        out += "### AA2. The binding confirmation (section 9): the selected cell against C0 on the same seeds\n\n"
            + appleAcuteGapFeasibilityTable(set, stage: .confirmation)
        out += "### AA3. By sex: the hard budgets of (c) with the holdout tolerance\n\n" + appleAcuteGapSexTable(set, stage: .confirmation)
        out += "### AA4. By Apple Watch class: detection and red events\n\n" + appleAcuteGapDeviceTable(set)
        out += "### AA5. Look-alikes behind the null run's red nights\n\n" + appleAcuteGapLookAlikeTable(set)
        let verdict = AppleAcuteGapSelection.feasibility(set, selected, stage: .confirmation)
        out += "### AA8. Verdict on the \(label) seeds\n\n"
        out += "- " + selected.title + ": " + (verdict.confirmed
            ? "**passes** the confirmation on these seeds (detection ≥ C0 + 1.0 point, red events ≤ C0 + 0.10, (b), (c) at 3.15, "
                + "(d) ≥ C0 − 1.0 point, (e) ≤ C0 + 0.10)."
            : "**fails** the confirmation on these seeds: " + appleAcuteGapFailures(verdict).joined(separator: "; ") + ". The answer is "
                + "no change (section 10).") + "\n"
        out += "- Both the holdout and the fresh seeds must pass, and R-a′ (tuning seeds, section 42.AA9) must hold, before Roger can be "
            + "asked to adopt (ModelEngine 2.20.0, new Apple fingerprints). Nothing is adopted by this run.\n\n"
        return section.prefixingHeadings(out)
    }

    /// A confirmation preset when the tuning seeds selected no cell: nothing runs, so the seeds stay unread.
    public static func appleAcuteGapNothingToConfirm(command: String, section: Section) -> String {
        let label = section == .appleAcuteGapFresh ? "fresh" : "holdout"
        let out = "### A. Run information\n\n- Engine `ModelEngine` \(ModelEngine.version); command `\(command)`\n"
            + "- Not run: the tuning seeds selected no cell (section 42.AA8: `none`), so there is nothing to confirm (preregistration "
            + "section 10). The \(label) seeds were not read.\n\n"
        return section.prefixingHeadings(out)
    }

    /// The selected cell id recorded in a document's tuning section (between the grid markers), or nil when the section or the
    /// line is missing. `none` means the tuning seeds selected no cell.
    public static func appleAcuteGapSelectedCellID(in document: String) -> String? {
        guard let begin = document.range(of: Section.appleAcuteGapGrid.beginMarker),
              let end = document.range(of: Section.appleAcuteGapGrid.endMarker, range: begin.upperBound..<document.endIndex),
              let line = document.range(of: appleAcuteGapSelectedPrefix, range: begin.upperBound..<end.lowerBound),
              let close = document.range(of: "`", range: line.upperBound..<end.lowerBound) else { return nil }
        return String(document[line.upperBound..<close.lowerBound])
    }

    // MARK: - Shared parts

    /// The recorded C0 values of check S0 (sections 38 and 39, Linux previews, ModelEngine 2.19.0): Apple red events per active
    /// person-year and detected / total infection clusters, per seed set.
    static func appleAcuteGapRecordedC0(_ seeds: [UInt64]) -> (rate: String, detected: Int, total: Int)? {
        switch seeds {
        case ReplayConfiguration.tuningSeeds: ("1.73", 247, 574)
        case ReplayConfiguration.holdoutSeeds: ("1.78", 270, 579)
        default: nil
        }
    }

    static func appleAcuteGapRunInfo(
        _ set: AppleAcuteGapGrid.SeedSet, command: String, stage: AppleAcuteGapSelection.Stage, selected: AppleAcuteGapCell?
    ) -> String {
        let configuration = set.configuration
        let seeds = configuration.populationSeeds.map(String.init).joined(separator: ", ")
        let c0 = set.tally(.c0)
        var out = "### A. Run information\n\n"
        out += "- Engine `ModelEngine` \(ModelEngine.version) (production unchanged: the cells' parts are lab tunings, "
            + "`AcuteTuning.apple`); command `\(command)`\n"
        out += "- Seeds \(seeds): \(set.users.count) users, \(fixed(set.personYears, 1)) person-years; "
            + "\(configuration.dayRange.lowerBound)–\(configuration.dayRange.upperBound) nights per user; AR(1) calibration "
            + "\(configuration.calibrationSimulations) paths; population `\(configuration.population)`\n"
        out += "- Preregistered in `docs/plans/2026-11-02-apple-acute-gap-preregistration.md`, unchanged: the cells (section 4.2; C7 is "
            + "registered and not runnable), the metrics (section 7), the budgets and decision rule (section 9), the robustness rows "
            + "and checks (section 9), the commands (section 11)\n"
        if let selected {
            out += "- Cells: C0 and the cell the tuning seeds selected, **\(selected.id)** (no reselection on these seeds)\n"
        } else {
            out += "- Cells: C0 and the 20 runnable cells; the combination step's cells when it adds any (section AA7)\n"
        }
        out += "- Every cell runs the engine on the Apple Watch null and acute scenarios (`.appleNull`, `.appleAcute`) and, for check "
            + "S2, on the WHOOP-format null and acute scenarios (`.null`, `.acute`); the parts act only on Apple Watch profiles\n"
        let recorded = appleAcuteGapRecordedC0(configuration.populationSeeds)
        let s0: String
        if let recorded {
            let reproduces = fixed(c0.redRate) == recorded.rate && c0.arm.infections.detected == recorded.detected
                && c0.arm.infections.total == recorded.total
            s0 = "C0 \(fixed(c0.redRate)) red events and \(c0.arm.infections.detected) of \(c0.arm.infections.total) clusters against "
                + "the recorded \(recorded.rate) and \(recorded.detected) of \(recorded.total) (sections 38–39, Linux previews): "
                + (reproduces ? "holds" : "**fails** (a defect: nothing below is read)")
        } else {
            s0 = "no recorded values for these seeds (new seeds); C0 \(fixed(c0.redRate)) red events, "
                + "\(c0.arm.infections.detected) of \(c0.arm.infections.total) clusters"
        }
        let comparisons = set.whoopComparisons
        out += "- Structural checks (section 9; a failure is a defect, not a result): S0 " + s0 + "; S2 WHOOP-format runs that differ "
            + "from C0's bit for bit: \(set.whoopMismatches) of \(comparisons) (must be 0)"
            + (set.c0RerunMismatches > 0 ? "; **C0's rerun differs from its first run for \(set.c0RerunMismatches) users**" : "")
            + "; S1 (the smoke reports byte-identical), S3 (fingerprints and golden tests) and S4 (parallel = sequential) are checked "
            + "outside the run (the test suite and the before/after smoke files)\n"
        out += "- Detected = a red night in the cluster's window (first night to last + 2). Red events merge reds within 7 rows. "
            + "Pushes = red events per confirmation-layer year + weeks with a finding per behaviour-layer year. Gained / lost = infection "
            + "clusters this cell detects and C0 misses, and the reverse, on the same runs (exact McNemar p, reported)\n\n"
        return out
    }

    static func appleAcuteGapSignedPoints(_ value: Double?) -> String {
        value.map { ($0 >= 0 ? "+" : "−") + fixed(abs($0) * 100, 1) } ?? "—"
    }

    static func appleAcuteGapSigned(_ value: Double?) -> String {
        value.map { ($0 >= 0 ? "+" : "−") + fixed(abs($0)) } ?? "—"
    }

    static func appleAcuteGapCellTable(_ set: AppleAcuteGapGrid.SeedSet) -> String {
        let c0 = set.tally(.c0)
        let rows = set.cells.map { cell -> [String] in
            let tally = set.tally(cell)
            let arm = tally.arm
            let interval = wilsonInterval(successes: arm.infections.detected, total: arm.infections.total)
            let delays = arm.infections.delays.map(Double.init).sorted()
            let rates = arm.perUserRedEventRates.sorted()
            let paired = cell == .c0 ? "—" : "+\(tally.gained) / −\(tally.lost)" + (tally.mcnemarP.map { " (p " + fixed($0, 3) + ")" } ?? "")
            return [
                cell.title, "\(cell.changedParts)",
                fixed(tally.redRate), cell == .c0 ? "—" : appleAcuteGapSigned(tally.redRate.flatMap { r in c0.redRate.map { r - $0 } }),
                fixed(arm.redDaysPer30), fixed(tally.pushes), fixed(tally.longTerm),
                percent1(tally.detection) + " (\(arm.infections.detected)/\(arm.infections.total); " + (interval.map(percentRange) ?? "—") + ")",
                cell == .c0 ? "—" : appleAcuteGapSignedPoints(tally.detection.flatMap { d in c0.detection.map { d - $0 } }),
                paired,
                percent1(tally.precision) + " (\(arm.acuteRedEventsInInfection)/\(arm.acuteRedEvents))",
                fixed(quantile(delays, 0.5), 1) + " [" + fixed(quantile(delays, 0.25), 1) + "–" + fixed(quantile(delays, 0.75), 1) + "]",
                percent1(arm.vaccines.rate) + " (\(arm.vaccines.detected)/\(arm.vaccines.total))",
                "\(arm.usersWithRedEvent)/\(arm.users)",
                fixed(quantile(rates, 0.5)) + " [" + fixed(quantile(rates, 0.25)) + "–" + fixed(quantile(rates, 0.75)) + "]",
                fixed(tally.drinkingRate),
            ]
        }
        return table(
            [
                "Cell", "Parts", "Red events / active person-year", "vs C0", "Red days / 30 person-days", "No-meaning pushes / person-year",
                "Long-term / active person-year", "Infection detection (95% CI)", "vs C0, points", "Clusters gained / lost vs C0",
                "Alert precision", "Time to first red, nights, median [IQR]", "Vaccine clusters with a red", "Users with a red event",
                "Per-user red events / year, median [IQR]", "Drinking-window red events / active person-year",
            ],
            rows
        ) + "\n"
            + "Parts = the tie rule's count (each of the route, the co-gate, C4a, C4b, C5, C6 and m ≠ 1 counts one). Null run: red "
            + "events, red days, pushes, long-term, users, per-user rates and the drinking-window red events of (e) (a red event whose "
            + "first red night has drinking on 2 or more of that night and the 3 before). Acute run: detection with its Wilson interval, "
            + "the paired count against C0, alert precision (red events whose first night is in an infection window), time to first "
            + "red, vaccine clusters (reported only).\n\n"
    }

    static func appleAcuteGapFailures(_ check: AppleAcuteGapSelection.Feasibility) -> [String] {
        var failures: [String] = []
        if !check.detectionHeld { failures.append("detection below C0 + 1.0 point") }
        if !check.budget { failures.append("(a) red events over the budget") }
        if !check.pushes { failures.append("(b) pushes over C0 + 0.05") }
        if !check.sexBudgets { failures.append("(c) a by-sex budget") }
        if !check.precision { failures.append("(d) precision under the guard") }
        if !check.drinking { failures.append("(e) drinking look-alike over the limit") }
        return failures
    }

    static func appleAcuteGapFeasibilityTable(_ set: AppleAcuteGapGrid.SeedSet, stage: AppleAcuteGapSelection.Stage) -> String {
        func mark(_ passed: Bool) -> String { passed ? "pass" : "**fail**" }
        let c0 = set.tally(.c0)
        let rows = set.cells.filter { $0 != .c0 }.map { cell -> [String] in
            let check = AppleAcuteGapSelection.feasibility(set, cell, stage: stage)
            var row = [cell.title, appleAcuteGapSignedPoints(check.gain)]
            if stage == .confirmation { row.append(mark(check.detectionHeld)) }
            row += [
                mark(check.budget), mark(check.pushes), mark(check.sexBudgets), mark(check.precision), mark(check.drinking),
                check.feasible ? "yes" : "no",
            ]
            if stage == .selection {
                row.append((check.gain ?? -1) >= AppleAcuteGapSelection.minimumGain ? "yes" : "no")
            }
            return row
        }
        var header = ["Cell", "Detection vs C0, points"]
        if stage == .confirmation { header.append("Detection ≥ C0 + 1.0 point") }
        header += [
            stage == .selection ? "(a) red events ≤ C0" : "Red events ≤ C0 + 0.10", "(b) pushes ≤ C0 + 0.05", "(c) by sex",
            stage == .selection ? "(d) precision ≥ C0 − 0.5 points" : "(d) precision ≥ C0 − 1.0 point",
            stage == .selection ? "(e) drinking ≤ C0 + 0.05" : "(e) drinking ≤ C0 + 0.10", "Feasible",
        ]
        if stage == .selection { header.append("Gains ≥ 2.0 points") }
        return table(header, rows) + "\n"
            + "C0 on these seeds: \(fixed(c0.redRate)) red events, \(fixed(c0.pushes)) pushes, precision \(percent1(c0.precision)), "
            + "\(fixed(c0.drinkingRate)) drinking-window red events per active person-year, detection \(percent1(c0.detection)). "
            + "(c): table AA3.\n\n"
    }

    static func appleAcuteGapSexTable(_ set: AppleAcuteGapGrid.SeedSet, stage: AppleAcuteGapSelection.Stage) -> String {
        let sexes = AppleAcuteGapSelection.Sex.allCases.filter { sex in set.users.contains { sex.includes($0.cohort) } }
        var header = ["Cell"]
        for sex in sexes {
            header += ["\(sex.title): red events", "\(sex.title): pushes", "\(sex.title): long-term"]
        }
        header.append("(c)")
        var rows: [[String]] = set.cells.map { cell in
            let budgets = AppleAcuteGapSelection.sexBudgets(set, cell, stage: stage)
            var row = [cell.title]
            for budget in budgets {
                row += [fixed(budget.red), fixed(budget.pushes), fixed(budget.longTerm)]
            }
            row.append(budgets.allSatisfy(\.met) ? "pass" : "**fail**")
            return row
        }
        var whoop = ["WHOOP-format data, C0 (same people)"]
        var limits = ["Limit (budget, or same-sex WHOOP when WHOOP exceeds it)"]
        for sex in sexes {
            let reference = AppleAcuteGapSelection.whoop(set, sex)
            whoop += [fixed(reference.red), fixed(reference.pushes), fixed(reference.longTerm)]
            let budget = AppleAcuteGapSelection.sexBudgets(set, .c0, stage: stage).first { $0.sex == sex }
            limits += [fixed(budget?.redLimit), fixed(budget?.pushLimit), fixed(budget?.longTermLimit)]
        }
        whoop.append("—")
        limits.append("—")
        rows += [whoop, limits]
        return table(header, rows) + "\n"
            + "Per active person-year. Budgets: red events ≤ \(fixed(stage.redBudget)), pushes ≤ 6.0, long-term ≤ 2; an item the "
            + "same-sex WHOOP-format run (C0, the same people) already exceeds is held to that WHOOP value instead (R-P7-I20). Women = "
            + "both female cohorts.\n\n"
    }

    static func appleAcuteGapDeviceTable(_ set: AppleAcuteGapGrid.SeedSet) -> String {
        var header = ["Cell"]
        for device in AppleDeviceClass.allCases {
            header += [acuteGapDeviceTitle(device) + ": detection", acuteGapDeviceTitle(device) + ": red events"]
        }
        let rows = set.cells.map { cell -> [String] in
            var row = [cell.title]
            for device in AppleDeviceClass.allCases {
                let tally = set.tally(cell) { $0.device == device }
                row += [
                    percent1(tally.detection) + " (\(tally.arm.infections.detected)/\(tally.arm.infections.total))", fixed(tally.redRate),
                ]
            }
            return row
        }
        return table(header, rows) + "\n"
            + "The person's Apple Watch class (`AppleDeviceProfile`). Reported (R-c), not part of the decision.\n\n"
    }

    static func appleAcuteGapLookAlikeTable(_ set: AppleAcuteGapGrid.SeedSet) -> String {
        let items: [(String, KeyPath<AttributionCounts, Int>)] = [
            ("Drinking (night or 3 before)", \.drinking), ("Drinking on 2+ of those nights", \.multiNightDrinking),
            ("Hard training", \.heavyTraining), ("Luteal night", \.luteal), ("Travel", \.travel), ("Hot night", \.hotNight),
            ("None of these", \.unexplained),
        ]
        let base = set.users.map(\.exposureNights).reduce(AttributionCounts(), +)
        var rows: [[String]] = [["All exposure nights (\(base.total))"] + items.map { percent(base.share($0.1)) }]
        rows += set.cells.map { cell in
            let red = set.tally(cell).arm.lookAlikes
            return ["\(cell.title) (\(red.total) red nights)"] + items.map { percent(red.share($0.1)) }
        }
        return table(["Null red nights"] + items.map(\.0), rows) + "\n"
            + "Shares of the null run's red nights by cause (`RedAttribution`, not exclusive), beside every null exposure night with a "
            + "value. Rows as in table 38.AC4; reported.\n\n"
    }

    static func appleAcuteGapInterpolationTable(_ set: AppleAcuteGapGrid.SeedSet) -> String {
        let c0 = set.tally(.c0)
        let families = AppleAcuteGapCell.Family.allCases.filter { family in
            family != .c0 && set.cells.contains { $0.family == family }
        }
        let rows = families.map { family -> [String] in
            let value = AppleAcuteGapSelection.interpolatedDetection(family, in: set)
            return [family.title, percent1(value), appleAcuteGapSignedPoints(value.flatMap { v in c0.detection.map { v - $0 } })]
        }
        return table(["Family", "Detection at C0's red-event rate (\(fixed(c0.redRate)))", "vs C0, points"], rows) + "\n"
            + "Linear interpolation between the family's cells just below and just above C0's rate (— when its cells do not bracket "
            + "it). Reported only (section 7).\n\n"
    }

    static func appleAcuteGapCombinationTable(_ set: AppleAcuteGapGrid.SeedSet) -> String {
        guard let step = set.combination else {
            return "Not part of this run (the combination step belongs to the tuning seeds).\n\n"
        }
        let rows = step.slots.map { slot -> [String] in
            [
                slot.slot.title, slot.qualifying.isEmpty ? "none" : slot.qualifying.map(\.id).joined(separator: ", "),
                slot.selected?.id ?? "—", slot.qualifies ? "yes" : "no",
            ]
        }
        var out = table(["Family", "Feasible cells gaining ≥ 2.0 points", "The family's selected cell", "Enters the combination"], rows) + "\n"
        if step.cells.isEmpty {
            out += "Fewer than two families qualify, so no combined cell is run (section 4.2). C1 combines with nothing.\n\n"
        } else {
            out += "Combined cells run (one cell per qualifying family, at the largest m and at that m + 0.1): "
                + step.cells.map { "`\($0.id)`" }.joined(separator: ", ") + ". They enter the same selection (tables AA1–AA6).\n\n"
        }
        return out
    }

    static func appleAcuteGapDecision(_ set: AppleAcuteGapGrid.SeedSet, decision: AppleAcuteGapSelection.Decision) -> String {
        var out = ""
        let c0 = set.tally(.c0)
        if let selected = decision.selected {
            let tally = set.tally(selected)
            out += "- Selected by the rule (the feasible cell with the highest detection; ties: detection within 0.5 points → fewer "
                + "parts, the lower red-event rate within 0.05, the family order C4 < C6 < C5 < C3 < C2 < C1, the stricter cell): "
                + "**\(selected.title)**, detection \(percent1(tally.detection)) against C0's \(percent1(c0.detection)) "
                + "(\(appleAcuteGapSignedPoints(decision.gain)) points), \(fixed(tally.redRate)) red events against \(fixed(c0.redRate)).\n"
            if decision.adopted != nil {
                out += "- Minimum gain (C0 + 2.0 points): **met**. The cell goes to the binding confirmation on the holdout and the fresh "
                    + "seeds, and R-a′ (table AA9) must hold.\n"
            } else {
                out += "- Minimum gain (C0 + 2.0 points): **not met**. The answer on the tuning seeds is **no change** (section 10).\n"
            }
        } else {
            out += "- No feasible cell (every cell fails at least one of (a)–(e)): the answer on the tuning seeds is **no change** "
                + "(section 10).\n"
        }
        out += appleAcuteGapSelectedPrefix + (decision.adopted?.id ?? "none") + "` (read by the holdout and fresh presets)\n"
        out += "- Nothing is adopted here. Adoption is Roger's decision after the Mac run of all three seed sets (an engine output "
            + "change: ModelEngine 2.20.0, new Apple fingerprints).\n\n"
        return out
    }

    static func appleAcuteGapRobustnessTable(_ set: AppleAcuteGapGrid.SeedSet, decision: AppleAcuteGapSelection.Decision) -> String {
        guard let selected = decision.adopted, set.robustnessCells.contains(selected) else {
            return "Not run: no cell passed the selection and the minimum gain, so there is no selected cell to test (section 9).\n\n"
        }
        let rows = AppleAcuteGapGrid.Robustness.allCases.flatMap { row -> [[String]] in
            let base = set.robustnessTally(row, .c0)
            return set.robustnessCells.map { cell -> [String] in
                let tally = set.robustnessTally(row, cell)
                return [
                    row.title, cell.title,
                    percent1(tally.detection) + " (\(tally.arm.infections.detected)/\(tally.arm.infections.total))",
                    cell == .c0 ? "—" : appleAcuteGapSignedPoints(tally.detection.flatMap { d in base.detection.map { d - $0 } }),
                    cell == .c0 ? "—" : "+\(tally.gained) / −\(tally.lost)",
                    fixed(tally.redRate), percent1(tally.precision),
                ]
            }
        }
        let holds = AppleAcuteGapSelection.realWearHolds(set, selected)
        let mainGain = decision.gain
        let quiet = set.robustnessTally(.quietRespiration, selected).detection.flatMap { d in
            set.robustnessTally(.quietRespiration, .c0).detection.map { d - $0 }
        }
        return table(
            ["Row", "Cell", "Infection detection", "vs C0, points", "Gained / lost vs C0", "Red events / active person-year", "Alert precision"],
            rows
        ) + "\n"
            + "- R-a′ (binding, approved answer 2): the selected cell's detection ≥ C0's on V1a with wear not forced around injected "
            + "clusters: " + (holds == true ? "**holds**" : holds == false ? "**fails** (no change, section 10)" : "—") + ". V1a′ is V1a's "
            + "person with `forcedWear` false (as V7ar is V7a's), V1a's data variant, no new random stream.\n"
            + "- R-b (reported): the gain without respiratory-rate noise \(appleAcuteGapSignedPoints(quiet)) points against "
            + "\(appleAcuteGapSignedPoints(mainGain)) on production data.\n\n"
    }

    static func appleAcuteGapNotes() -> String {
        var out = "### AA10. What the grid can and cannot say\n\n"
        out += "- The populations and the infections are synthetic (sections 25 and 39): Apple's respiratory-rate and wrist-temperature "
            + "noise are assumptions without PSG validation, and wear is forced around injected clusters except in R-a′.\n"
        out += "- C7 (DQ-1's coverage gate) is registered and not run: the lab has no heart-rate coverage model.\n"
        out += "- A lab fix before this run (the preregistration's question 5, Roger, 3 November 2026): `CUSUMVariant` (table H) and "
            + "`DayTrace.isOverThreshold` now use the engine's R0 multiplier (1.25 on a night whose only R0 label is CLOCK_SHIFT, "
            + "not 1.5). Sections recorded before 3 November 2026 stay as recorded; their table H rows and over-threshold counts can "
            + "differ from a rerun on a few runs. No engine output changed, and nothing in this section reads either.\n"
        out += "- The confirmation of the selected cell on the holdout and the fresh seeds is binding and allows no reselection "
            + "(`--preset holdout`, `--preset apple-gap-fresh`, sections 42h. and 42f.).\n"
        out += "- No decision follows from a Linux preview, and none from this section alone: adopting a cell is an engine output change "
            + "(ModelEngine 2.20.0, new Apple fingerprints, spec 7.1, the Methods copy) and Roger's decision after the Mac run.\n\n"
        return out
    }
}
