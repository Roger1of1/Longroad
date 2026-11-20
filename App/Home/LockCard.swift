import AppPresentation
import SwiftUI

/// 锁定首页的卡（D-UI-10 第 11 条，A6；样稿 unlock-settings-methods 的 `homeLocked`：线稿下面一张索引卡 + 一句数据留在手机上的话）。
/// 取代阶段 6 的锁定叠层（`LockedOverlay`）：标识沿用 `locked.*`（UI 测试与审计按它定位）。
///
/// - One of Home's cards (D-UI-15 v3 carried to the lock card, 28 October 2026; `IndexCard`, seed `cardSeed`), between Home's
///   edges like the verdict card it stands in for; its primary button is the pen-outlined one, as Start focus.
/// - 卡头：锁的图标、小型大写「Free trial」（a subscription that ended:「Subscription」; a refund:「Purchase」）+ 时刻（「Not started」
///   「Ended Thu, Oct 9」「Refunded …」）。
/// - 正文：原因相关的标题与说明（`LockReason+Copy`，来源中立，R-P6-36），主按钮（从没买过「Start free trial」，否则「See plans」——
///   都先开付费墙，试用要先在付费墙上看条款，R-P6-8）与「Restore purchases」，下面一道横线隔开两个钢笔链接：「What's included」（付费墙）
///   与「Settings」（锁定时设置照常可用，导出与删除随时可做，R-P6-9）。
/// - 恢复购买的结果写在按钮下面一句（进行中「Checking purchase status」，没恢复到写原因；样稿「No toasts」，与设置购买节同一做法），不弹提示框。
/// - 卡外一句「Your data stays on this iPhone…」，页边是手机的图标。
/// - 不显示任何上次的数据（R-P5-B6）；按钮与链接由调用方接（付费墙、设置在场景屏上弹，恢复购买由场景屏模型做）。一律可折行、不缩字。
struct LockCard: View {
    let reason: LockReason
    /// The end of the trial or subscription, the refund (`SceneScreenModel.lockedSince`)；从没买过为 nil。
    let since: Date?
    /// 恢复购买进行中（`SceneScreenModel.isRestoring`）。
    let isRestoring: Bool
    /// 恢复购买没恢复到（`SceneScreenModel.restoreFailure`）。
    let restoreFailure: PaywallFailure?
    let onPrimary: () -> Void
    let onRestore: () -> Void
    let onIncluded: () -> Void
    let onSettings: () -> Void

    /// The lock card's card (a constant, see `NotebookMetrics` in NotebookPiece.swift).
    private static let cardSeed: Int = 2

    var body: some View {
        VStack(alignment: .leading, spacing: 18) {
            IndexCard(seed: Self.cardSeed, mark: .lock, label: Text(labelKey), stamp: stamp) {
                LockCardBody(
                    reason: reason, isRestoring: isRestoring, restoreFailure: restoreFailure, onPrimary: onPrimary, onRestore: onRestore,
                    onIncluded: onIncluded, onSettings: onSettings
                )
            }
            .accessibilityIdentifier(AccessibilityID.Locked.overlay)
            .padding(.horizontal, NotebookMetrics.pieceInset)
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

    /// 卡头的标签：试用（没开始过、已结束）说「Free trial」，a subscription that ended「Subscription」，a refund「Purchase」。
    private var labelKey: LocalizedStringKey {
        switch reason {
        case .neverSubscribed, .trialEnded: "locked.card.trial"
        case .subscriptionEnded: "locked.card.subscription"
        case .refunded: "locked.card.purchase"
        }
    }

    /// 卡头的时刻：还没开始；结束于某天；退款于某天（时刻不知道时不写）。
    private var stamp: Text? {
        switch reason {
        case .neverSubscribed:
            return Text("locked.card.notStarted")
        case .trialEnded, .subscriptionEnded:
            return since.map { date in Text("locked.card.ended \(date, format: .dateTime.weekday(.abbreviated).month(.abbreviated).day())") }
        case .refunded:
            return since.map { date in Text("locked.card.refunded \(date, format: .dateTime.weekday(.abbreviated).month(.abbreviated).day())") }
        }
    }
}

/// 卡的正文：标题、说明、两颗按钮（下面是恢复购买的那一句）、两个链接。
private struct LockCardBody: View {
    let reason: LockReason
    let isRestoring: Bool
    let restoreFailure: PaywallFailure?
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
            // Side by side or stacked, one set of buttons and links (`RowOrColumnLayout`) instead of `ViewThatFits` copies: the
            // audit's pseudo-language pass, where both had fallen back to the stacked copy, reported a clipped text on this card
            // that it could not name (Mac close-outs of 22 and 23 October 2026).
            RowOrColumnLayout(rowSpacing: 4, columnSpacing: 4) {
                buttons
            }
            .padding(.top, 16)
            restoreOutcome
            NotebookRuleLine()
                .padding(.top, 6)
            RowOrColumnLayout(rowSpacing: 4, columnSpacing: 0) {
                links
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
        .disabled(isRestoring)
        .accessibilityIdentifier(AccessibilityID.Locked.restoreButton)
    }

    /// 恢复进行中「Checking purchase status」；没恢复到（没有可恢复的 / 连不上 App Store）写原因（与 `UnlockSection` 同一说法）。
    @ViewBuilder
    private var restoreOutcome: some View {
        if isRestoring {
            StatusLine(Text("paywall.purchase.checking"))
                .padding(.top, 8)
        } else if let restoreFailure {
            StatusLine(Text(restoreFailure.messageKey), headline: Text(restoreFailure.titleKey))
                .padding(.top, 8)
        }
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
/// 预览：试用已结束（恢复没找到）、从没试用过；浅色与深色各一份。
private struct LockCardPreview: View {
    var body: some View {
        ScrollView {
            VStack(spacing: 32) {
                LockCard(
                    reason: .trialEnded, since: Date(), isRestoring: false, restoreFailure: .restoreFoundNothing,
                    onPrimary: {}, onRestore: {}, onIncluded: {}, onSettings: {}
                )
                LockCard(
                    reason: .neverSubscribed, since: nil, isRestoring: false, restoreFailure: nil,

                    onPrimary: {}, onRestore: {}, onIncluded: {}, onSettings: {}
                )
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
