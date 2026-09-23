import Foundation

/// 周更器（规格 6.1「每周一更新，UI 冻结到下次更新」）：算中心、区间、各项贡献，推进整数滞后。
///
/// 周更节拍与 ISO 周序号由 Task 11 决定，本包只收 `weekIndex`。`isCalibrating` 由调用方用 `CalibrationGate` 算好传入：
/// 校准中时 `displayedDelta = nil` 且**不推进**滞后状态（`lag` 原样），解除后第一次周更按「首次显示」立即显示。
///
/// (b 0.09, r mid) 的贡献只算一趟：中心 Δ、区间（中心与统计项）与持久化的 `contributions` 出自同一份。
public enum WeeklyAgeUpdater {

    public static func update(
        _ lag: inout DisplayLagState,
        inputs: AgeInputs,
        isCalibrating: Bool,
        weekIndex: Int
    ) -> BaselineAgeEstimate {
        let contributions = BaselineAgeCalculator.contributions(inputs, b: AgeParameters.Gompertz.b, retention: .mid)
        let delta = BaselineAgeCalculator.center(of: contributions, ageYears: inputs.profile.ageYears)
        let interval = AgeIntervalPropagator.interval(inputs, midContributions: contributions)
        let displayed: Int?
        if isCalibrating {
            displayed = nil
        } else {
            displayed = IntegerLag.update(&lag, delta: delta, levels: levels(from: inputs), weekIndex: weekIndex)
        }
        return BaselineAgeEstimate(
            delta: delta,
            interval: interval,
            displayedDelta: displayed,
            isCalibrating: isCalibrating,
            contributions: contributions,
            weekIndex: weekIndex
        )
    }

    /// MDC95 比较用的各指标水平：字典里每个观测的原值（含 stale——它不变化，比较无害；刷新后的大跳正是该立即改显示的变化）。
    static func levels(from inputs: AgeInputs) -> [AgeMetric: Double] {
        var levels: [AgeMetric: Double] = [:]
        for metric in AgeMetric.allCases {
            if let observation = inputs.metrics[metric] {
                levels[metric] = observation.value
            }
        }
        return levels
    }
}
