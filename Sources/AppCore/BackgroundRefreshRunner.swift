import Foundation
import os
import Storage

/// BGAppRefreshTask 的注册与提交（规格 11.4 触发 4、11.5；承接清单第一节第 8 条的三个常量都在 `AppCoreConstants.Background`）。
///
/// - `register()`：向调度器注册 `taskIdentifier` 的处理器（app 启动完成前调）。
/// - `submitNext()`：按 `BackgroundRefreshPolicy` 算 `earliestBeginDate` 提交一次；提交失败记日志（模拟器上 BGTaskScheduler 总是拒绝）。
/// - `run()`：处理器本体——`TriggerHub.backgroundRefresh()`（内含 20 秒网络超时），**末尾无论成败都重新提交**。
public actor BackgroundRefreshRunner {
    private let scheduler: any BackgroundTaskScheduling
    private let hub: TriggerHub
    private let store: VitalsStore
    private let now: @Sendable () -> Date
    private let calendar: Calendar
    private let timeout: TimeInterval
    private let logger = Logger(subsystem: "com.thinkspace.dualvitals", category: "background-refresh")

    /// - `timeout`：任务内网络超时，默认 `AppCoreConstants.Background.networkTimeout`（20 秒）；测试可缩短。
    public init(
        scheduler: any BackgroundTaskScheduling, hub: TriggerHub, store: VitalsStore,
        now: @escaping @Sendable () -> Date, calendar: Calendar,
        timeout: TimeInterval = AppCoreConstants.Background.networkTimeout
    ) {
        self.scheduler = scheduler
        self.hub = hub
        self.store = store
        self.now = now
        self.calendar = calendar
        self.timeout = timeout
    }

    /// 注册处理器：系统唤醒时跑 `run()`。
    public func register() {
        scheduler.register(identifier: AppCoreConstants.Background.taskIdentifier) { [self] in
            await self.run()
        }
    }

    /// 处理器本体。返回给 `BGTask.setTaskCompleted(success:)` 的值。
    public func run() async -> Bool {
        let success = await hub.backgroundRefresh(timeout: timeout)
        // 末尾必须重新提交（规格 11.4 触发 4「执行末尾必须重新 submit」）：否则系统不会再唤醒。
        await submitNext()
        return success
    }

    /// 按近 14 天主睡眠结束中位数 + 20 分钟的下一次提交（无历史 → now + 8 h）。
    public func submitNext() async {
        let at = now()
        let windowStart = at.addingTimeInterval(-Double(AppCoreConstants.Background.medianWindowDays) * 86_400)
        let ends: [Date]
        do {
            ends = try await store.sleeps(from: windowStart, to: at).filter { !$0.isNap }.map(\.end)
        } catch {
            logger.error("读取主睡眠历史失败，按无历史提交：\(String(describing: error), privacy: .public)")
            ends = []
        }
        let earliest = BackgroundRefreshPolicy.earliestBeginDate(mainSleepEnds: ends, now: at, calendar: calendar)
        do {
            try scheduler.submit(identifier: AppCoreConstants.Background.taskIdentifier, earliestBeginDate: earliest)
            logger.info("后台刷新已提交，最早 \(earliest, privacy: .public)")
        } catch {
            logger.error("后台刷新提交失败：\(String(describing: error), privacy: .public)")
        }
    }
}
