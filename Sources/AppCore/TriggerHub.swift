import Foundation
import HealthKitSource
import Ingestion
import os

/// 四级触发的中枢（规格 11.4「拉取触发」、11.5「HealthKit 后台交付」；承接清单第一节第 7、8 条）。
///
/// | 触发 | 入口 | 做什么 |
/// |---|---|---|
/// | 1 HealthKit `sleepAnalysis` 观察者 | `healthObserverFired("sleepAnalysis")` | 先问 `hasRecentWhoopSleepWrite(12 h)`，true 才 `settle(.healthKitSleepObserver)` |
/// | 2 前台 | `appBecameActive()` | `settle(.foreground)` + 位置 / 姿态刷新（app 打开那一屏即时，规格 10.4） + 会话兜底检查 |
/// | 3 解锁 | `protectedDataAvailable()` | `settle(.protectedDataAvailable)` |
/// | 4 BGAppRefreshTask | `backgroundRefresh()` | `withTimeout(20 s)` 包住 `settle(.backgroundRefresh)`；`BackgroundRefreshRunner` 在处理器开头就重新提交 |
///
/// 其它观察者：`workoutType` → 最近 1 小时内结束的 Apple 锻炼 → `scene.exerciseEnded` + 会话自动收尾；`stepCount` / `heartRate` /
/// `restingHeartRate` → 位置 / 姿态刷新；`vo2Max` / `walkingSpeed` 在结算时消费，这里不动。观察者回调里的 `completionHandler`
/// 由适配器层保证每条路径都调（`HealthKitBackgroundDelivery.observers` 的 `defer`）。
///
/// 结算结果带来新结算（`settled` / `provisional` / `corrected`）才刷新场景；`alreadySettled` / `pending` / `noData` 只做位置刷新。
/// 任何一步抛错记日志、不向上抛：触发是尽力而为，下一个触发会再来。
public actor TriggerHub {
    /// 睡眠观察者的第二道过滤：WHOOP 写入的 `endDate` 在最近 12 小时内（规格 11.4 触发 1）。
    public static let sleepWriteWindow: TimeInterval = 12 * 3_600

    private let coordinator: any SettlementPerforming
    private let scene: SceneService
    private let health: HealthKitSource
    private let focus: FocusSessionService?
    private let now: @Sendable () -> Date
    private let logger = Logger(subsystem: "com.thinkspace.dualvitals", category: "trigger-hub")

    /// - `focus`：会话服务；nil 时不做会话兜底与运动自动收尾（测试或阶段 3 之前的组合）。
    public init(
        coordinator: any SettlementPerforming, scene: SceneService, health: HealthKitSource,
        focus: FocusSessionService? = nil, now: @escaping @Sendable () -> Date
    ) {
        self.coordinator = coordinator
        self.scene = scene
        self.health = health
        self.focus = focus
        self.now = now
    }

    // MARK: - 触发 2 / 3

    /// 触发 2（前台）+ `refreshPosition(.postureOrPosition)` + 会话兜底。
    public func appBecameActive() async {
        await settleAndRefresh(trigger: .foreground)
        await refreshPosition()
        await checkFocusTimeout()
    }

    /// 触发 3（解锁后重跑一次）。
    public func protectedDataAvailable() async {
        await settleAndRefresh(trigger: .protectedDataAvailable)
    }

    // MARK: - 触发 1 与其它观察者

    public func healthObserverFired(identifier: String) async {
        switch identifier {
        case "sleepAnalysis":
            await sleepObserverFired()
        case "workoutType":
            await workoutObserverFired()
        case "stepCount", "heartRate", "restingHeartRate":
            await refreshPosition()
            await checkFocusTimeout()
        default:
            logger.debug("观察者 \(identifier, privacy: .public) 交付，无需即时处理")
        }
    }

    /// 两道过滤（承接清单第一节第 7 条）：来源是 WHOOP 且 `endDate` 在 12 小时内才结算；过滤失败（读不到）也不结算。
    private func sleepObserverFired() async {
        let recent: Bool
        do {
            recent = try await health.hasRecentWhoopSleepWrite(within: Self.sleepWriteWindow, now: now())
        } catch {
            logger.error("睡眠观察者过滤失败，不结算：\(String(describing: error), privacy: .public)")
            return
        }
        guard recent else {
            logger.notice("睡眠观察者交付但 12 小时内无 WHOOP 写入（手表小睡或旧数据），不结算")
            return
        }
        await settleAndRefresh(trigger: .healthKitSleepObserver)
    }

    /// `workoutType` 交付：最近 1 小时内结束的 Apple Watch 锻炼才算「刚结束」，取最晚一条。
    private func workoutObserverFired() async {
        let at = now()
        let ended: [Date]
        do {
            ended = try await health.workoutsEndedAfter(at.addingTimeInterval(-AppCoreConstants.Intraday.workoutDeliveryLookback), until: at).map(\.end)
        } catch {
            logger.error("读取刚结束的锻炼失败：\(String(describing: error), privacy: .public)")
            return
        }
        guard let end = ended.max() else {
            logger.notice("workoutType 交付但最近 1 小时没有结束的 Apple 锻炼，忽略")
            return
        }
        await exerciseEnded(at: end)
    }

    // MARK: - 触发 4

    /// BGAppRefreshTask：网络超时 20 秒（`timeout` 默认 `AppCoreConstants.Background.networkTimeout`，测试可缩短）；
    /// 返回是否成功（调用方据此 `setTaskCompleted`；重新 submit 由 `BackgroundRefreshRunner.run` 在调这里之前做）。
    /// 超时即返回，不等在飞的结算（`withTimeout` 不等输家）。
    public func backgroundRefresh(timeout: TimeInterval = AppCoreConstants.Background.networkTimeout) async -> Bool {
        let coordinator = self.coordinator
        guard let result = await withTimeout(seconds: timeout, operation: {
            await coordinator.settle(trigger: .backgroundRefresh)
        }) else {
            logger.notice("后台刷新超过 \(timeout, privacy: .public) 秒，按失败结束")
            return false
        }
        await refreshScene(after: result)
        await refreshPosition()
        await checkFocusTimeout()
        return true
    }

    // MARK: - 私有

    private func settleAndRefresh(trigger: SettlementTrigger) async {
        let result = await coordinator.settle(trigger: trigger)
        await refreshScene(after: result)
    }

    /// 有新结算才刷新场景；`needsReauthorization` 也刷一次（字幕要换成「需要重新连接 WHOOP」）。
    private func refreshScene(after result: SettlementResult) async {
        switch result {
        case .settled, .provisional, .corrected, .needsReauthorization:
            do {
                try await scene.refreshAfterSettlement()
            } catch AppCoreError.noSettlement {
                logger.notice("还没有结算，场景不刷新")
            } catch {
                logger.error("结算后场景刷新失败：\(String(describing: error), privacy: .public)")
            }
        case .alreadySettled, .pending, .noData, .rateLimited:
            break
        }
    }

    private func refreshPosition() async {
        do {
            let outcome = try await scene.refreshPosition(reason: .postureOrPosition)
            if outcome.exerciseEnded, let end = outcome.lastExerciseEnd {
                await focus?.exerciseEnded(at: end)
            }
        } catch AppCoreError.noSettlement {
            logger.notice("还没有结算，位置不刷新")
        } catch {
            logger.error("位置刷新失败：\(String(describing: error), privacy: .public)")
        }
    }

    private func exerciseEnded(at end: Date) async {
        do {
            try await scene.exerciseEnded(at: end)
        } catch {
            logger.error("运动结束刷新失败：\(String(describing: error), privacy: .public)")
        }
        await focus?.exerciseEnded(at: end)
    }

    private func checkFocusTimeout() async {
        guard let focus else { return }
        do {
            try await focus.checkTimeout()
        } catch {
            logger.error("会话兜底检查失败：\(String(describing: error), privacy: .public)")
        }
    }
}
