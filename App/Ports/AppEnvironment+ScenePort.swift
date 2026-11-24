import AppCore
import AppPresentation
import Foundation
import Ingestion
import os
import SceneEngine

/// 阶段 6 第 7.1 节：组合根遵守 `ScenePort`。快照、回填进度、今天的步数细节与反馈只转发；通知落点（裁定 R-P6-12，Task 9）在这里：
/// 点开通知本身（`NotificationResponseAdapter` 的默认动作）→ `receiveNotificationTap(id:)` 找到送出时的记录、按此刻的 app 语言重新渲染，
/// 存进 `pendingLanding`（存储属性在 `AppEnvironment.swift`）；场景屏读到即 `consumeLanding()`。
/// DEBUG 的 UI 测试首页场景装了样例来源（`uiTestReadouts`，D-UI-10 第 22 条）时，快照、回填进度与今天的步数细节由它答（Release 里没有这一支）：
/// T36 起前台刷新没有结算也写快照，库里的夹具留不住。
extension AppEnvironment: ScenePort {

    /// 库里最新一行场景快照，解码后返回；还没有为 nil。
    func latestSceneSnapshot() async throws -> SceneSnapshot? {
        #if DEBUG
        if let canned = Self.uiTestReadouts {
            return canned.snapshot
        }
        #endif
        guard let row = try await store.latestSceneSnapshot() else { return nil }
        return try SceneSnapshotCodec.decode(row.payload)
    }

    /// 最新一行快照挂的是不是「还没有结算」的周期号（例外 E3）；没有快照为 false。
    func latestSceneSnapshotIsUnsettled() async throws -> Bool {
        #if DEBUG
        if let canned = Self.uiTestReadouts {
            return canned.snapshotIsUnsettled
        }
        #endif
        guard let row = try await store.latestSceneSnapshot() else { return false }
        return row.cycleID == AppCoreConstants.Scene.unsettledCycleID
    }

    /// 首次回填的进度记录（场景屏的首跑一句与细线，裁定 R-P6-24、A11）；还没判定为 nil。
    func backfillProgress() async -> BackfillProgress? {
        #if DEBUG
        if let canned = Self.uiTestReadouts {
            return canned.backfillProgress
        }
        #endif
        return await backfill.progress()
    }

    /// The first-run page's probe (UI plan lane 3; AppEnvironment+FirstDay.swift): the same answer the onboarding's last page had,
    /// so the two never contradict each other. Not in the UI tests' Home scenarios (their canned day has no history to probe).
    func nightHistory() async -> NightHistorySummary? {
        #if DEBUG
        if Self.uiTestReadouts != nil, DebugFirstPicture.current == nil {
            return nil
        }
        #endif
        return await probeNightHistory()
    }

    /// 今天的步数细节（例外 E5）：场景服务只读地重算，按组合根的时钟。
    func todayDetail() async -> SceneTodayDetail? {
        #if DEBUG
        if let canned = Self.uiTestReadouts {
            return canned.todayDetail
        }
        #endif
        return await scene.todayDetail(at: now())
    }

    func consumeLanding() {
        pendingLanding = nil
    }

    /// 点开了一条通知（默认动作，不是「有用 / 无关」）：急性与周报留一张落点卡片；走动提醒、未知 id 不留，也不清掉已有的那张。
    /// 已送出的记录之外，算上预约着、已过送达时刻还没确认的那条周报（`NotificationCoordinator.landingRecords`）；R3 改写过的急性
    /// 通知显示改写后的一版（`landingRevisions`）；an acute push whose cluster had later red nights shows the latest of them
    /// (`landingUpdates`, decision 12 F3). 读库失败只记日志。
    func receiveNotificationTap(id: String) async {
        do {
            let records = try await NotificationCoordinator.landingRecords(store: store, defaults: defaults, at: now())
            // R3 改写读不到不挡落点：按原文显示。The same for the cluster's later nights.
            let revisions = (try? await NotificationCoordinator.landingRevisions(store: store)) ?? []
            let updates = (try? await NotificationCoordinator.landingUpdates(store: store)) ?? []
            guard let landing = NotificationLandingResolver.landing(
                notificationID: id, records: records, revisions: revisions, updates: updates, language: AppLanguage.current
            ) else {
                logger.notice("点开的通知没有落点（走动提醒或找不到记录），不留卡片")
                return
            }
            pendingLanding = landing
        } catch {
            logger.error("读取已送出的通知失败，不留落点：\(String(describing: error), privacy: .public)")
        }
    }

    /// 通知中心代理（不在主 actor）转来的入口：组合根建不起来只记日志（与「有用 / 无关」同一取舍）。
    static func receiveNotificationTap(id: String) async {
        do {
            try await shared().receiveNotificationTap(id: id)
        } catch {
            Logger(subsystem: "com.longroad.app", category: "app-environment")
                .error("点开通知时组合根启动失败：\(String(describing: error), privacy: .public)")
        }
    }
}
