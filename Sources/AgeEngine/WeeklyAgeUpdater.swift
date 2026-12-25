import Foundation

/// 周更器（规格 6.1「每周一更新，UI 冻结到下次更新」）：算中心、区间、各项贡献，推进整数滞后。
///
/// 周更节拍与 ISO 周序号由 Task 11 决定，本包只收 `weekIndex`。`gateIsCalibrating` 是调用方用 `CalibrationGate` 对本周计数
/// 的判定。「解除校准中」是一次性的（规格 6.4、第 14 节冷启动）：已经显示过年龄（`lag.displayedDelta != nil`，`_ageLag`
/// 跨版本保留）的用户锁存为已解除，摘表几周、冬季 VO2 估计稀少让窗内计数跌破门槛也不回到校准中。
/// 生效的校准中 = 门判校准中且从没显示过；此时 `displayedDelta = nil` 且**不推进**滞后状态（`lag` 原样），
/// 解除后第一次周更按「首次显示」立即显示。返回的 `isCalibrating` 是生效值，调用方据它决定体型是否推进。
///
/// Since AgeEngine 3.7.1 there is one state before all of that: **no number** (`BaselineAgeEstimate.Missing`), when cardio fitness or
/// the sleeping heart rate is not counted or there are fewer than 7 scored nights. It holds for everybody, a person who has been
/// shown a number for months included: without a fitness reading the formula gives nearly everyone their own age back. `lag` keeps
/// what was shown last and is not advanced, so the number comes back as it left when the reading does.
///
/// (b 0.09, r mid) 的贡献只算一趟：中心 Δ、区间与持久化的 `contributions` 出自同一份。
public enum WeeklyAgeUpdater {

    public static func update(
        _ lag: inout DisplayLagState,
        inputs: AgeInputs,
        scoredNights: Int,
        gateIsCalibrating: Bool,
        weekIndex: Int
    ) -> BaselineAgeEstimate {
        let contributions = BaselineAgeCalculator.contributions(inputs, b: AgeParameters.Gompertz.b, retention: .mid)
        let delta = BaselineAgeCalculator.center(of: contributions, ageYears: inputs.profile.ageYears)
        let interval = AgeIntervalPropagator.interval(inputs, midContributions: contributions)
        let missing = BaselineAgeEstimate.Missing.first(in: contributions, scoredNights: scoredNights)
        let isCalibrating = missing != nil || (gateIsCalibrating && lag.displayedDelta == nil)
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
            missing: missing,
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
