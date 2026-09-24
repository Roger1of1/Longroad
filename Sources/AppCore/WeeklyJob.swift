import Foundation

/// 一个按周节拍跑的作业（阶段 4 计划 Task 10）：实验周分析（`ExperimentAnalysisJob`，每周）、精神预报校准（Task 11，每 4 周）。
///
/// 由 `WeeklyJobRunner` 在每次结算成功后按需调用。实现须**幂等**：同一个 `weekIndex` 重跑的结果与只跑一次相同、不重复写
///（运行器只在成功后记周序号，记之前进程被杀会让同一周再跑一次）；也不读系统时钟——需要的时刻由注入的闭包或 `weekIndex` 给。
/// 抛错 = 本次失败，运行器不记，下一次结算补跑。
public protocol WeeklyJob: Sendable {
    /// 稳定的作业 id：上次成功的周序号存在 `AppCoreConstants.WeeklyJobs.lastWeekKeyPrefix + id` 下，改名等于从没跑过。
    var id: String { get }
    /// 节拍：1 = 每周；4 = 每四周（本周序号 − 上次成功序号 ≥ everyWeeks 才跑）。≤ 0 按 1。
    var everyWeeks: Int { get }
    /// 跑本周（`WeekIndex`）这一次。
    func run(weekIndex: Int) async throws
}
