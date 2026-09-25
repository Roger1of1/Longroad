import Foundation
import ModelEngine

/// 早上的「现在感觉怎样」打卡（阶段 7 Task 2，计划「感觉打卡」）：夜 n 之后的那个早上。**产品假设**，只供 B4 的一致率与 B6 的结局
/// 测试用，不作任何参数的依据。
///
/// 40% 的早上打卡；feel = clamp(round(3 + ℓ), 1, 5)，ℓ = −0.8 × (睡眠欠债小时 / 2) − 0.6 × (前夜杯数 / 2) − 1.2 × [感染簇内] + N(0, 0.8)。
/// 睡眠欠债 = max(0, 睡眠需求 − 当夜 TST)，睡眠需求取 `RecordAssembler` 写给 WHOOP 记录的同一个数（均值 + 30 分钟）。
///
/// 取数：`ReplaySeed.Stream.checkIn` 一条流，每夜恰好 2 个数（与场景无关，空跑与注入跑逐夜成对）。阶段 6 人群为空。
public enum FeelCheckInModel {

    public static let morningShare = 0.4
    public static let noiseSD = 0.8
    static let sleepDebtWeight = 0.8
    static let drinkWeight = 0.6
    static let infectionWeight = 1.2

    /// 逐夜（之后那个早上）的打卡；nil = 那天早上没打。`observations` 与 `effects` 属于同一场景。
    public static func checkIns(user: SyntheticUser, observations: [NightObservation], effects: [InjectedEffect]) -> [Int?] {
        guard user.traits.population == .phase7 else { return [] }
        var g = SeededGenerator(seed: ReplaySeed.derive(
            population: user.traits.populationSeed, user: user.traits.userIndex, stream: .checkIn
        ))
        let need = user.traits.sleep.totalSleepMean + 30
        return user.nights.indices.map { night in
            let u = g.nextUnitOpen()
            let z = g.nextGaussian()
            guard u < morningShare, observations.indices.contains(night) else { return nil }
            let debtHours = max(0, need - observations[night].totalSleepMinutes) / 60
            let drinks = Double(user.nights[night].drinks)
            let ill = EffectLoad(effects: effects, night: night).infectionShape > 0 ? 1.0 : 0
            let latent = -sleepDebtWeight * debtHours / 2 - drinkWeight * drinks / 2 - infectionWeight * ill + noiseSD * z
            return min(5, max(1, Int((3 + latent).rounded())))
        }
    }
}
