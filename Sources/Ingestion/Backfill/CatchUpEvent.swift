import Foundation

/// `kind == "catchUp"` 的 detail（阶段 3 计划「命名与版本」表）：一次追赶的摘要。只在追赶计划非空时落，记在本次结算目标周期名下。
public struct CatchUpEvent: Sendable, Equatable, Codable {
    /// 分页追赶的起点；nil = 本次没有分页追赶。
    public let cycleFetchStart: Date?
    /// 分页拉回的周期数与睡眠数。两页都拉成才落库（睡眠先、周期后）：中途出错时这里是已拉回的数目，一条也没落，`error` 写明原因。
    public let fetchedCycles: Int
    public let fetchedSleeps: Int
    /// 补拉 recovery 的周期号（按计划顺序；预算用尽时可能少于计划）。
    public let recoveryRefetches: [String]
    /// 补拉后已打分的 recovery 数。
    public let recoveriesScored: Int
    /// 追赶落库是否让已处理过的历史变了（`.inserted` / `.replaced` 任一）→ 引擎整段重放。
    public let historyChanged: Bool
    /// 追赶结束时当地日已用的 WHOOP 请求数（规格 11.3 预算复盘）。
    public let requestsUsedToday: Int
    /// 追赶中途出错的描述；nil = 顺利。出错不影响主路径结算。
    public let error: String?

    public init(
        cycleFetchStart: Date?, fetchedCycles: Int, fetchedSleeps: Int,
        recoveryRefetches: [String], recoveriesScored: Int, historyChanged: Bool,
        requestsUsedToday: Int, error: String?
    ) {
        self.cycleFetchStart = cycleFetchStart
        self.fetchedCycles = fetchedCycles
        self.fetchedSleeps = fetchedSleeps
        self.recoveryRefetches = recoveryRefetches
        self.recoveriesScored = recoveriesScored
        self.historyChanged = historyChanged
        self.requestsUsedToday = requestsUsedToday
        self.error = error
    }
}
