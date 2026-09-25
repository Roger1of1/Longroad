import Foundation
import ModelEngine
import VitalsCore

/// 每日微生命结算（规格 6.6「换算」）。纯函数、确定性。
///
/// 规格 6.6「聚合」的 28 天滚动均值还没有消费方：接线时按日窗（dayIndex）过滤可评估日，而不是取最后 28 条——
/// 缺结算的日子会让「最后 28 条」跨出 28 个日历日。
public enum DailyMicrolifeSettler {

    private typealias P = AgeParameters.Microlife

    // MARK: - 单日结算

    /// 阶段 7 Task 7（AgeEngine 3.5.0，裁定 R-P7-33）：步数项读「活动步数」`activity.total`（步数 + 非步数锻炼的净当量；轮椅使用者是推动 + 净当量），
    /// 与动作触发 2 的表岁当量同一个数。`activity` 为 nil 或 `total` 为 nil → 步数项缺失（`isPartial`）。没有可折锻炼的日子 `total == steps`，
    /// 与只传步数逐位相同。
    public static func settle(
        activity: ActivityEquivalents?,
        totalSleepTime: TimeInterval?,
        labels: Set<ContextLabel>,
        profile: UserProfile,
        lifeTable: LifeTable
    ) -> DailyMicrolives {
        settle(steps: activity?.total, totalSleepTime: totalSleepTime, labels: labels, profile: profile, lifeTable: lifeTable)
    }

    /// 昨日行为项 → 微生命中心值、四角区间、分项、可评估与部分标志。`steps` 是步数项的输入（3.5.0 起调用方传活动步数，见上）。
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
}
