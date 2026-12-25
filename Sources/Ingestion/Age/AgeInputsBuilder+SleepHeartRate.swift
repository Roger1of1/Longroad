import AgeEngine
import Foundation
import ModelEngine
import VitalsCore

/// The sleeping heart rate a body age is worked out from (AgeEngine 3.7.1, 25 December 2026; the plan of 24 December, 4.3). Pure functions.
///
/// It is the trend level of ModelEngine's filter, as it always was. In the first weeks the trend has nothing to say yet: a night moves
/// it only once the model's covariates have 14 nights behind them (`EngineParameters.Covariates.zScoreMinimumCount`; 14 bedtimes within
/// 28 days for one of them), so up to the 14th night it is the cold-start prior, the same 60 bpm for everybody, and with a watch worn
/// three nights a week it stays that. A first number after a week of nights needs the nights themselves: until the trend has taken in
/// a week of them, their plain mean stands in for it. For twenty simulated people the step from one to the other was 1.5 bpm at most,
/// 0.13 years.
extension AgeInputsBuilder {

    /// In this order:
    /// 1. the trend level, once it has settled (`hasSettledTrend`) and has an observation in the last `sleepRHRStaleAfterRows` rows;
    /// 2. the mean of the nights' own heart rates over the last `sleepRHRStaleAfterRows` days, from a week of nights on
    ///    (`CalibrationExit.firstNumberScoredNights`);
    /// 3. what 3.7.0 took: the trend level as soon as it has one observation, greyed when that is too old, nothing when there is none.
    ///
    /// `outputs` by ascending `dayIndex`; `nights` in any order.
    static func sleepRHRObservation(outputs: [DailyEngineOutput], nights: [FeatureRow], now: Date) -> MetricObservation? {
        let trend = observedLevel(.sleepRHR, outputs: outputs, isSufficient: hasRecentObservation(.sleepRHR, outputs: outputs))
        if let trend, !trend.isStale, hasSettledTrend(.sleepRHR, outputs: outputs) { return trend }
        return meanSleepRHR(nights: nights, now: now) ?? trend
    }

    /// Whether the trend has taken in a week of nights since it last started from nothing: `sleepRHRWarmupNights` observations, counted
    /// back from the latest one to the last gap after which the engine starts a feature again (`coldStartResetMissingDays`).
    static func hasSettledTrend(_ key: FeatureKey, outputs: [DailyEngineOutput]) -> Bool {
        var observations = 0
        var later: Int?
        for output in outputs.reversed() where output.features[key]?.deviationFromLevel != nil {
            if let later, later - output.dayIndex - 1 > EngineParameters.ColdStart.coldStartResetMissingDays { return false }
            later = output.dayIndex
            observations += 1
            if observations >= EngineParameters.FeatureModel.sleepRHRWarmupNights { return true }
        }
        return false
    }

    /// The plain mean of the nights' heart rates over the last `sleepRHRStaleAfterRows` days, with its standard error; nil with fewer
    /// than `CalibrationExit.firstNumberScoredNights` of them. Only nights the filter itself would take (`FeatureFilter`'s own rule):
    /// scored, not after drinks or a vaccine, not while unwell, travelling or at altitude.
    static func meanSleepRHR(nights: [FeatureRow], now: Date) -> MetricObservation? {
        let start = now.addingTimeInterval(-TimeInterval(sleepRHRStaleAfterRows) * 86_400)
        let recent = nights
            .filter { $0.cycleStart >= start && $0.cycleStart <= now }
            .sorted { ($0.cycleStart, $0.cycleID.rawValue) < ($1.cycleStart, $1.cycleID.rawValue) }
        let values: [Double] = recent.compactMap { night in
            guard FeatureFilter.mask(key: .sleepRHR, labels: night.labels, cusumFrozen: false) != UpdateMask.none,
                  let value = FeatureFilter.observationValue(key: .sleepRHR, row: night), value.isFinite else { return nil }
            return value
        }
        guard values.count >= AgeParameters.Display.CalibrationExit.firstNumberScoredNights,
              let mean = DeterministicStats.mean(values), let sd = DeterministicStats.sampleSD(values) else { return nil }
        return MetricObservation(value: mean, posteriorSD: sd / Double(values.count).squareRoot())
    }

    /// The stored cycles as rows, for their nights' heart rates. A night's labels are those its engine output ran with; none without one.
    static func nights(
        cycles: [CycleRecord], recoveries: [CycleID: RecoveryRecord], outputs: [DailyEngineOutput]
    ) -> [FeatureRow] {
        let labels = Dictionary(outputs.map { ($0.cycleID, $0.labels) }, uniquingKeysWith: { _, latest in latest })
        return cycles.map { cycle in
            FeatureRow(cycle: cycle, mainSleep: nil, recovery: recoveries[cycle.cycleID], labels: labels[cycle.cycleID] ?? [])
        }
    }
}
