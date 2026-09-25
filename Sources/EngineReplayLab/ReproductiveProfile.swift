import Foundation
import ModelEngine

/// 一名女性的生殖档案（阶段 7 Task 1）：避孕方式、登记行为与 Bull 2019 水平的个人周期参数。只在 `phase7` 人群里有，
/// 全部来自 `ReplaySeed.Stream.reproductive` 一条流（取数次数与结果无关）。
///
/// 构成（计划 Task 1；比例是裁定值，量级取自美国育龄女性的避孕使用调查——口服、贴片、环、植入、注射合计约四分之一，
/// 宫内节育器约一成、铜与激素各半）：
/// - 25% 激素避孕（口服 / 贴片 / 环 / 植入 / 注射）：没有排卵、没有黄体生理；每 28 天一次撤退性出血，有记录者照样登记为「经期」。
/// - 5% 铜宫内节育器：自然周期。
/// - 5% 激素宫内节育器：自然周期，但约一半周期无排卵（左炔诺孕酮 IUS 使用第一年约 50% 的周期无排卵；弱，裁定值）。
/// - 其余 65% 自然周期。
///
/// Bull 周期参数（Bull 2019，npj Digit Med 2:83，61 万个周期：黄体期 12.4 ± 2.4 天、卵泡期 16.9 ± 5.3 天——这是含人间变异的总 SD；
/// 个体内区间是**裁定值，弱**）：每人黄体期均值 μ_L ~ U(11, 14)、周期均长 μ_F + μ_L ~ U(26, 32)，个体内 σ_F ~ U(1.5, 5.0)、σ_L ~ U(0.8, 2.0)。
/// 周期长度的个体内变异主要来自卵泡期（σ_F 的区间约为 σ_L 的 2–2.5 倍）。
public struct ReproductiveProfile: Sendable, Equatable {

    public enum Kind: String, Sendable, CaseIterable {
        case natural
        case hormonalContraception
        case intrauterineCopper
        case intrauterineHormonal
    }

    public let kind: Kind
    public let logging: LoggingBehavior
    /// 个人卵泡期均值 μ_F，天。
    public let meanFollicularDays: Double
    /// 个人黄体期均值 μ_L，天。
    public let meanLutealDays: Double
    /// 个体内卵泡期 SD σ_F，天。
    public let follicularSD: Double
    /// 个体内黄体期 SD σ_L，天。
    public let lutealSD: Double

    public init(
        kind: Kind, logging: LoggingBehavior, meanFollicularDays: Double, meanLutealDays: Double,
        follicularSD: Double, lutealSD: Double
    ) {
        self.kind = kind
        self.logging = logging
        self.meanFollicularDays = meanFollicularDays
        self.meanLutealDays = meanLutealDays
        self.follicularSD = follicularSD
        self.lutealSD = lutealSD
    }

    /// 有周期生理（排卵与黄体期）；激素避孕没有。
    public var hasCyclePhysiology: Bool { kind != .hormonalContraception }

    /// 一个周期无排卵的概率：Bull 2019 口径约 5%；激素宫内节育器约 50%（裁定值，弱）；激素避孕恒无排卵（此值不用）。
    public var anovulatoryProbability: Double {
        switch kind {
        case .natural, .intrauterineCopper: Self.naturalAnovulatoryProbability
        case .intrauterineHormonal: Self.hormonalIUDAnovulatoryProbability
        case .hormonalContraception: 1
        }
    }

    /// 个人平均周期长度（天）；激素避孕为撤退性出血的间隔。
    public var meanCycleDays: Double {
        hasCyclePhysiology ? meanFollicularDays + meanLutealDays : Double(Self.withdrawalIntervalDays)
    }

    // MARK: - 常量（计划 Task 1）

    public static let hormonalContraceptionShare = 0.25
    public static let copperIUDShare = 0.05
    public static let hormonalIUDShare = 0.05
    static let naturalAnovulatoryProbability = 0.05
    static let hormonalIUDAnovulatoryProbability = 0.5
    /// 激素避孕的撤退性出血间隔（21 天用药 + 7 天停药的常规方案）。
    public static let withdrawalIntervalDays = 28
    static let meanLutealRange = 11.0..<14.0
    static let meanCycleRange = 26.0..<32.0
    static let follicularSDRange = 1.5..<5.0
    static let lutealSDRange = 0.8..<2.0

    /// 抽一名女性的档案。`isTracked` 沿用阶段 6 人群的「有经期记录」抽样（`UserTraits.Menstrual.isTracked`，70%），
    /// 所以两个人群里同一名女性记不记经期相同。每次恰好取 6 个均匀数。
    public static func sample(isTracked: Bool, generator g: inout SeededGenerator) -> ReproductiveProfile {
        let u = g.nextUnitOpen()
        let kind: Kind
        if u < hormonalContraceptionShare {
            kind = .hormonalContraception
        } else if u < hormonalContraceptionShare + copperIUDShare {
            kind = .intrauterineCopper
        } else if u < hormonalContraceptionShare + copperIUDShare + hormonalIUDShare {
            kind = .intrauterineHormonal
        } else {
            kind = .natural
        }
        let luteal = g.uniform(meanLutealRange.lowerBound, meanLutealRange.upperBound)
        let cycle = g.uniform(meanCycleRange.lowerBound, meanCycleRange.upperBound)
        let follicularSD = g.uniform(follicularSDRange.lowerBound, follicularSDRange.upperBound)
        let lutealSD = g.uniform(lutealSDRange.lowerBound, lutealSDRange.upperBound)
        return ReproductiveProfile(
            kind: kind, logging: isTracked ? .tracker : .untracked,
            meanFollicularDays: cycle - luteal, meanLutealDays: luteal, follicularSD: follicularSD, lutealSD: lutealSD
        )
    }
}
