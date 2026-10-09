import Foundation
import VitalsCore

/// 点开通知 → 落点卡片的内容（阶段 6 裁定 R-P6-12）。纯函数。
///
/// 只认急性（`acute.<周期号>`）与周报（`weekly.<周序号>`）：它们送出时记了 `NotificationRecord`（`notificationSent` 事件；预约着、
/// 已过送达时刻还没确认的周报由调用方补进 `records`，`NotificationCoordinator.landingRecords`）。正文按 `language` 重新渲染，与预约时
/// 同一个 `NotificationCopy.render`——记录里只存结构化的 `NotificationFacts`，不存文字。走动提醒（`focus.walk.*`）与未知 id 没有落点。
///
/// R3 改写过的急性通知（`notificationRevised` 事件，`NotificationCoordinator.landingRevisions`）落点换成改写后的「短暂扰动，已恢复」
///（规格 7.1「通知历史改写」；2026-10-08 接上——之前改写只落事件、没有任何地方读，点开仍是原文）。
public enum NotificationLandingResolver {

    /// 急性与周报的 id → 送出时记下的那条记录（同 id 多条取最后一条：`records` 按记录时刻升序），按 language 重新渲染；
    /// 急性记录在 `revisions` 里有改写 → 改写后的标题与正文（`isRevised`）。走动 id、未知 id、找不到记录 → nil。
    public static func landing(
        notificationID: String, records: [NotificationRecord], revisions: [NotificationRevision] = [], language: CopyLanguage
    ) -> NotificationLanding? {
        let prefixes = [AppCoreConstants.Notification.acuteIDPrefix, AppCoreConstants.Notification.weeklyIDPrefix]
        guard prefixes.contains(where: { notificationID.hasPrefix($0) }),
              let record = records.last(where: { $0.id == notificationID }) else { return nil }
        if record.isAcute, let revision = revisions.last(where: { $0.notificationID == record.id }) {
            let revised = NotificationCopy.renderRevision(label: revision.label, language: language)
            return NotificationLanding(
                notificationID: record.id, kind: record.kind, title: revised.title, body: revised.body, isRevised: true
            )
        }
        let copy = NotificationCopy.render(record.facts, language: language)
        return NotificationLanding(notificationID: record.id, kind: record.kind, title: copy.title, body: copy.body)
    }
}
