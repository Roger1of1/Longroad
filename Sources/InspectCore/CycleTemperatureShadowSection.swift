import Foundation
import Ingestion
import ModelEngine
import VitalsCore

/// Section 15, "Cycle temperature shift in shadow (CY-1)" (research report of 1 November 2026, CY-1, lane b; the detector is
/// `ModelEngine.TemperatureOvulationShadow`, the design note `docs/plans/2026-11-02-cy1-temperature-ovulation-shadow.md`). Over the
/// completed cycles in the store: per cycle, the calendar luteal window against the temperature-anchored one (production's LUTEAL
/// labels and the anchored rule's window, R-P7-17), the nights they disagree on, the labels that would flip, the RHR amplitude and
/// the fall-back state; and a second full replay with the temperature-anchored labels. Shadow only: nothing here reaches the app.
/// It prints no absolute physiological value, only counts, nights, and differences (°C of the step, bpm of the RHR).
enum CycleTemperatureShadowSection {

    static let title = "## 15. Cycle temperature shift in shadow (CY-1)"

    typealias Shadow = TemperatureOvulationShadow

    /// The counterfactual replay: section 3's against one with the temperature-anchored labels.
    struct Counterfactual: Equatable {
        let tiers: AppleNightQualityShadow.TierComparison
        /// Days whose confirmation layer is red (`cusumIsRed`), in production and with the shadow's labels.
        let productionRedDays: Int
        let shadowRedDays: Int
    }

    static func render(_ analysis: InspectAnalysis) -> String {
        guard let profile = analysis.profile, profile.sex == .female, profile.menstrualCycleLengthDays != nil,
              let model = analysis.cycleModel else {
            return render(shadow: nil, rows: [])
        }
        let shadow = Shadow.analyze(rows: analysis.rows, cycle: model)
        return render(shadow: shadow, rows: analysis.rows) + "\n\n" + counterfactualLines(counterfactual(analysis, shadow: shadow))
    }

    /// The counterfactual for `shadow`'s cycles with a shift; nil without section 3's replay (no profile or no rows).
    static func counterfactual(_ analysis: InspectAnalysis, shadow: Shadow.Analysis) -> Counterfactual? {
        guard let outputs = analysis.outputs else { return nil }
        let shadowRows = relabelled(analysis.rows, shadow: shadow)
        guard shadowRows != analysis.rows else {
            return counterfactual(rows: analysis.rows, production: outputs, shadowRows: analysis.rows, shadow: outputs)
        }
        var memo = analysis.calibrationMemo
        let replayed = analysis.replay(shadowRows, memo: &memo) ?? []
        return counterfactual(rows: analysis.rows, production: outputs, shadowRows: shadowRows, shadow: replayed)
    }

    /// Production's rows with the temperature-anchored LUTEAL labels; placeholder rows (missing cycles) stay unlabelled, as
    /// production leaves them.
    static func relabelled(_ rows: [FeatureRow], shadow: Shadow.Analysis) -> [FeatureRow] {
        Shadow.relabelled(rows, analysis: shadow) { $0.cycleID.rawValue.hasPrefix(FeatureRowBuilder.missingCycleIDPrefix) }
    }

    static func counterfactual(
        rows: [FeatureRow], production: [DailyEngineOutput], shadowRows: [FeatureRow], shadow: [DailyEngineOutput]
    ) -> Counterfactual {
        let tiers = AppleNightQualityShadow.TierComparison(rows: rows, production: production, shadowRows: shadowRows, shadow: shadow)
        return Counterfactual(
            tiers: tiers, productionRedDays: production.prefix(tiers.days).filter(\.cusumIsRed).count,
            shadowRedDays: shadow.prefix(tiers.days).filter(\.cusumIsRed).count
        )
    }

    // MARK: - Rendering

    /// The section without its counterfactual; `shadow` nil when the section does not apply.
    static func render(shadow: Shadow.Analysis?, rows: [FeatureRow]) -> String {
        var lines: [String] = [title, ""]
        let note: String = "design note `docs/plans/2026-11-02-cy1-temperature-ovulation-shadow.md`"
        let intro: String = "Shadow only (`\(Shadow.version)`; research CY-1, \(note)): a retrospective temperature shift detector "
            + "beside the calendar luteal window, over the completed cycles. Nothing here reaches the app; the thresholds are "
            + "judgments for a preregistered replay and Roger's decision (CY-2)."
        lines.append(intro)
        lines.append("")
        guard let shadow else {
            lines.append("Not applicable: the profile is not a woman with a recorded cycle, or the stored snapshot has no cycle model.")
            return lines.joined(separator: "\n")
        }
        guard !shadow.cycles.isEmpty else {
            lines.append("No completed cycle yet (two logged period starts 20–45 nights apart, both within the stored nights).")
            return lines.joined(separator: "\n")
        }
        lines.append(contentsOf: ruleLines)
        lines.append("")
        lines.append(summaryLine(shadow.cycles))
        lines.append("")
        lines.append(table(shadow.cycles, rows: rows).render())
        lines.append("")
        lines.append(contentsOf: disagreementLines(shadow.cycles))
        lines.append(contentsOf: amplitudeLines(shadow.amplitude))
        return lines.joined(separator: "\n")
    }

    /// The rule with its thresholds, from the constants.
    static var ruleLines: [String] {
        let shift = InspectFormat.number(Shadow.minimumShift, 1)
        let window = "\(Shadow.windowFirstCycleDay)–\(Shadow.windowLastCycleDay)"
        let stepStart: String = "- The step: three temperature nights within \(Shadow.maximumConfirmationSpan) nights, each at least "
            + "+\(shift) °C over the median of the cycle's earlier nights (at least \(Shadow.minimumReferenceNights)), "
        let stepWindow: String = "the first of them starting the high run and inside cycle days \(window) of a "
            + "\(Shadow.windowReferenceCycleLength)-night cycle scaled to the expected length; "
        let stepHolds: String = "the high phase holds (its median +\(shift) °C or more) until the next period. Day 1 is the period's "
            + "first night; nights the baseline leaves out (calibrating, not scored, travel, altitude, feeling unwell and the acute "
            + "labels) are not read."
        let guardStart: String = "- The fever guard: no three consecutive nights among the \(Shadow.guardLeadNights) before the step "
            + "and the \(Shadow.confirmingNights) confirming ones with a median sleeping RHR more than "
        let guardBound: String = "\(InspectFormat.number(Shadow.feverRHRRise, 2)) bpm above the earlier nights' (the person's "
            + "amplitude when established and larger, at most \(InspectFormat.number(Shadow.illnessRuleRHRRise, 0)) bpm)."
        return [stepStart + stepWindow + stepHolds, guardStart + guardBound]
    }

    static func summaryLine(_ cycles: [Shadow.CycleResult]) -> String {
        var found = 0
        var none = 0
        var notJudged: [Shadow.NotJudged: Int] = [:]
        for cycle in cycles {
            switch cycle.detection.verdict {
            case .shift: found += 1
            case .noShift: none += 1
            case .notJudged(let reason): notJudged[reason, default: 0] += 1
            }
        }
        let reasons = Shadow.NotJudged.allCases.compactMap { reason -> String? in
            guard let count = notJudged[reason] else { return nil }
            return "\(reasonName(reason)) \(count)"
        }
        let judgedOut = notJudged.values.reduce(0, +)
        let feverCycles = cycles.filter { $0.detection.feverRejected > 0 }.count
        let feverSteps = cycles.map(\.detection.feverRejected).reduce(0, +)
        let unguarded = cycles.map(\.detection.unguarded).reduce(0, +)
        let counts: String = "Completed cycles \(cycles.count): shift found \(found), no shift \(none), not judged \(judgedOut)"
        let detail: String = reasons.isEmpty ? "" : " (" + reasons.joined(separator: ", ") + ")"
        let fever: String = ". The fever guard rejected \(stepCount(feverSteps)) in \(cycleCount(feverCycles)); "
        let thin: String = "\(stepCount(unguarded)) had too little RHR for it. A cycle without a shift keeps its calendar labels."
        return counts + detail + fever + thin
    }

    /// "1 step", "2 steps".
    static func stepCount(_ count: Int) -> String {
        count == 1 ? "1 step" : "\(count) steps"
    }

    static func reasonName(_ reason: Shadow.NotJudged) -> String {
        switch reason {
        case .noExpectedLength: "no expected length"
        case .tooFewTemperatureNights: "too few temperature nights"
        case .noCandidate: "no night in the window to test"
        }
    }

    /// One row per completed cycle, oldest first. Nights are cycle days (day 1 = the period's first night).
    static func table(_ cycles: [Shadow.CycleResult], rows: [FeatureRow]) -> MarkdownTable {
        var table = MarkdownTable([
            "#", "Starts", "Nights (expected)", "Window", "Temperature nights", "Shift (confirmed)", "Step °C",
            "Production LUTEAL from", "Δ", "Anchored from", "Δ", "LUTEAL − / + (production)", "Guard bpm", "RHR amplitude bpm",
        ])
        for (index, cycle) in cycles.enumerated() {
            table.append(cells(index: index, cycle: cycle, rows: rows))
        }
        return table
    }

    /// One table row, in `table`'s column order.
    static func cells(index: Int, cycle: Shadow.CycleResult, rows: [FeatureRow]) -> [String] {
        let firstRow: Int? = cycle.rows.first
        let offset: TimeInterval = firstRow.map { rows.indices.contains($0) ? rows[$0].timezoneOffset : 0 } ?? 0
        let shift: Shadow.Shift? = cycle.detection.shift
        let expected: String = cycle.expectedLength.map { String($0) } ?? "—"
        let window: String = cycle.detection.window.map { "\($0.lowerBound + 1)–\($0.upperBound + 1)" } ?? "—"
        let shiftNight: String = shift.map { "\($0.day + 1) (\($0.confirmationDay + 1))" } ?? verdictName(cycle.detection.verdict)
        let step: String = shift.map { InspectFormat.signed($0.step, 2) } ?? "—"
        let production: String = cycle.productionLutealStart.map { String($0 + 1) } ?? "—"
        let productionDelta: String = cycle.productionDisagreement.map { signedInteger($0) } ?? "—"
        let anchored: String = cycle.anchoredLutealStart.map { String($0 + 1) } ?? "—"
        let anchoredDelta: String = cycle.anchoredDisagreement.map { signedInteger($0) } ?? "—"
        let flips: String = cycle.production.map { "−\($0.removed) / +\($0.added)" } ?? "—"
        let amplitude: String = cycle.rhr.amplitude.map { InspectFormat.signed($0, 1) } ?? "—"
        return [
            String(index + 1), InspectFormat.date(cycle.start, offset: offset), "\(cycle.length) (\(expected))", window,
            "\(cycle.temperatureNights) of \(cycle.length)", shiftNight, step, production, productionDelta, anchored, anchoredDelta,
            flips, InspectFormat.number(cycle.guardBound, 2), amplitude,
        ]
    }

    static func verdictName(_ verdict: Shadow.Verdict) -> String {
        switch verdict {
        case .shift: "shift"
        case .noShift: "none"
        case .notJudged(let reason): "not judged: " + reasonName(reason)
        }
    }

    /// "1 cycle", "2 cycles".
    static func cycleCount(_ count: Int) -> String {
        count == 1 ? "1 cycle" : "\(count) cycles"
    }

    static func signedInteger(_ value: Int) -> String {
        value > 0 ? "+\(value)" : String(value)
    }

    /// Where the temperature and the calendars disagree, over the cycles with a shift.
    static func disagreementLines(_ cycles: [Shadow.CycleResult]) -> [String] {
        let shifted = cycles.filter { $0.detection.shift != nil }
        guard !shifted.isEmpty else {
            return ["- No cycle with a shift: nothing to compare with the calendar."]
        }
        var lines: [String] = []
        func spread(_ values: [Int], name: String) {
            guard !values.isEmpty else {
                lines.append("- Shift night minus \(name): no cycle has both.")
                return
            }
            let sorted = values.sorted()
            let median: Double = DeterministicStats.median(sorted.map { Double($0) }) ?? 0
            let far: Int = values.filter { abs($0) >= 3 }.count
            let range: String = "\(signedInteger(sorted[0])) … \(signedInteger(sorted[sorted.count - 1]))"
            let head: String = "- Shift night minus \(name): median \(InspectFormat.signed(median, 1)) nights, range \(range) "
            lines.append(head + "(\(cycleCount(values.count))); 3 nights or more apart in \(far).")
        }
        spread(shifted.compactMap(\.productionDisagreement), name: "production's first LUTEAL night")
        spread(shifted.compactMap(\.anchoredDisagreement), name: "the anchored rule's first luteal night")
        func labels(_ comparisons: [Shadow.LabelComparison], name: String) {
            let calendar: Int = comparisons.map(\.calendarLuteal).reduce(0, +)
            let temperature: Int = comparisons.map(\.temperatureLuteal).reduce(0, +)
            let removed: Int = comparisons.map(\.removed).reduce(0, +)
            let added: Int = comparisons.map(\.added).reduce(0, +)
            let head: String = "- LUTEAL on the scored nights of \(cycleCount(comparisons.count)) with a shift, \(name): "
            let counts: String = "calendar \(calendar), temperature \(temperature); "
            lines.append(head + counts + "\(removed) would lose it and \(added) gain it (\(removed + added) flipped).")
        }
        let scored = shifted.map(\.scoredNights).reduce(0, +)
        labels(shifted.compactMap(\.production), name: "production")
        let withAnchoredWindow: [Shadow.LabelComparison] = shifted.compactMap { $0.anchoredLutealStart == nil ? nil : $0.anchored }
        labels(withAnchoredWindow, name: "against the anchored rule where it has a window")
        lines.append("  (\(scored) scored nights in these cycles.)")
        let high: [Double] = shifted.compactMap { cycle in cycle.detection.shift.map { Double(cycle.length - $0.day) } }
        let lag: [Double] = shifted.compactMap { $0.detection.shift.map { Double($0.confirmationDay - $0.day) } }
        if let medianHigh = DeterministicStats.median(high), let low = high.min(), let top = high.max(),
           let medianLag = DeterministicStats.median(lag) {
            let range: String = "\(InspectFormat.number(low, 0))–\(InspectFormat.number(top, 0))"
            let head: String = "- High phase, shift night to the next period: median \(InspectFormat.number(medianHigh, 1)) nights, "
            let known: String = "the step is known a median of \(InspectFormat.number(medianLag, 1)) nights after its first night "
            lines.append(head + "range \(range); " + known + "(labels before that would come from a replay).")
        }
        return lines
    }

    static func amplitudeLines(_ amplitude: Shadow.Amplitude) -> [String] {
        let first = Shadow.troughCycleDays
        let estimate: String = amplitude.estimate.map { InspectFormat.signed($0, 1) + " bpm" } ?? "none"
        let recent: String = amplitude.recent.map { InspectFormat.signed($0, 1) + " bpm" } ?? "—"
        let rule: String = "- Cycle RHR amplitude (sleeping RHR of the last \(Shadow.peakNightsBeforeNextStart) nights before the "
            + "next period minus cycle days \(first.lowerBound)–\(first.upperBound), each cycle centred on its median): "
        let over: String = " over \(cycleCount(amplitude.cyclesUsed)) (the most recent up to \(Shadow.amplitudeRecentCycles)); "
        let latest: String = "the most recent \(Shadow.fallbackCycles): \(recent). State: \(stateName(amplitude.state))."
        var lines: [String] = [rule + estimate + over + latest]
        if !amplitude.curve.isEmpty {
            let bins: [String] = amplitude.curve.map { bin in
                let days: String = bin.lastCycleDay.map { "\(bin.firstCycleDay)–\($0)" } ?? "\(bin.firstCycleDay)+"
                return "\(days) \(InspectFormat.signed(bin.median, 1))"
            }
            let head: String = "- By days since the period started (cycle days, bpm against each cycle's median): "
            lines.append(head + bins.joined(separator: ", ") + ".")
        }
        return lines
    }

    static func stateName(_ state: Shadow.OffsetState) -> String {
        let line = InspectFormat.number(Shadow.nearZeroAmplitude, 1)
        switch state {
        case .notEstablished:
            return "not established (fewer than \(Shadow.fallbackCycles) cycles with an amplitude)"
        case .offset:
            return "an offset would apply (the most recent \(Shadow.fallbackCycles) cycles at \(line) bpm or more)"
        case .noOffset:
            return "fall-back to no offset (the most recent \(Shadow.fallbackCycles) cycles under \(line) bpm)"
        }
    }

    static func counterfactualLines(_ counterfactual: Counterfactual?) -> String {
        guard let counterfactual else {
            return "- Counterfactual: skipped (no profile or no rows, as in section 3)."
        }
        let tiers = counterfactual.tiers
        guard tiers.changedRows > 0 else {
            return "- Counterfactual: no label would move, so no second replay."
        }
        let changes: [String] = tiers.changes.keys.sorted().map { change in
            let before: String = AppleNightShadowSection.tierName(change.production)
            let after: String = AppleNightShadowSection.tierName(change.shadow)
            return "\(before) → \(after) \(tiers.changes[change] ?? 0)"
        }
        let detail: String = changes.isEmpty ? "" : " (" + changes.joined(separator: ", ") + ")"
        let head: String = "- Counterfactual: section 3's replay against a second full replay with the temperature-anchored LUTEAL "
            + "labels (the same profile, seed and calibration budget): "
        let counts: String = "\(tiers.changedRows) rows relabelled; \(tiers.changedDays) of \(tiers.days) days change tier\(detail); "
        return head + counts + "red days \(counterfactual.productionRedDays) → \(counterfactual.shadowRedDays)."
    }
}
