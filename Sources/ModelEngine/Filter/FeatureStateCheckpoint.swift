import Foundation

/// 一个特征在第 `day` 行处理完时的 DLM 状态，一步被采纳、协方差正定时记下（规格 12「上一周快照」；`FeatureStateGuard`）。
/// 只存 DLM 的 (m, C, n, S)，不存计数：回退只换数值状态，打分夜数、连续缺失、硬件更换倒计时是日历上的事实，照当前的留着。
public struct FeatureStateCheckpoint: Sendable, Equatable, Codable {
    /// 记下时的行下标（绝对周期序号）。
    public let day: Int
    public let dlm: DLMState

    public init(day: Int, dlm: DLMState) {
        self.day = day
        self.dlm = dlm
    }
}
