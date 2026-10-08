import AppCore
import AppPresentation
import Foundation
import Ingestion
import os
import SceneEngine

/// 阶段 6 第 7.1 节：组合根遵守 `ScenePort`。快照、回填阶段与反馈只转发；通知落点（裁定 R-P6-12，Task 9）在这里：点开通知本身
///（`NotificationResponseAdapter` 的默认动作）→ `receiveNotificationTap(id:)` 找到送出时的记录、按此刻的 app 语言重新渲染，存进
/// `pendingLanding`（存储属性在 `AppEnvironment.swift`）；场景屏读到即 `consumeLanding()`。
extension AppEnvironment: ScenePort {

    /// 库里最新一行场景快照，解码后返回；还没有为 nil。
    func latestSceneSnapshot() async throws -> SceneSnapshot? {
        guard let row = try await store.latestSceneSnapshot() else { return nil }
        return try SceneSnapshotCodec.decode(row.payload)
    }

    /// 首次回填走到哪一步（场景屏的首跑状态，裁定 R-P6-24）；还没判定为 nil。
    func backfillPhase() async -> BackfillProgress.Phase? {
        await backfill.progress()?.phase
    }

    func consumeLanding() {
        pendingLanding = nil
    }

    /// 点开了一条通知（默认动作，不是「有用 / 无关」）：急性与周报留一张落点卡片；走动提醒、未知 id 不留，也不清掉已有的那张。
    /// 已送出的记录之外，算上预约着、已过送达时刻还没确认的那条周报（`NotificationCoordinator.landingRecords`）；R3 改写过的急性
    /// 通知显示改写后的一版（`landingRevisions`）。读库失败只记日志。
    func receiveNotificationTap(id: String) async {
        do {
            let records = try await NotificationCoordinator.landingRecords(store: store, defaults: defaults, at: now())
            // R3 改写读不到不挡落点：按原文显示。
            let revisions = (try? await NotificationCoordinator.landingRevisions(store: store)) ?? []
            guard let landing = NotificationLandingResolver.landing(
                notificationID: id, records: records, revisions: revisions, language: AppLanguage.current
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
