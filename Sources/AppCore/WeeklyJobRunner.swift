import Foundation
import Ingestion
import os

/// 周任务运行器（阶段 4 计划 Task 10）：`TriggerHub` 在每次结算成功后调 `runDue()`，到期的作业（本周序号 − 上次成功序号 ≥ 节拍）
/// 按注册顺序依次跑一次。
///
/// - **周序号**：`WeekIndex.index(of: now(), calendar:)`，周一 00:00 换周（`calendar` 的时区，组合根传 app 的日历）。时刻只经注入的
///   `now` 取，运行器本身不读系统时钟。
/// - **成功才记**：作业成功后把周序号写进 App Group defaults（`"weeklyJobs.lastWeek.<jobID>"`），跨进程、前台与后台共用；
///   抛错不记，下一次结算成功时补跑。一个作业失败不挡后面的作业。时钟倒退（本周序号小于上次）不跑。
/// - **锁屏**沿用 `TriggerHub` 的判定：只在结算成功（`settled` / `provisional` / `corrected`）之后被调——结算成功说明设备已解锁；
///   锁屏的后台唤醒在中枢里就静默退出，不结算也不到这里，解锁后的触发 3 结算成功时补上。
/// - **串行**：并发进来的 `runDue()`（解锁即回前台）排队，前一个完整结束（含记下周序号）后下一个才判到期，同一周不会被两个触发各跑一遍。
public actor WeeklyJobRunner {
    private let defaults: SharedDefaults
    private let now: @Sendable () -> Date
    private let calendar: Calendar
    private var jobs: [any WeeklyJob]
    private let logger = Logger(subsystem: "com.thinkspace.dualvitals", category: "weekly-jobs")

    /// 有一轮在执行（`exclusively`）。
    private var runInProgress = false
    /// 排队等前一轮结束的调用，先来先办。
    private var runWaiters: [CheckedContinuation<Void, Never>] = []

    /// - `jobs`：初始作业（简报接口之外的便利参数：组合根在同步的初始化器里就能装好，不必再 `await register`）；同 id 后者为准。
    public init(defaults: SharedDefaults, now: @escaping @Sendable () -> Date, calendar: Calendar, jobs: [any WeeklyJob] = []) {
        self.defaults = defaults
        self.now = now
        self.calendar = calendar
        self.jobs = []
        for job in jobs {
            Self.insert(job, into: &self.jobs)
        }
    }

    /// 注册一个作业；同 id 已有则替换（位置不变），不会同一个作业跑两遍。
    public func register(_ job: any WeeklyJob) {
        Self.insert(job, into: &jobs)
    }

    /// 每个作业：本周序号 − 上次成功序号 ≥ everyWeeks 才跑；成功才记（失败下次结算补跑）；锁屏静默退出沿用 TriggerHub 的判定。
    public func runDue() async {
        await exclusively {
            let week = WeekIndex.index(of: now(), calendar: calendar)
            for job in jobs where isDue(job, week: week) {
                do {
                    try await job.run(weekIndex: week)
                    defaults.defaults.set(week, forKey: Self.key(job.id))
                } catch {
                    logger.error("周任务 \(job.id, privacy: .public) 第 \(week, privacy: .public) 周失败，下次结算补跑：\(String(describing: error), privacy: .public)")
                }
            }
        }
    }

    /// 该作业上次成功时的周序号；从没成功过为 nil。
    public func lastSuccessfulWeek(jobID: String) -> Int? {
        defaults.defaults.object(forKey: Self.key(jobID)) as? Int
    }

    // MARK: - 私有

    private func isDue(_ job: any WeeklyJob, week: Int) -> Bool {
        guard let last = lastSuccessfulWeek(jobID: job.id) else { return true }
        return week - last >= max(1, job.everyWeeks)
    }

    static func key(_ jobID: String) -> String {
        AppCoreConstants.WeeklyJobs.lastWeekKeyPrefix + jobID
    }

    private static func insert(_ job: any WeeklyJob, into jobs: inout [any WeeklyJob]) {
        if let index = jobs.firstIndex(where: { $0.id == job.id }) {
            jobs[index] = job
        } else {
            jobs.append(job)
        }
    }

    /// 串行（类型注释）：前一轮完整结束后才执行 `body`，排队先来先办。`body` 里不得再调 `runDue()`（会自等死锁）。
    private func exclusively(_ body: () async -> Void) async {
        if runInProgress {
            await withCheckedContinuation { runWaiters.append($0) }
        } else {
            runInProgress = true
        }
        defer {
            if runWaiters.isEmpty {
                runInProgress = false
            } else {
                runWaiters.removeFirst().resume()
            }
        }
        await body()
    }
}
