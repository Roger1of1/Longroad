import Foundation

/// 注入的慢变化：从 `startNight` 起线性爬坡 `rampDays` 天到 `total`，之后保持（持续的真实变化，不回落）。
public struct SlowChange: Sendable, Equatable {

    public enum Kind: String, Sendable, CaseIterable {
        /// VO2 max 水平下降，mL/kg/min（长期层 vo2Max 通道，规格 7.2）。`total` 为负。
        case vo2MaxDecline
        /// 日步数下降，步/日（行为层步数通道，规格 7.3）。`total` 为负。
        case stepsDecline
        /// 作息不规律：入睡与起床同步加一个独立抖动，其 SD 爬升到 `total` 分钟（行为层睡眠中点 SD 通道）。
        case sleepIrregularity
        /// 睡眠 RHR 缓慢上升，bpm（长期层 sleepRHR 通道，规格 7.2）。`total` 为正。只动 RHR，其余通道不变——
        /// 呼吸率与皮温不升，确认层的次要通道门不开：这正是让统计量长期 > 0、DLM 水平被冻住的形态（控制者裁定 R4-5-1）。
        case restingHeartRateRise
        /// ln rMSSD 缓慢下降，ln 单位（实地核对 1 的追加验证 (b)）。`total` 为负。只动 ln rMSSD，其余通道不变——SWC 带（R-F1 起 28 日滚动）
        /// 会吸收掉多少、长期层（2.11.0 起有 ln rMSSD 通道，裁定 R-F2）接不接得住，就看这一个通道。
        case hrvDecline
        /// ln rMSSD 较快下降（R-F2 的验证）：同样 8 周爬坡，总量是缓慢下降的两倍。`total` 为负。只动 ln rMSSD。
        case hrvFastDecline
        /// ln rMSSD 回升（R-F2 的验证，「好转」方向）：8 周爬坡到 `total`（为正）。只动 ln rMSSD。
        case hrvRise
    }

    public let kind: Kind
    public let startNight: Int
    public let rampDays: Int
    public let total: Double

    public init(kind: Kind, startNight: Int, rampDays: Int, total: Double) {
        self.kind = kind
        self.startNight = startNight
        self.rampDays = rampDays
        self.total = total
    }

    /// 第 `night` 夜的累计量：开始前 0，爬坡期线性，之后恒为 `total`。
    public func amount(atNight night: Int) -> Double {
        guard night >= startNight else { return 0 }
        let progress = min(Double(night - startNight + 1) / Double(max(rampDays, 1)), 1)
        return total * progress
    }
}
