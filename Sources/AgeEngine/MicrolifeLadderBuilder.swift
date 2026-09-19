import Foundation
import ModelEngine
import VitalsCore

/// 画面版位置阶梯（规格 10.1「位置公式」）：把 k、r、w 与画面节点乘好，交给 SceneEngine 只做插值。
///
/// - `microliveKnots[i] = −k × r_steps × w_steps × years_i`，years 画面版 = [+3.0, +2.2, 0, −1.7, −2.8]
///   对应步数 [0, 4000, 6000, 8000, 10000]（≥60 岁后四点平移 −2,000，首点仍为 0）。
/// - `sleepMicrolives = −k × r_sleep × w_sleep × sleepYears(TST)`；TST 未知（起床到结算之间）按睡够 = 0。
/// - `sleepMinimum` 同式取 <6 h。
/// - 黄金 u（35 岁男示例，任何年龄性别相同）：睡够 0 步 0.234；4,000 步 0.339；6,000 步 0.630；8,000 步 0.855；10,000 步 1.0；短睡 0 步 0。
public enum MicrolifeLadderBuilder {

    private typealias P = AgeParameters.Microlife

    public static func ladder(profile: UserProfile, lifeTable: LifeTable, totalSleepTime: TimeInterval?) -> MicrolifeLadder {
        let age = profile.ageYears
        let k = MicrolifeConverter.k(ageYears: age, sex: profile.sex, lifeTable: lifeTable)
        let stepsFactor = -k * P.Steps.retention.mid * P.Steps.weight
        let sleepFactor = -k * P.Sleep.retention.mid * P.Sleep.weight

        let knots = MicrolifeConverter.sceneKnots(ageYears: age)
        let sleepYears = totalSleepTime.map(MicrolifeConverter.sleepYears(totalSleepTime:)) ?? 0

        return MicrolifeLadder(
            sleepMicrolives: sleepFactor * sleepYears,
            sleepMinimum: sleepFactor * P.Sleep.shortYears,
            stepKnots: knots.map(\.steps),
            microliveKnots: knots.map { stepsFactor * $0.years }
        )
    }
}
