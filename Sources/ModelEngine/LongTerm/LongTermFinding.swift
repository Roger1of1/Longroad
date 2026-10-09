import Foundation

/// 长期层的一次「8 周累计变化」发现（规格 7.2）。只在三道门全过时产生：
/// 90% 可信区间不含 0、|Δ̂| > MDC95_week、|Δ̂| > MCID。
/// 好转与恶化都会产生（`isImprovement` 区分），由周报与「变化收件箱」消费；长期层不单独推送（规格 7.4）。
public struct LongTermFinding: Sendable, Equatable, Codable {
    /// 被检验的慢指标：长期层的六个对象之一（见 `EngineParameters.LongTerm.higherIsBetter`；lnRMSSD 从专用趋势滤波器评估，R-F2）。
    public let key: FeatureKey
    /// Δ̂ = 56 × β̂（该特征的原始单位：mL/kg/min、m/s、bpm、ln ms）。有符号。
    public let cumulativeChange: Double
    /// Δ̂ 的 90% 可信区间（Student-t，自由度 = DLM 的 n_t）。
    public let credibleInterval: ClosedRange<Double>
    /// 按 `EngineParameters.LongTerm.higherIsBetter(for:)` 折算的方向：true 好转、false 恶化。
    public let isImprovement: Bool
    /// |Δ̂| > MDC95_week。规格 7.2 的幅度门（`LongTermTrendSettings.MagnitudeGate.mdcAndMCID`）下非 nil 返回里恒为 true；
    /// 只要 MCID 的门（`.mcidOnly`，R-F3 网格的候选）下照实记比较结果，可以为 false。保留作发现的自描述。
    public let exceedsMDC: Bool
    /// |Δ̂| > MCID。非 nil 返回里恒为 true。
    public let exceedsMCID: Bool
    /// 评估发生的周期序号（`EngineRunner` 的 dayIndex）。
    public let evaluatedAtDay: Int
    /// 推断方法（阶段 7 Task 17）：nil = 现行 DLM 后验（`dlmPosterior`）——编码缺键，2.16.0 及以前的发现逐字节不变、旧 JSON 解出 nil。
    public let method: LongTermInferenceMethod?
    /// 种类（阶段 7 Task 17）：nil = 8 周累计变化（`eightWeek`）；同比为 `.yearOverYear`（`cumulativeChange` 是近 56 天对去年同期的差）。
    public let kind: LongTermFindingKind?

    /// 契约修订 1：public memberwise init，供 Task 14 / Storage / Ingestion 的测试构造预期值。
    public init(
        key: FeatureKey,
        cumulativeChange: Double,
        credibleInterval: ClosedRange<Double>,
        isImprovement: Bool,
        exceedsMDC: Bool,
        exceedsMCID: Bool,
        evaluatedAtDay: Int,
        method: LongTermInferenceMethod? = nil,
        kind: LongTermFindingKind? = nil
    ) {
        self.key = key
        self.cumulativeChange = cumulativeChange
        self.credibleInterval = credibleInterval
        self.isImprovement = isImprovement
        self.exceedsMDC = exceedsMDC
        self.exceedsMCID = exceedsMCID
        self.evaluatedAtDay = evaluatedAtDay
        self.method = method
        self.kind = kind
    }

    /// 同比发现（`kind == .yearOverYear`）。
    public var isYearOverYear: Bool { kind == .yearOverYear }
}
