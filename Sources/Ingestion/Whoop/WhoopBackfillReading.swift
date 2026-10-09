import Foundation
import VitalsCore
import WhoopClient

/// 首次启动回填（规格 11.3）看到的 WHOOP：四类集合接口的**单页**读取，游标由调用方（`BackfillService`）持久化，
/// 限流、BG 窗口到期或进程被回收之后从存下的游标接着拉。生产实现是 `WhoopAPIAdapter`。
///
/// 错误与 `WhoopReading` 同一收敛（`WhoopReadError`）：`rateLimited` 带重置时长，回填据此暂停到重置之后；
/// `notConnected` / `needsReauthorization` 等连接恢复；`transient`（没得到答复）下次触发重试同一页、不计入连续失败；
/// `rejected`（WHOOP 答复了 4xx 或回包解不开）同样重试，连续几次就换条路走（丢游标、放弃这一类，`BackfillPlanner`）。
public protocol WhoopBackfillReading: Sendable {
    /// `/v2/cycle` 在 `[start, end)` 内的一页（每页 25 条，WHOOP 按开始时刻降序）。`nextToken` 为 nil 取第一页。
    func cyclePage(start: Date, end: Date, nextToken: String?) async throws -> WhoopPage<CycleRecord>
    /// `/v2/activity/sleep` 的一页（含小睡）。
    func sleepPage(start: Date, end: Date, nextToken: String?) async throws -> WhoopPage<SleepRecord>
    /// `/v2/recovery` 集合接口的一页（按时间范围，不逐周期）。
    func recoveryPage(start: Date, end: Date, nextToken: String?) async throws -> WhoopPage<RecoveryRecord>
    /// `/v2/activity/workout` 的一页（阶段 4 收口加锻炼一类）。
    func workoutPage(start: Date, end: Date, nextToken: String?) async throws -> WhoopPage<WhoopWorkoutRecord>

    /// 有限历史往前放了（放开，iOS 27，裁定 R-P7-I17）：页要是读的本机 HealthKit（Apple 夜间来源，`AppleNightlyReader`），之前按界读过的窗
    /// 作废、返回 true——界之前的夜读得到了，回填从头再来（重读不花 WHOOP 请求）；WHOOP 的页与健康授权无关，返回 false（回填只补日聚合）。
    func historyAccessWidened() async -> Bool
}

/// WHOOP（与有限历史之前就有的替身）：页来自 WHOOP，不受健康授权影响。
public extension WhoopBackfillReading {
    func historyAccessWidened() async -> Bool { false }
}
