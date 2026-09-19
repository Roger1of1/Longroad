import Foundation
import ModelEngine
import VitalsCore

/// 每日微生命结算与 28 天滚动均值（规格 6.6「换算」「聚合」）。纯函数、确定性。
public enum DailyMicrolifeSettler {

    private typealias P = AgeParameters.Microlife

    // MARK: - 单日结算

    /// 昨日行为项 → 微生命中心值、四角区间、分项、可评估与部分标志。
    ///
    /// 岁当量表是按 b = 0.09 换算的（years = ln(HR)/b），换 b 时整体乘 0.09/b；四角 = r ∈ {low, high} × b ∈ {0.085, 0.10}。
    /// 对每个 b，Δ 在 r 上线性；对每个 r，Δ 在 b 上单调——矩形上的极值必在角上，中心 (r mid, b 0.09) 必在 [min, max] 内。
    public static func settle(
        steps: Double?,
        totalSleepTime: TimeInterval?,
        labels: Set<ContextLabel>,
        profile: UserProfile,
        lifeTable: LifeTable
    ) -> DailyMicrolives {
        let age = profile.ageYears
        let k = MicrolifeConverter.k(ageYears: age, sex: profile.sex, lifeTable: lifeTable)

        let sleepComponent = -k * MicrolifeConverter.sleepTermYears(totalSleepTime: totalSleepTime, retention: .mid)
        let stepsComponent = -k * MicrolifeConverter.stepsTermYears(steps: steps, ageYears: age, retention: .mid)
        let value = MicrolifeConverter.clampToDailyCap(sleepComponent + stepsComponent)

        var corners: [Double] = []
        for retention in [RetentionSet.low, .high] {
            let deltaAtTableB = MicrolifeConverter.behaviorDeltaYears(
                steps: steps, totalSleepTime: totalSleepTime, ageYears: age, retention: retention
            )
            for b in [AgeParameters.Gompertz.bRange.lowerBound, AgeParameters.Gompertz.bRange.upperBound] {
                let delta = deltaAtTableB * AgeParameters.Gompertz.b / b
                corners.append(MicrolifeConverter.microlives(deltaYears: delta, k: k))
            }
        }
        let lower = min(corners.min() ?? value, value)
        let upper = max(corners.max() ?? value, value)

        return DailyMicrolives(
            value: value,
            lower: lower,
            upper: upper,
            sleepComponent: sleepComponent,
            stepsComponent: stepsComponent,
            isEvaluable: labels.isDisjoint(with: P.unevaluableLabels),
            isPartial: steps == nil || totalSleepTime == nil
        )
    }

    // MARK: - 28 天滚动均值

    /// 输入按日期升序、最多 28 条（多于 28 条只取最近 28 条）；只计可评估日；可评估日 ≥ 14 才给均值，否则 nil。
    /// 不做求和（Jensen 不等式），也不补零。
    public static func rollingMean28(_ days: [DailyMicrolives]) -> Double? {
        let window = days.suffix(P.rollingWindowDays)
        let evaluable = window.filter(\.isEvaluable)
        guard evaluable.count >= P.rollingMinimumEvaluable else { return nil }
        let sum = evaluable.reduce(0) { $0 + $1.value }
        return sum / Double(evaluable.count)
    }
}
