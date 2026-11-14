import Foundation
import Insights
import ModelEngine
import VitalsCore

/// The night rows Insights rebuilds its windows from, and a report's two night counts: one rule for every reader that builds rows
/// from the store's records and the engine's stored outputs. The chart series and the readiness explanation
/// (`SeriesInputsAssembler`), a report's night counts at settlement and at a rebuild (`DailyReportAssembler`), and the behaviour
/// days (AppCore's `BehaviorFactsBuilder`) call it. Pure, on the pure packages only, so it builds and is tested on Linux
/// (`InsightsNightRowsTests`); its callers read the store and are macOS only.
///
/// A row carries its night's labels as the engine's later days read them (Insights 1.4.0, engines review E1, 9 November 2026):
/// the row's own labels plus the relabel the engine holds now (`DailyEngineOutput.persistentLabels(relabel:)`, the set
/// `FeatureRow.effectiveLabels(relabel:)` gives on the engine's row). The provisional EXOGENOUS of an R1 night is the engine's
/// label on that night's own day only; Insights adds it exactly where the engine's same-day steps do: the SWC band's step
/// (`BandCalculator.swc28`), the 7-night window of the report for that night (`nightCounts`) and the chart's 7-night line on that
/// day (`MetricSeriesBuilder`). Until Insights 1.3.0 the rows took the outputs' own-day `labels`, so an R1 night that the next
/// night did not confirm stayed out of every rebuilt window for good, while the engine counts it again from the next day on: for
/// up to 28 nights the band, and the typical ranges for nights 7–21 after it, could differ from the ones the engine decided with.
public enum InsightsNightRows {

    /// Each cycle's labels in Insights' rows, from the cycle's last `engineRun` output: `persistentLabels`, the night's labels
    /// without its own day's provisional EXOGENOUS (the relabels are added by index, `rows`).
    public static func labels(_ outputs: [CycleID: DailyEngineOutput]) -> [CycleID: Set<ContextLabel>] {
        outputs.mapValues(\.persistentLabels)
    }

    /// The rows of `cycles` as `FeatureRowBuilder` builds them (all of the store's cycles, so a row's index is the engine's day
    /// index), each with its cycle's labels (`labels(_:)`) plus the engine's current relabel of that index.
    public static func rows(
        cycles: [CycleRecord], mainSleeps: MainSleepIndex, recoveries: [CycleID: RecoveryRecord], appleDailies: [CycleID: AppleDailyRecord],
        outputs: [CycleID: DailyEngineOutput], relabels: [Int: ContextLabel], hardwareChanges: [Date] = []
    ) -> [FeatureRow] {
        let base = FeatureRowBuilder.rows(
            cycles: cycles, mainSleeps: mainSleeps, recoveries: recoveries, appleDailies: appleDailies, labels: labels(outputs),
            hardwareChanges: hardwareChanges
        )
        return base.indices.map { index in relabels[index].map { base[index].adding(labels: [$0]) } ?? base[index] }
    }

    /// The 7-night window looks back this far for cycles: 7 rows, one more day for the jitter of cycle starts across time zones;
    /// an earlier cycle never lands in the last 7 rows.
    static let weekWindowLookback: TimeInterval = TimeInterval(EngineParameters.SWC.rollingWindowCycles + 1) * 86_400

    /// A report's two night counts (`ReportNightCounter`): the valid HRV nights of every cycle up to the target, and the band's
    /// valid nights in the 7-night window ending at the target. The window's rows are built by index as `FeatureRowBuilder` builds
    /// them (a gap between cycles gets placeholder rows) from the cycles that start at most `weekWindowLookback` before the
    /// target, with each cycle's labels (`labels(_:)`, the target's from `output`), keyed by absolute index as
    /// `DailyEngineOutput.dayIndex` is, plus the overrides the engine's 7-night mean read at the target: the engine's current
    /// relabels and the target's own provisional EXOGENOUS when R1 judged it (`EngineRunner.swcOverrides`, step 7). The count is
    /// therefore the number of nights in the engine's 7-night mean. `cycles` may hold cycles after the target (they are left out);
    /// a cycle without an output has no labels.
    public static func nightCounts(
        target: CycleRecord, output: DailyEngineOutput, cycles: [CycleRecord], recoveries: [CycleID: RecoveryRecord],
        outputs: [CycleID: DailyEngineOutput], relabels: [Int: ContextLabel]
    ) -> (validHRVNights: Int, validNightsInWeek: Int) {
        let through = cycles.filter { $0.start <= target.start }
        let hrvNights = ReportNightCounter.validHRVNights(recoveries: through.compactMap { recoveries[$0.cycleID] })
        let windowStart = target.start.addingTimeInterval(-weekWindowLookback)
        let window = through.filter { $0.start >= windowStart }
        var windowOutputs = Dictionary(
            window.compactMap { cycle in outputs[cycle.cycleID].map { (cycle.cycleID, $0) } }, uniquingKeysWith: { _, later in later }
        )
        windowOutputs[target.cycleID] = output
        let rows = FeatureRowBuilder.rows(
            cycles: window, sleeps: [], recoveries: recoveries, appleDailies: [:], labels: labels(windowOutputs)
        )
        let overrides = EngineRunner.swcOverrides(relabels: relabels, at: output.dayIndex, verdict: output.acute)
        let last = rows.count - 1
        let relabeled = rows.enumerated().map { local, row -> FeatureRow in
            guard let label = overrides[output.dayIndex - (last - local)] else { return row }
            return row.adding(labels: [label])
        }
        return (hrvNights, ReportNightCounter.validNightsInWeek(rows: relabeled))
    }
}
