import Foundation

/// 整数滞后的持久化状态（规格 6.4「整数滞后」；Storage 快照行 `EngineStateRecord.featureKey == "_ageLag"` 存它的 JSON）。
///
/// 由 `IntegerLag.update` 推进，`WeeklyAgeUpdater` 在非校准中的周更时调用；校准中不推进。
public struct DisplayLagState: Sendable, Equatable, Codable {
    /// 当前显示的整数 Δ；nil = 还没显示过（首次显示不需要等待）。
    public var displayedDelta: Int?
    /// 上一次周更的 round(Δ)（half away from zero）；与本次候选都出了带且在显示整数同一侧即「连续两次同侧」。
    public var lastRounded: Int?
    /// 上次改显示时各指标的水平；与当前水平之差超过该指标 MDC95 即立即改显示。
    public var levelsAtLastChange: [AgeMetric: Double]
    /// 上次周更的 ISO 周序号（由 Task 11 决定节拍，本包只记录）。
    public var weekIndex: Int?

    public init() {
        displayedDelta = nil
        lastRounded = nil
        levelsAtLastChange = [:]
        weekIndex = nil
    }
}
