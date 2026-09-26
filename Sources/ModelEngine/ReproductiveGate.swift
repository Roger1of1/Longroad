import Foundation

/// 不建周期的原因（阶段 7 Task 12，裁定 R-P7-18；计划第 4.7 节契约）。门控区间内的夜相位为 `MenstrualPhase.suppressed`：
/// 不打 LUTEAL、回归 Fourier 该夜 F = 0、不扣相位偏移；妊娠 / 哺乳 / 产后另让睡眠 RHR 与 ln rMSSD 的长期层不评估（`isPregnancyRelated`）。
/// 只有读到了生殖健康区间（`ReproductiveStatusCoverage.available`）才会出现；Q2 未获批时恒不出现（R-P7-G1、R-P7-M3）。
public enum ReproductiveGate: String, Sendable, Hashable, Codable, CaseIterable {
    /// 口服 / 贴片 / 环 / 植入 / 注射（与未指明方式）的激素避孕：没有排卵周期，撤退性出血不是月经周期。
    case hormonalContraception
    /// 宫内节育器（HealthKit 不分铜 / 激素）且已登记周期不规律（< 3 个或周期长 CV ≥ 20%）。
    case irregularIntrauterine
    case pregnancy
    case lactation
    /// 妊娠或哺乳结束后 12 周内（`EngineParameters.Menstrual.postpartumDays`）。
    case postpartum

    /// 妊娠、哺乳与产后：孕期 RHR 渐进升高会被长期层读成「变差」，这三种门控期内睡眠 RHR 与 ln rMSSD 的长期层不评估（R-P7-18）。
    public var isPregnancyRelated: Bool {
        switch self {
        case .pregnancy, .lactation, .postpartum: true
        case .hormonalContraception, .irregularIntrauterine: false
        }
    }
}
