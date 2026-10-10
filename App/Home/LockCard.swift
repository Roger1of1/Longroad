import AppPresentation
import SwiftUI

/// 锁定首页的卡（D-UI-10 第 11 条，A6；样稿 unlock-settings-methods 的 `homeLocked`：线稿下面一张索引卡 + 一句数据留在手机上的话）。
/// 取代阶段 6 的锁定叠层（`LockedOverlay`）：标识沿用 `locked.*`（UI 测试与审计按它定位）。
///
/// - 卡头：锁的图标、小型大写「Free trial」（产品退款时「Longroad Unlock」）+ 时刻（「Not started」「Ended Thu, Oct 9」「Refunded …」）。
/// - 正文：原因相关的标题与说明（`LockReason+Copy`，来源中立，R-P6-36），主按钮（从没试用过「Start free trial」，否则「Unlock」——
///   都先开付费墙，试用要先在付费墙上看条款，R-P6-8）与「Restore purchases」，下面一道横线隔开两个钢笔链接：「What's included」（付费墙）
///   与「Settings」（锁定时设置照常可用，导出与删除随时可做，R-P6-9）。
/// - 卡外一句「Your data stays on this iPhone…」，页边是手机的图标。
/// - 不显示任何上次的数据（R-P5-B6）；按钮与链接由调用方接（付费墙、恢复购买、设置都在场景屏上弹）。一律可折行、不缩字。
struct LockCard: View {
    let reason: LockReason
    /// 试用结束 / 购买撤销的时刻（`SceneScreenModel.lockedSince`）；从没试用过为 nil。
    let since: Date?
    let onPrimary: () -> Void
    let onRestore: () -> Void
    let onIncluded: () -> Void
    let onSettings: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 18) {
            IndexCard(mark: .lock, label: Text(labelKey), stamp: stamp, isRuled: false) {
                LockCardBody(reason: reason, onPrimary: onPrimary, onRestore: onRestore, onIncluded: onIncluded, onSettings: onSettings)
            }
            .accessibilityIdentifier(AccessibilityID.Locked.overlay)
            .padding(.horizontal, NotebookMetrics.trailingGutter)
            MarginRow(alignment: .top) {
                MarkImage(.phone)
                    .frame(width: NotebookMetrics.smallIcon, height: NotebookMetrics.smallIcon)
                    .foregroundStyle(NotebookColor.ink.color)
                    .padding(.top, 2)
                    .accessibilityHidden(true)
            } content: {
                Text("locked.dataNote")
                    .notebookText(.fine)
                    .fixedSize(horizontal: false, vertical: true)
                    .padding(.trailing, NotebookMetrics.trailingGutter)
            }
        }
    }

    /// 卡头的标签：试用（没开始过、已结束）说「Free trial」，购买被撤销说产品名。
    private var labelKey: LocalizedStringKey {
        switch reason {
        case .trialAvailable, .trialEnded: "locked.card.trial"
        case .refunded: "locked.card.unlock"
        }
    }

    /// 卡头的时刻：还没开始；结束于某天；退款于某天（时刻不知道时不写）。
    private var stamp: Text? {
        switch reason {
        case .trialAvailable:
            return Text("locked.card.notStarted")
        case .trialEnded:
            return since.map { date in Text("locked.card.ended \(date, format: .dateTime.weekday(.abbreviated).month(.abbreviated).day())") }
        case .refunded:
            return since.map { date in Text("locked.card.refunded \(date, format: .dateTime.weekday(.abbreviated).month(.abbreviated).day())") }
        }
    }
}

/// 卡的正文：标题、说明、两颗按钮、两个链接。
private struct LockCardBody: View {
    let reason: LockReason
    let onPrimary: () -> Void
    let onRestore: () -> Void
    let onIncluded: () -> Void
    let onSettings: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            Text(reason.titleKey)
                .notebookText(.cardHeadline)
                .fixedSize(horizontal: false, vertical: true)
                .accessibilityAddTraits(.isHeader)
                .padding(.top, 6)
            Text(reason.messageKey)
                .notebookText(.body, color: NotebookColor.ink2)
                .fixedSize(horizontal: false, vertical: true)
                .padding(.top, 8)
            ViewThatFits(in: .horizontal) {
                HStack(spacing: 4) { buttons }
                VStack(alignment: .leading, spacing: 4) { buttons }
            }
            .padding(.top, 16)
            NotebookRuleLine()
                .padding(.top, 6)
            ViewThatFits(in: .horizontal) {
                HStack(spacing: 4) { links }
                VStack(alignment: .leading, spacing: 0) { links }
            }
            .padding(.leading, -6)
        }
    }

    @ViewBuilder
    private var buttons: some View {
        Button(action: onPrimary) {
            Text(reason.primaryActionKey)
        }
        .buttonStyle(.notebookPrimary)
        .accessibilityIdentifier(AccessibilityID.Locked.primaryButton)
        Button(action: onRestore) {
            Text("paywall.action.restore")
        }
        .buttonStyle(.notebookSecondary)
        .accessibilityIdentifier(AccessibilityID.Locked.restoreButton)
    }

    @ViewBuilder
    private var links: some View {
        Button(action: onIncluded) {
            Text("locked.included")
        }
        .buttonStyle(.notebookLink(.regular))
        .accessibilityIdentifier(AccessibilityID.Locked.includedButton)
        Button(action: onSettings) {
            Text("common.settings")
        }
        .buttonStyle(.notebookLink(.regular))
        .accessibilityIdentifier(AccessibilityID.Locked.settingsButton)
    }
}

/// 卡里的一道印刷横线（铺满正文列；`NotebookRule` 是页面上的，从页边起算，卡里不合用）。
private struct NotebookRuleLine: View {
    var body: some View {
        Rectangle()
            .fill(NotebookColor.rule.color)
            .frame(height: NotebookMetrics.hairline)
            .accessibilityHidden(true)
    }
}

#if DEBUG
/// 预览：试用已结束、从没试用过；浅色与深色各一份。
private struct LockCardPreview: View {
    var body: some View {
        ScrollView {
            VStack(spacing: 32) {
                LockCard(reason: .trialEnded, since: Date(), onPrimary: {}, onRestore: {}, onIncluded: {}, onSettings: {})
                LockCard(reason: .trialAvailable, since: nil, onPrimary: {}, onRestore: {}, onIncluded: {}, onSettings: {})
            }
            .padding(.top, 24)
        }
        .notebookPage(pattern: .grid(offset: NotebookMetrics.homeGridOffset))
    }
}

#Preview("Lock card, light") {
    LockCardPreview()
}

#Preview("Lock card, dark") {
    LockCardPreview()
        .preferredColorScheme(.dark)
}
#endif
