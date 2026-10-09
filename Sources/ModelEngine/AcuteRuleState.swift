import Foundation

/// 急性层规则集（规格 7.1）跨夜携带的全部状态。纯值类型，随 EngineSnapshot 序列化。
///
/// 五个字段：契约原有四个，`lastSecondaryDay` 是 Task 8 契约修订 1 新增（起草期审查发现 1，待控制者录为 R-8-6）——
/// 规格 R2「RR_z ≥ 2 或皮温_z ≥ 2 至少 1 夜同向」要求在 streak 作用域内记住更早一夜的次要通道，
/// 只看当夜会比规格弱。`AcuteRuleState()` 即初始状态。
public struct AcuteRuleState: Sendable, Equatable, Codable {
    /// R1：待次夜确认的 dayIndex。次夜 sleepRHR < 基线中位数 + 2 bpm 即确认为 EXOGENOUS。
    /// 只对紧接的下一夜有效，之后无论成否都清空；次夜无基线时同样清空（无法确认即作废）。
    public var pendingExogenous: Int?
    /// R2：RHR 连续升高（≥ 基线中位数 + 4 bpm 或 z ≥ 2）的夜数。任一夜不满足、热夜或无基线即清零。
    public var candidateStreak: Int
    /// R2：当前 streak 内最近一次呼吸率 z ≥ 2 或皮温 z ≥ 2 的 dayIndex。streak 清零时同时置 nil。
    public var lastSecondaryDay: Int?
    /// R2 触发的簇起点（= streak 第一夜 = dayIndex − candidateStreak + 1），供 R3 判断簇的第 3–4 夜是否回带。
    /// 簇内夜序以簇起点为第 1 夜：第 n 夜的 dayIndex = clusterStartDay + n − 1。
    /// R3 撤销后清空；簇第 5 夜起窗口已过（`EngineParameters.AcuteRules.transientImmuneWindow`），在下一次 step 开头清空。
    public var clusterStartDay: Int?
    /// 最近一次确认红色的 dayIndex。由 EngineRunner 在确认层（CUSUM）判红后写入；AcuteRuleEngine 不读不写。
    /// 引擎内只供行为层 14 天屏蔽。规格 7.1 的「7 天内最多再报 1 次升级」限流在推送层，按引擎逐夜输出的红夜自己分事件与升级窗
    ///（AppCore `AcutePushPolicy`，阶段 4 Task 12），不读这个字段。
    public var lastRedDay: Int?

    public init(
        pendingExogenous: Int? = nil,
        candidateStreak: Int = 0,
        lastSecondaryDay: Int? = nil,
        clusterStartDay: Int? = nil,
        lastRedDay: Int? = nil
    ) {
        self.pendingExogenous = pendingExogenous
        self.candidateStreak = candidateStreak
        self.lastSecondaryDay = lastSecondaryDay
        self.clusterStartDay = clusterStartDay
        self.lastRedDay = lastRedDay
    }
}
