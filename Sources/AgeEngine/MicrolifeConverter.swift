import Foundation
import ModelEngine

/// 微生命换算（规格 6.6）。纯函数、确定性；不读时钟、不读日历。
///
/// ```
/// 微生命/天 = −k(age, sex) × Δ_behavior
/// Δ_behavior = Σ r_i · w_i · years_i          （行为项岁当量，已按 b = 0.09 换算；不再二次打折）
/// k(age, sex) = 17,532 × s(age) / (RLE × 365.25)
/// ```
///
/// 校验（规格 6.6、13）：35 岁男 RLE 45 年 → k ≈ 1.07，与 Spiegelhalter 2012 原文 10.9·ln r 一致；
/// 25 岁 ≈ 0.85、45 岁 ≈ 1.2，与原文「基线年龄 ±20%」一致。所以「老 1 岁 ≈ −1 微生命/天」在 35 岁附近成立。
public enum MicrolifeConverter {

    private typealias P = AgeParameters.Microlife

    // MARK: - k

    /// k(age, sex) = 17,532 × s(age) / (RLE × 365.25)。s(age) 用基准年龄的收缩表（`BaselineAgeCalculator.shrinkage`）。
    public static func k(ageYears: Double, sex: Sex, lifeTable: LifeTable) -> Double {
        let rle = lifeTable.remainingLifeExpectancy(sex: sex, ageYears: ageYears)
        let shrinkage = BaselineAgeCalculator.shrinkage(ageYears: ageYears)
        return P.microlivesPerYear * shrinkage / (rle * P.daysPerYear)
    }

    // MARK: - 行为项岁当量（表值，未乘 r·w）

    /// 结算版步数当量：≤ 首点常数（<60 岁 4,000 步 +2.2）、节点间线性、≥ 末点封顶（−2.8）；≥60 岁节点整体平移 −2,000 步。
    public static func stepsYears(steps: Double, ageYears: Double) -> Double {
        precondition(steps.isFinite, "steps 必须是有限数")
        let knots = settlementKnots(ageYears: ageYears)
        return piecewiseLinear(knots, at: steps)
    }

    /// 短睡当量：<6 h +1.3；6–8.5 h 0；>8.5 h 第一版 0（`Sleep.longYears`）。
    public static func sleepYears(totalSleepTime: TimeInterval) -> Double {
        precondition(totalSleepTime.isFinite, "totalSleepTime 必须是有限数")
        if totalSleepTime < P.Sleep.shortThreshold { return P.Sleep.shortYears }
        if totalSleepTime > P.Sleep.longThreshold { return P.Sleep.longYears }
        return 0
    }

    /// Δ_behavior = Σ r_i · w_i · years_i（步数 + 睡眠；久坐 w = 0），缺失项记 0。
    public static func behaviorDeltaYears(
        steps: Double?, totalSleepTime: TimeInterval?, ageYears: Double, retention: RetentionSet
    ) -> Double {
        stepsTermYears(steps: steps, ageYears: ageYears, retention: retention)
            + sleepTermYears(totalSleepTime: totalSleepTime, retention: retention)
    }

    /// 步数项 r·w·years；步数缺失记 0。
    public static func stepsTermYears(steps: Double?, ageYears: Double, retention: RetentionSet) -> Double {
        guard let steps else { return 0 }
        return P.Steps.retention[retention] * P.Steps.weight * stepsYears(steps: steps, ageYears: ageYears)
    }

    /// 睡眠项 r·w·years；TST 缺失记 0。
    public static func sleepTermYears(totalSleepTime: TimeInterval?, retention: RetentionSet) -> Double {
        guard let totalSleepTime else { return 0 }
        return P.Sleep.retention[retention] * P.Sleep.weight * sleepYears(totalSleepTime: totalSleepTime)
    }

    // MARK: - 微生命

    /// −k × Δ，再截断到 ±5（`dailyCap`）。
    public static func microlives(deltaYears: Double, k: Double) -> Double {
        clampToDailyCap(-k * deltaYears)
    }

    /// 单日硬截断 ±5。
    public static func clampToDailyCap(_ microlives: Double) -> Double {
        min(max(microlives, -P.dailyCap), P.dailyCap)
    }

    /// 显示粒度 0.5 微生命，half away from zero（−1.25 → −1.5、1.25 → 1.5、0.74 → 0.5）。
    public static func displayGranule(_ microlives: Double) -> Double {
        (microlives / P.displayGranule).rounded(.toNearestOrAwayFromZero) * P.displayGranule
    }

    // MARK: - 节点

    /// 结算版节点（步数 → 岁当量）：<60 岁原表；≥60 岁每个节点的步数加 `over60Shift`（−2,000）。
    public static func settlementKnots(ageYears: Double) -> [(steps: Double, years: Double)] {
        let shift = ageYears >= P.Steps.over60Age ? P.Steps.over60Shift : 0
        return P.Steps.knots.map { (steps: $0.steps + shift, years: $0.years) }
    }

    /// 画面版节点（规格 10.1）：结算版前面加一点 (0 步, +3.0)，0–首点线性过渡；≥60 岁平移后首点仍为 0。
    public static func sceneKnots(ageYears: Double) -> [(steps: Double, years: Double)] {
        [(steps: 0, years: P.Scene.zeroStepYears)] + settlementKnots(ageYears: ageYears)
    }

    /// 分段线性：首点以下取首点值，末点以上取末点值。
    static func piecewiseLinear(_ knots: [(steps: Double, years: Double)], at x: Double) -> Double {
        let count = knots.count
        guard x > knots[0].steps else { return knots[0].years }
        guard x < knots[count - 1].steps else { return knots[count - 1].years }
        var index = 0
        while index + 1 < count - 1, x >= knots[index + 1].steps {
            index += 1
        }
        let (x0, y0) = knots[index]
        let (x1, y1) = knots[index + 1]
        return y0 + (y1 - y0) * (x - x0) / (x1 - x0)
    }
}
