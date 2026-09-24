import Foundation

/// WHOOP 分页接口的一页：记录与下一页的游标（`next_token`），给要**逐页**推进、跨进程续拉的调用方（规格 11.3 首次启动回填）。
///
/// `WhoopAPI.cycles(start:end:)` 这类整段拉齐的方法在一次调用里走完全部页；回填要在限流、BG 窗口到期或进程被回收之后
/// 从上次的游标接着拉，所以另开一组单页方法（`cyclePage` / `sleepPage` / `recoveryPage` / `workoutPage`），游标由调用方持久化。
public struct WhoopPage<Record: Sendable>: Sendable {
    public let records: [Record]
    /// 下一页的游标；nil = 已到最后一页。
    public let nextToken: String?

    public init(records: [Record], nextToken: String?) {
        self.records = records
        self.nextToken = nextToken
    }
}

extension WhoopPage: Equatable where Record: Equatable {}
