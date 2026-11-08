import Foundation
import os
import Storage

/// BGAppRefreshTask 的处理器与提交（规格 11.4 触发 4、11.5；承接清单第一节第 8 条的三个常量都在 `AppCoreConstants.Background`）。
///
/// - `run()`：处理器本体——**先**重新提交下一次，再跑 `TriggerHub.backgroundRefresh()`（内含 20 秒网络超时）。
///   同 identifier 的新请求替换旧请求，在处理器开头提交也是 Apple 示例的写法；放在末尾的话，结算一慢、系统约 30 秒的窗口先到期，
///   处理器被取消，提交就永远走不到，后台刷新链从此断掉。
/// - `submitNext(scheduler:store:now:calendar:)`：按 `BackgroundRefreshPolicy` 算 `earliestBeginDate` 提交一次；提交失败记日志
///  （模拟器上 BGTaskScheduler 总是拒绝）。不需要触发中枢，组合根在引擎未就绪时也用它续上链。
///
/// 处理器的注册在 app target（`BackgroundTaskAdapter.register`，BGTaskScheduler 要求在启动完成前注册，绑到组合根而不是某个 runner 实例）。
public actor BackgroundRefreshRunner {
    private let scheduler: any BackgroundTaskScheduling
    private let hub: TriggerHub
    private let store: VitalsStore
    private let now: @Sendable () -> Date
    private let calendar: Calendar
    private let timeout: TimeInterval
    /// 运维计数（诊断包，阶段 5 C 线）写到这里；nil = 不记。
    private let statsDefaults: SharedDefaults?
    private static let logger = Logger(subsystem: "com.longroad.app", category: "background-refresh")

    /// - `timeout`：任务内网络超时，默认 `AppCoreConstants.Background.networkTimeout`（20 秒）；测试可缩短。
    /// - `statsDefaults`：后台刷新计数（`BackgroundRefreshStats`）写进的 App Group defaults；nil = 不记。
    public init(
        scheduler: any BackgroundTaskScheduling, hub: TriggerHub, store: VitalsStore,
        now: @escaping @Sendable () -> Date, calendar: Calendar,
        timeout: TimeInterval = AppCoreConstants.Background.networkTimeout,
        statsDefaults: SharedDefaults? = nil
    ) {
        self.scheduler = scheduler
        self.hub = hub
        self.store = store
        self.now = now
        self.calendar = calendar
        self.timeout = timeout
        self.statsDefaults = statsDefaults
    }

    /// 处理器本体。返回给 `BGTask.setTaskCompleted(success:)` 的值。开始与成败记进 `BackgroundRefreshStats`（被到期取消的只有「开始」）。
    /// `deadline`: the end of the task's time budget, from the handler's entry (`TriggerHub.backgroundRefresh`); nil = the hub's
    /// default from its own entry.
    ///
    /// `grantedAt`: the task handler's entry, which names the run in the record (research BG-1); nil = this call's entry. The grant
    /// is recorded before the resubmission, so its delay is measured after the request it answers; the end records the hub's
    /// result (`TriggerHub.backgroundRefreshResult`: the ending and the steps that lacked time).
    public func run(deadline: Date? = nil, grantedAt: Date? = nil) async -> Bool {
        let startedAt = grantedAt ?? now()
        if let statsDefaults { BackgroundRefreshStats.recordGrant(in: statsDefaults, startedAt: startedAt, calendar: calendar) }
        // 先提交（规格 11.4 触发 4「必须重新 submit」）：否则处理器一旦被系统到期取消，系统不会再唤醒。
        await submitNext()
        let result = await hub.backgroundRefreshResult(timeout: timeout, deadline: deadline)
        if let statsDefaults {
            BackgroundRefreshStats.recordFinish(in: statsDefaults, startedAt: startedAt, at: now(), result: result, calendar: calendar)
        }
        return result.succeeded
    }

    /// 按近 14 天主睡眠结束中位数 + 20 分钟的下一次提交（无历史 → now + 8 h）。
    public func submitNext() async {
        await Self.submitNext(scheduler: scheduler, store: store, now: now, calendar: calendar, statsDefaults: statsDefaults)
    }

    /// 同上，不依赖 runner 实例（组合根在引擎未就绪、没有触发中枢时用它续链）。`statsDefaults`: where a submitted request's
    /// earliest begin date is recorded (`BackgroundRefreshStats.recordRequest`, research BG-1); nil = not recorded.
    public static func submitNext(
        scheduler: any BackgroundTaskScheduling, store: VitalsStore, now: @Sendable () -> Date, calendar: Calendar,
        statsDefaults: SharedDefaults? = nil
    ) async {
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
            // D17 (8 November 2026): the time follows the typical wake (14 nights of sleep ends), so it stays out of public logs:
            // the hours until it are public, the time itself private.
            let hours = (earliest.timeIntervalSince(at) / 3_600).rounded()
            logger.info("Background refresh submitted, earliest \(earliest, privacy: .private) (in about \(Int(hours), privacy: .public) h)")
            if let statsDefaults { BackgroundRefreshStats.recordRequest(in: statsDefaults, earliestBeginDate: earliest) }
        } catch {
            logger.error("后台刷新提交失败：\(String(describing: error), privacy: .public)")
        }
    }
}
