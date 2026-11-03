import AgeEngine
import Foundation
import ModelEngine
import VitalsCore

/// Section 16, "Unlabelled level shifts in shadow (RD-2)" (research report of 1 November 2026, recommendation 37, lane b; the
/// detector is `ModelEngine.LevelShiftShadow`, the design note `docs/plans/2026-11-02-rd2-changepoint-shadow.md`; Roger asked for
/// the section on 3 November 2026). It runs the shadow over section 3's rows exactly as the note declares: the declared settings,
/// the clean-night rule with the labels the engine had on each night (section 3's replay, `DailyEngineOutput.labels`: the row's
/// labels, R1's same-night EXOGENOUS and the relabels known by then, as the replay lab reads `DayTrace.labels`), and the restarts
/// at the labelled resets the rows carry. Per series it reports the nights used and skipped, the restarts and the alarms; beside
/// each alarm, what production did in the 56 nights after it (the tier production showed and its changes, the long-term layer's
/// reports), all from section 3's replay, so nothing is replayed again. Shadow only: nothing here reaches the app. It prints no
/// physiological value: dates, counts, directions, sizes in SDs and probabilities.
enum LevelShiftShadowSection {

    static let title = "## 16. Unlabelled level shifts in shadow (RD-2)"

    typealias Shadow = LevelShiftShadow

    /// The window beside each alarm, in rows after the alarm night: the long-term layer's 8-week window (spec 7.2), which is also
    /// the alarm's oldest change age and the replay lab's transition window (section 41).
    static let productionWindowNights: Int = EngineParameters.LongTerm.cumulativeWindowDays

    /// What production had on each row, from section 3's replay: the engine's effective labels (the shadow's clean-night rule
    /// reads them), the tier production showed (`StatusItem.tier(output:isScored:)`, the sustained tier of section 3) and the
    /// long-term layer's reports.
    struct Inputs: Equatable {
        let rows: [FeatureRow]
        let labels: [Set<ContextLabel>]
        let tiers: [StatusTier?]
        let findings: [[LongTermFinding]]

        init(rows: [FeatureRow], labels: [Set<ContextLabel>], tiers: [StatusTier?], findings: [[LongTermFinding]]) {
            self.rows = rows
            self.labels = labels
            self.tiers = tiers
            self.findings = findings
        }

        /// From a replay: `outputs[t]` is row t's (the shorter of the two sets the length).
        init(rows: [FeatureRow], outputs: [DailyEngineOutput]) {
            let count: Int = min(rows.count, outputs.count)
            let used: [FeatureRow] = Array(rows.prefix(count))
            let days: [DailyEngineOutput] = Array(outputs.prefix(count))
            self.rows = used
            labels = days.map(\.labels)
            tiers = zip(used, days).map { row, output in StatusItem.tier(output: output, isScored: row.isScored) }
            findings = days.map(\.longTermFindings)
        }

        /// Row t's effective labels; the row's own when none is given (as `LevelShiftShadow.run`).
        func labels(at t: Int) -> Set<ContextLabel> {
            labels.indices.contains(t) ? labels[t] : rows[t].labels
        }

        func tier(at t: Int) -> StatusTier? {
            tiers.indices.contains(t) ? tiers[t] : nil
        }

        func findings(at t: Int) -> [LongTermFinding] {
            findings.indices.contains(t) ? findings[t] : []
        }
    }

    /// Why a series (re)started on a row, derived from the rows as `LevelShiftShadow`'s restarts are declared.
    enum RestartReason: Equatable {
        case firstRow
        case hardwareChange
        case constructSwitch
        /// More than `restartAfterRowsWithoutData` rows without a clean night: the gap's length in rows.
        case gap(rows: Int)
        case constructSwitchAfterGap(rows: Int)
    }

    struct Restart: Equatable {
        let day: Int
        let reason: RestartReason
    }

    /// One series over the whole store.
    struct SeriesSummary: Equatable {
        let series: Shadow.Series
        let rows: Int
        /// Clean nights, the nights the detector read (in warm-ups or while running).
        let used: Int
        let constructs: [Shadow.Construct: Int]
        let warmUpNights: Int
        /// Rows on which the detector was running (the replay lab's measure of exposure).
        let runningRows: Int
        /// Rows not used: without a value, with one but not scored or calibrating, with one but a skipped label.
        let noValue: Int
        let notEligible: Int
        let labelled: Int
        /// The skipped labels on the labelled nights (a night can carry two).
        let labelCounts: [ContextLabel: Int]
        let restarts: [Restart]
        let alarms: Int
        /// Clean nights of the warm-up the store ends in (nil: the store ends running).
        let warmingUp: Int?
        /// The first running row after the last restart (nil: not running since).
        let runningSince: Int?

        var notUsed: Int { noValue + notEligible + labelled }
    }

    /// A report of the long-term layer on the alarm's feature.
    struct Report: Equatable {
        let day: Int
        let rise: Bool
        let yearOverYear: Bool
    }

    /// A change of the tier production showed (nights without a tier skipped, as section 3 counts them).
    struct TierChange: Equatable {
        let day: Int
        let from: StatusTier
        let to: StatusTier
    }

    /// What production did beside one alarm.
    struct Production: Equatable {
        /// The long-term layer's feature for the alarm's series; nil for ln SDNN, which the layer does not read.
        let key: FeatureKey?
        let tierWhenFired: StatusTier?
        /// Rows after the alarm night in the store, at most `productionWindowNights`.
        let nightsAfter: Int
        let tierChanges: [TierChange]
        /// The long-term layer's reports on `key` from the change start through the alarm night, and in the nights after.
        let reportsBefore: [Report]
        let reportsAfter: [Report]
    }

    struct AlarmRow: Equatable {
        let alarm: Shadow.Alarm
        let production: Production

        /// Δ in SDs of the reference nights (|Δ| ≥ 0.5 by the alarm rule).
        var sizeInSDs: Double { alarm.shift / alarm.scale }
    }

    struct Evaluation: Equatable {
        let result: Shadow.Result
        let series: [SeriesSummary]
        let alarms: [AlarmRow]
        /// Production's tier changes over the whole store and the nights with a tier, for comparison.
        let tierFlips: Int
        let tieredNights: Int
    }

    // MARK: - Evaluation

    /// The shadow over `inputs` with the declared settings, and production beside each alarm.
    static func evaluate(_ inputs: Inputs) -> Evaluation {
        let result: Shadow.Result = Shadow.run(rows: inputs.rows, labels: inputs.labels, settings: .declared)
        let series: [SeriesSummary] = Shadow.Series.allCases.map { series in
            summary(series, nights: result.nights[series] ?? [], inputs: inputs)
        }
        let alarms: [AlarmRow] = result.alarms.map { alarm in
            AlarmRow(alarm: alarm, production: production(for: alarm, inputs: inputs))
        }
        let stability = StatusTierStability(tiers: inputs.tiers)
        let tiered: Int = inputs.tiers.compactMap { $0 }.count
        return Evaluation(result: result, series: series, alarms: alarms, tierFlips: stability.flips, tieredNights: tiered)
    }

    /// The value a row has for a series before the clean-night rule (as `LevelShiftShadow.cleanValue` reads it).
    static func value(of row: FeatureRow, series: Shadow.Series) -> Double? {
        switch series {
        case .sleepingRHR:
            return row.sleepRHR.flatMap { $0.isFinite ? $0 : nil }
        case .nightlyHRV:
            if let value = row.lnRMSSD, value.isFinite { return value }
            return row.lnSDNN.flatMap { $0.isFinite ? $0 : nil }
        }
    }

    static func summary(_ series: Shadow.Series, nights: [Shadow.Night], inputs: Inputs) -> SeriesSummary {
        let skipped: Set<ContextLabel> = Shadow.Settings.declared.skippedLabels
        var noValue = 0
        var notEligible = 0
        var labelled = 0
        var labelCounts: [ContextLabel: Int] = [:]
        for (t, row) in inputs.rows.enumerated() {
            guard value(of: row, series: series) != nil else {
                noValue += 1
                continue
            }
            guard row.isDetectorEligible else {
                notEligible += 1
                continue
            }
            let hit: Set<ContextLabel> = inputs.labels(at: t).intersection(skipped)
            if !hit.isEmpty {
                labelled += 1
                for label in hit { labelCounts[label, default: 0] += 1 }
            }
        }
        var constructs: [Shadow.Construct: Int] = [:]
        var warmUp = 0
        for night in nights where night.value != nil {
            if let construct = night.construct { constructs[construct, default: 0] += 1 }
            if night.status == .warmingUp { warmUp += 1 }
        }
        let restarts: [Restart] = restarts(nights, rows: inputs.rows)
        let lastRestart: Int = restarts.last?.day ?? 0
        let current: [Shadow.Night] = nights.filter { $0.day >= lastRestart }
        let warmUpTarget: Int = Shadow.Settings.declared.warmUpNights
        let currentClean: Int = current.filter { $0.value != nil }.count
        let endsWarmingUp: Bool = current.last?.status == .warmingUp && currentClean < warmUpTarget
        return SeriesSummary(
            series: series, rows: inputs.rows.count, used: nights.filter { $0.value != nil }.count, constructs: constructs,
            warmUpNights: warmUp, runningRows: nights.filter { $0.status == .running }.count, noValue: noValue,
            notEligible: notEligible, labelled: labelled, labelCounts: labelCounts, restarts: restarts,
            alarms: nights.compactMap(\.alarm).count, warmingUp: endsWarmingUp ? currentClean : nil,
            runningSince: current.first { $0.status == .running }?.day
        )
    }

    /// The rows on which a series restarted, with the reason the design note gives for each: the first row, a row with
    /// `hardwareChanged`, a switch of HRV construct between clean nights, a clean night after more than 60 rows without one.
    static func restarts(_ nights: [Shadow.Night], rows: [FeatureRow]) -> [Restart] {
        let longGap: Int = Shadow.Settings.declared.restartAfterRowsWithoutData
        var result: [Restart] = []
        var lastClean: Shadow.Night?
        for night in nights {
            if night.restarted {
                let reason: RestartReason
                if result.isEmpty {
                    reason = .firstRow
                } else if rows.indices.contains(night.day), rows[night.day].hardwareChanged {
                    reason = .hardwareChange
                } else if let previous = lastClean {
                    let gap: Int = night.day - previous.day - 1
                    let switched: Bool = previous.construct != night.construct
                    if switched {
                        reason = gap > longGap ? .constructSwitchAfterGap(rows: gap) : .constructSwitch
                    } else {
                        reason = .gap(rows: gap)
                    }
                } else {
                    // A restart with no clean night since the previous one can only be a hardware change.
                    reason = .hardwareChange
                }
                result.append(Restart(day: night.day, reason: reason))
                lastClean = nil
            }
            if night.value != nil { lastClean = night }
        }
        return result
    }

    /// Production beside `alarm`: the tier on the alarm night and its changes in the `productionWindowNights` rows after it, and
    /// the long-term layer's reports on the alarm's feature from the change start through the alarm night and in those rows.
    static func production(for alarm: Shadow.Alarm, inputs: Inputs) -> Production {
        let key: FeatureKey?
        switch alarm.construct {
        case .sleepingRHR: key = .sleepRHR
        case .lnRMSSD: key = .lnRMSSD
        case .lnSDNN: key = nil
        }
        let count: Int = inputs.rows.count
        let first: Int = min(alarm.day + 1, count)
        let after: Range<Int> = first..<min(count, alarm.day + 1 + productionWindowNights)
        var last: StatusTier? = stride(from: min(alarm.day, count - 1), through: 0, by: -1).lazy.compactMap { inputs.tier(at: $0) }.first
        var changes: [TierChange] = []
        for t in after {
            guard let tier = inputs.tier(at: t) else { continue }
            if let previous = last, previous != tier {
                changes.append(TierChange(day: t, from: previous, to: tier))
            }
            last = tier
        }
        func reports(_ range: Range<Int>) -> [Report] {
            guard let key else { return [] }
            return range.flatMap { t -> [Report] in
                inputs.findings(at: t).filter { $0.key == key }.map { finding in
                    Report(day: t, rise: finding.cumulativeChange > 0, yearOverYear: finding.kind == .yearOverYear)
                }
            }
        }
        let start: Int = min(max(0, alarm.changeStart), first)
        return Production(
            key: key, tierWhenFired: inputs.tier(at: alarm.day), nightsAfter: after.count, tierChanges: changes,
            reportsBefore: reports(start..<first), reportsAfter: reports(after)
        )
    }

    // MARK: - Rendering

    static func render(_ analysis: InspectAnalysis) -> String {
        render(rows: analysis.rows, outputs: analysis.outputs)
    }

    /// The section for section 3's rows and replay (`outputs` nil: no replay, so no labels the engine had).
    static func render(rows: [FeatureRow], outputs: [DailyEngineOutput]?) -> String {
        var lines: [String] = introLines
        guard !rows.isEmpty else {
            lines.append("No nights in the store.")
            return lines.joined(separator: "\n")
        }
        guard let outputs else {
            lines.append(
                "Skipped: no profile, so no replay (as in section 3), and the detector reads the labels the engine had on each night. "
                    + "Give `--sex` and `--age`."
            )
            return lines.joined(separator: "\n")
        }
        let inputs = Inputs(rows: rows, outputs: outputs)
        return (lines + bodyLines(evaluate(inputs), rows: inputs.rows)).joined(separator: "\n")
    }

    static var introLines: [String] {
        let note: String = "design note `docs/plans/2026-11-02-rd2-changepoint-shadow.md`"
        let what: String = "Shadow only (`\(Shadow.method)`; research RD-2, \(note)): Adams & MacKay's online changepoint detector "
            + "on sleeping RHR and the HRV the slope reads, with the note's settings, over section 3's rows and the labels the engine "
            + "had on each night. "
        let read: String = "How to read it: an alarm is a shadow; nothing changed for the person, because nothing in the engine "
            + "or the app reads it. It says that a lasting change of at least half an SD in that series probably began near its "
            + "change start. With no change at all the replay lab raised about one such alarm per person-year (section 41), so one "
            + "alarm alone is not a finding; the production columns show whether the engine moved anyway."
        return [title, "", what + read, ""]
    }

    static var settingsLine: String {
        let s = Shadow.Settings.declared
        let labels: String = ContextLabel.allCases.filter { s.skippedLabels.contains($0) }.map(\.rawValue).joined(separator: ", ")
        let model: String = "The settings: hazard 1/\(InspectFormat.number(s.expectedSegmentNights, 0)), a warm-up of "
            + "\(s.warmUpNights) clean nights after each (re)start, at most \(s.maximumHypotheses) hypotheses. "
        let alarm: String = "An alarm: P(a change \(s.minimumChangeAge)–\(s.maximumChangeAge) nights ago) ≥ "
            + "\(InspectFormat.number(s.probabilityThreshold, 1)), at least \(s.minimumSegmentNights) clean nights from the change "
            + "start and \(s.referenceMinimumNights) in the \(s.referenceWindowRows) rows before it, |shift| ≥ "
            + "\(InspectFormat.number(s.minimumShiftInSDs, 1)) SD of those, held on \(s.holdNights) clean nights, one per change. "
        let restart: String = "Restarts at a hardware change, a switch between ln RMSSD and ln SDNN, and a clean night after more "
            + "than \(s.restartAfterRowsWithoutData) rows without one. "
        let clean: String = "A clean night is scored, not calibrating, has the value, and carries none of \(labels)."
        return model + alarm + restart + clean
    }

    static func bodyLines(_ evaluation: Evaluation, rows: [FeatureRow]) -> [String] {
        var lines: [String] = [settingsLine, ""]
        lines.append(contentsOf: evaluation.series.map { seriesLine($0, rows: rows) })
        lines.append("")
        guard !evaluation.alarms.isEmpty else {
            let running: Bool = evaluation.series.contains { $0.runningRows > 0 }
            lines.append(running ? "No alarm." : "No alarm: the detectors are still warming up.")
            return lines
        }
        let window: Int = productionWindowNights
        let dates: String = "Alarms. Dates are nights as section 3 dates them; in brackets the alarm's row and the nights from the "
            + "change start to the alarm. The size is in SDs of the clean nights in the "
            + "\(Shadow.Settings.declared.referenceWindowRows) rows before the change start. "
        let production: String = "Production's columns: the tier on the alarm night and its changes in the \(window) nights after "
            + "it (fewer when the store ends sooner), and the long-term layer's reports on the same feature from the change start to "
            + "the alarm and in those \(window) nights."
        lines.append(dates + production)
        lines.append("")
        lines.append(alarmTable(evaluation.alarms, rows: rows).render())
        lines.append("")
        lines.append(comparisonLine(evaluation))
        return lines
    }

    static func seriesLine(_ summary: SeriesSummary, rows: [FeatureRow]) -> String {
        let name: String
        switch summary.series {
        case .sleepingRHR:
            name = "Sleeping RHR"
        case .nightlyHRV:
            let kinds: [String] = [Shadow.Construct.lnRMSSD, .lnSDNN].compactMap { construct in
                summary.constructs[construct].map { "\(constructName(construct)) \($0)" }
            }
            name = "HRV the slope reads" + (kinds.isEmpty ? "" : " (" + kinds.joined(separator: ", ") + ")")
        }
        let used: String = "\(summary.rows) rows, \(nights(summary.used)) used (\(summary.warmUpNights) in warm-ups, "
            + "\(summary.used - summary.warmUpNights) while running)"
        let labels: [String] = ContextLabel.allCases.compactMap { label in
            summary.labelCounts[label].map { "\(label.rawValue) \($0)" }
        }
        let labelDetail: String = labels.isEmpty ? "" : " (" + labels.joined(separator: ", ") + ")"
        let notUsed: String = "; not used \(summary.notUsed): no value \(summary.noValue), not scored or calibrating "
            + "\(summary.notEligible), a skipped label \(summary.labelled)\(labelDetail)"
        let restarts: String = ". Restarts: " + summary.restarts.map { restart in
            "\(night(restart.day, in: rows)) \(reasonName(restart.reason))"
        }.joined(separator: "; ")
        return "- \(name): " + used + notUsed + restarts + ". " + statusText(summary, rows: rows)
    }

    static func statusText(_ summary: SeriesSummary, rows: [FeatureRow]) -> String {
        let running: String
        if summary.runningRows == 0 {
            running = "Never running, so no alarm could fire."
        } else {
            let perYear: Double = Double(summary.alarms) * 365.25 / Double(summary.runningRows)
            let caveat: String = summary.runningRows < 365 ? "; under a year, an order of magnitude only" : ""
            let alarms: String = summary.alarms == 1 ? "1 alarm" : "\(summary.alarms) alarms"
            running = "Running \(summary.runningRows) rows: \(alarms) (\(InspectFormat.number(perYear, 2)) per year of running "
                + "rows\(caveat))."
        }
        if let warmingUp = summary.warmingUp {
            let since: String = summary.restarts.last.map { night($0.day, in: rows) } ?? "—"
            return running + " Now warming up: \(warmingUp) of \(Shadow.Settings.declared.warmUpNights) clean nights since "
                + "\(since); nothing to report until then."
        }
        if let since = summary.runningSince {
            return running + " Running since \(night(since, in: rows))."
        }
        return running
    }

    static func alarmTable(_ alarms: [AlarmRow], rows: [FeatureRow]) -> MarkdownTable {
        var table = MarkdownTable([
            "#", "Series", "Fired (row)", "Direction", "Change start (nights before)", "Size SD", "p", "Tier when fired",
            "Nights after", "Tier changes after", "Long-term, change start to fired", "Long-term, after",
        ])
        for (index, row) in alarms.enumerated() {
            table.append(cells(index: index, row: row, rows: rows))
        }
        return table
    }

    /// One table row, in `alarmTable`'s column order.
    static func cells(index: Int, row: AlarmRow, rows: [FeatureRow]) -> [String] {
        let alarm: Shadow.Alarm = row.alarm
        let production: Production = row.production
        let series: String = alarm.series == .sleepingRHR ? "sleeping RHR" : "HRV (\(constructName(alarm.construct)))"
        let fired: String = "\(night(alarm.day, in: rows)) (\(alarm.day))"
        let start: String = "\(night(alarm.changeStart, in: rows)) (\(alarm.day - alarm.changeStart))"
        let after: String = production.nightsAfter == productionWindowNights
            ? String(productionWindowNights) : "\(production.nightsAfter) of \(productionWindowNights)"
        return [
            String(index + 1), series, fired, alarm.isRise ? "rise" : "fall", start, InspectFormat.signed(row.sizeInSDs, 1),
            InspectFormat.number(alarm.probability, 2), EngineReplaySection.tierName(production.tierWhenFired), after,
            tierChangesText(production.tierChanges, rows: rows), reportsText(production.reportsBefore, key: production.key, rows: rows),
            reportsText(production.reportsAfter, key: production.key, rows: rows),
        ]
    }

    /// At most this many tier changes are listed in a cell; the rest are counted.
    static let listedTierChanges = 5

    static func tierChangesText(_ changes: [TierChange], rows: [FeatureRow]) -> String {
        guard !changes.isEmpty else { return "none" }
        let listed: [String] = changes.prefix(listedTierChanges).map { change in
            "\(EngineReplaySection.tierName(change.from)) → \(EngineReplaySection.tierName(change.to)) \(night(change.day, in: rows))"
        }
        let more: String = changes.count > listedTierChanges ? ", and \(changes.count - listedTierChanges) more" : ""
        return "\(changes.count): " + listed.joined(separator: ", ") + more
    }

    static func reportsText(_ reports: [Report], key: FeatureKey?, rows: [FeatureRow]) -> String {
        guard key != nil else { return "not read (ln SDNN)" }
        guard !reports.isEmpty else { return "none" }
        return reports.map { report in
            (report.rise ? "rise " : "fall ") + night(report.day, in: rows) + (report.yearOverYear ? " (year over year)" : "")
        }.joined(separator: ", ")
    }

    static func comparisonLine(_ evaluation: Evaluation) -> String {
        let window: Int = productionWindowNights
        let rate: String = evaluation.tieredNights > 0
            ? InspectFormat.number(Double(evaluation.tierFlips) * Double(window) / Double(evaluation.tieredNights), 1) : "—"
        return "- For comparison: production's tier changed \(evaluation.tierFlips) times over the \(evaluation.tieredNights) "
            + "nights with a tier (\(rate) per \(window) nights; nights without a tier skipped, as in section 3)."
    }

    static func reasonName(_ reason: RestartReason) -> String {
        switch reason {
        case .firstRow: "the first row"
        case .hardwareChange: "a hardware change"
        case .constructSwitch: "a switch of HRV construct"
        case .gap(let rows): "after \(rows) rows without a clean night"
        case .constructSwitchAfterGap(let rows): "a switch of HRV construct after \(rows) rows without a clean night"
        }
    }

    static func constructName(_ construct: Shadow.Construct) -> String {
        switch construct {
        case .sleepingRHR: "sleeping RHR"
        case .lnRMSSD: "ln RMSSD"
        case .lnSDNN: "ln SDNN"
        }
    }

    /// "1 clean night", "2 clean nights".
    static func nights(_ count: Int) -> String {
        count == 1 ? "1 clean night" : "\(count) clean nights"
    }

    /// The night of row `row` as section 3 dates it (the local date 12 hours before the cycle start).
    static func night(_ row: Int, in rows: [FeatureRow]) -> String {
        guard rows.indices.contains(row) else { return "row \(row)" }
        return InspectFormat.date(rows[row].cycleStart.addingTimeInterval(-12 * 3_600), offset: rows[row].timezoneOffset)
    }
}
