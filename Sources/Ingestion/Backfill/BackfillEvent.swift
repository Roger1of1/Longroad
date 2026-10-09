import Foundation

/// `kind == "backfill"` 的 detail（规格 11.3 首次启动回填完成时落一条，`BackfillService.eventKind`）：拉了多少、用了多少请求、耗时。
/// 记在全量重放的目标周期名下（没有重放时周期号为空串）。编码与编排器其它事件同一约定（`.sortedKeys`）。
public struct BackfillEvent: Sendable, Equatable, Codable {
    /// 回填窗 `[windowStart, windowEnd)`。
    public let windowStart: Date
    public let windowEnd: Date
    /// 拉到的周期、睡眠（含小睡）、小睡、recovery 条数（与库里已有记录重叠的也算）。
    public let cycles: Int
    public let sleeps: Int
    public let naps: Int
    public let recoveries: Int
    /// 拉到的 WHOOP 锻炼条数（阶段 4 收口）；这一类加进来之前落的事件没有这个键，解出 nil。
    public let workouts: Int?
    /// 落库的 Apple 日聚合条数；算不出白天窗的周期数；HealthKit 读失败的周期数。
    public let appleDailies: Int
    public let appleDailiesUnavailable: Int
    public let appleDailiesFailed: Int
    /// 用掉的 WHOOP 请求（成功的页 + 429）与一次性额度（`BackfillPlanner.requestAllotment`）。
    public let requestsUsed: Int
    public let requestAllotment: Int
    /// 被页数上限截断（或连续被拒放弃）的资源（`BackfillResource.rawValue`）。
    public let truncatedResources: [String]
    /// 回填有没有改变库（任何一次落库 ≠ `.unchanged`）。
    public let historyChanged: Bool
    /// 全量重放的目标周期；nil = 没有重放。
    public let replayedUpTo: String?
    /// 跑了几次才完成、各次运行时长之和（秒）、从开始到完成的历时（秒；中途限流或锁屏时可以跨很久）。
    public let runs: Int
    public let activeSeconds: Double
    public let elapsedSeconds: Double
    /// 有限历史（iOS 27，裁定 R-P7-I17）：完成时记着的界（本人授权读取的最早时刻）与第 2 步因它跳过的周期数；完整历史两者都是 nil。
    /// 这两项加进来之前落的事件没有这两个键，解出 nil。
    public let authorizedHistorySince: Date?
    public let appleDailiesBeforeAuthorizedHistory: Int?

    /// 从完成那一刻的进度摘出。
    public init(progress: BackfillProgress, completedAt: Date) {
        windowStart = progress.windowStart
        windowEnd = progress.windowEnd
        cycles = progress.cycles.records
        sleeps = progress.sleeps.records
        naps = progress.sleeps.naps
        recoveries = progress.recoveries.records
        workouts = progress[.workouts].records
        appleDailies = progress.dailiesIngested
        appleDailiesUnavailable = progress.dailiesUnavailable
        appleDailiesFailed = progress.dailiesFailed
        requestsUsed = progress.requestsUsed
        requestAllotment = BackfillPlanner.requestAllotment
        truncatedResources = progress.truncatedResources
        historyChanged = progress.historyChanged
        replayedUpTo = progress.replayedUpTo
        runs = progress.runs
        activeSeconds = progress.activeSeconds
        elapsedSeconds = completedAt.timeIntervalSince(progress.startedAt)
        authorizedHistorySince = progress.authorizedHistorySince
        appleDailiesBeforeAuthorizedHistory = progress.dailiesBeforeAuthorizedHistory
    }
}
