import Foundation

/// 一类资源的回填进度（`BackfillProgress` 的三个字段之一）：拉了几页几条、下一页的游标、拉完没有、是否被页数上限截断。
public struct BackfillResourceProgress: Sendable, Equatable, Codable {
    /// 已成功拉到并落库的页数（页数上限按它算）。
    public var pages = 0
    /// 已拉到的记录条数（含与库里已有记录重叠的）。
    public var records = 0
    /// 其中的小睡条数（只有睡眠这一类有）。
    public var naps = 0
    /// Of the recoveries, those with a score (`ScoreState.hasScore`), the nights that count: a finished read without one looks again
    /// (`BackfillPlanner.looksAgain(after:)`). nil for the other resources, and in rows from before 25 December 2026.
    public var scored: Int?
    /// 下一页的游标；nil 且 `pages == 0` = 还没开始，nil 且 `isDone` = 拉完了。
    public var nextToken: String?
    /// 拉完了（最后一页没有游标，或页数到了上限）。
    public var isDone = false
    /// 页数到了上限而 WHOOP 还有下一页：窗口最前面的记录没拉到。
    public var isTruncated = false
    /// 已拉到的记录里最早的开始时刻（降序分页：越拉越早），换算进度天数用。
    public var oldestStart: Date?

    public init() {}

    /// 调试页的「x/90 天」：拉完是满窗；还没拉到任何记录是 0；否则从窗口末端数到最早那条记录的天数（向上取整、钳在窗长内）。
    public func daysCovered(windowEnd: Date, windowDays: Int) -> Int {
        if isDone { return windowDays }
        guard let oldestStart else { return 0 }
        let days = (windowEnd.timeIntervalSince(oldestStart) / 86_400).rounded(.up)
        guard days.isFinite else { return 0 }
        return min(windowDays, max(0, Int(days)))
    }
}
