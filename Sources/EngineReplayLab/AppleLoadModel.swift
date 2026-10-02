import Foundation
import ModelEngine

/// 车道 I T33b（裁定 R-P7-I24，预注册见车道 I 计划 T33「T33b 执行口径」）：Apple 口径的白天负荷（手表来源的活动能量，千卡）。
///
/// 负荷 = 100 × exp(0.15 × 当天观测的 strain) × LogNormal(0, 0.25)：活动能量随 WHOOP 的对数刻度 strain 指数上升，个体内乘性噪声。
/// 参数 [L] 是假设（实验室里负荷与 HRV 的关系经潜在 strain 传过来，是假设出来的），不调；那一天手表白天没戴为 nil。
/// 噪声每夜都抽（没戴也抽），所以戴表与否不改其余夜的噪声。随机流 19，与其余流独立。
public enum AppleLoadModel {

    public static let scaleKilocalories: Double = 100
    public static let strainSlope: Double = 0.15
    public static let noiseSD: Double = 0.25

    /// 逐夜的负荷（与 `observations` 一一对应）；`worn(night)` 为假的夜为 nil。
    public static func loads(user: SyntheticUser, observations: [NightObservation], worn: (Int) -> Bool) -> [Double?] {
        var g = SeededGenerator(seed: ReplaySeed.derive(
            population: user.traits.populationSeed, user: user.traits.userIndex, stream: .appleLoad
        ))
        return observations.indices.map { night in
            let noise = g.nextGaussian() * noiseSD
            guard worn(night) else { return nil }
            return scaleKilocalories * exp(strainSlope * observations[night].strain + noise)
        }
    }
}
