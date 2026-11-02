import AppCore
import BackgroundTasks
import Foundation
import os

/// `BackgroundTaskScheduling` 的生产实现（规格 11.4 触发 4）。`register` 不在协议里：必须在 app 启动完成前调用
///（`LongroadApp.init`），处理器绑到组合根 `AppEnvironment.runBackgroundRefresh()`。
///
/// 处理器在一个 `Task` 里跑 AppCore 的 `BackgroundRefreshRunner.run()`（开头重新提交、内含 20 秒网络超时且超时即返回）；
/// 系统的 expiration handler 取消这个 Task 并以失败结束——`setTaskCompleted` 只调一次（`BackgroundTaskBox` 守着）。
/// Since 29 October 2026 the run has one deadline from the handler's entry (`AppCoreConstants.Background.taskBudget`, set in
/// `LongroadApp`), so it normally completes the task before the expiration handler, which stays the last resort.
///
/// Research BG-1 (1 November 2026): each launch is one `BackgroundTaskGrant`, started here, which the handler gets. The
/// expiration handler marks it expired first (`expire(at:)`), so the run's record shows that the system's expiration handler
/// fired, even when the composition root attaches its recorder only later.
struct BackgroundTaskAdapter: BackgroundTaskScheduling {
    private let logger = Logger(subsystem: "com.longroad.app", category: "bg-task")

    func register(identifier: String, handler: @escaping @Sendable (BackgroundTaskGrant) async -> Bool) {
        let registered = BGTaskScheduler.shared.register(forTaskWithIdentifier: identifier, using: nil) { task in
            let grant = BackgroundTaskGrant(startedAt: Date())
            let box = BackgroundTaskBox(task)
            let work = Task {
                let success = await handler(grant)
                box.complete(success: success)
            }
            task.expirationHandler = {
                grant.expire(at: Date())
                work.cancel()
                box.complete(success: false)
            }
        }
        if !registered {
            logger.error("BGTask 注册失败：\(identifier, privacy: .public) 不在 Info.plist 的 BGTaskSchedulerPermittedIdentifiers 里")
        }
    }

    func submit(identifier: String, earliestBeginDate: Date) throws {
        let request = BGAppRefreshTaskRequest(identifier: identifier)
        request.earliestBeginDate = earliestBeginDate
        try BGTaskScheduler.shared.submit(request)
    }
}

/// `BGTask` 未标注 Sendable；系统对每个任务只回调一次，这里包一层好转移进 `Task`，并保证 `setTaskCompleted` 只调一次。
private final class BackgroundTaskBox: @unchecked Sendable {
    private let task: BGTask
    private let lock = NSLock()
    private var completed = false

    init(_ task: BGTask) {
        self.task = task
    }

    func complete(success: Bool) {
        lock.lock()
        defer { lock.unlock() }
        guard !completed else { return }
        completed = true
        task.setTaskCompleted(success: success)
    }
}
