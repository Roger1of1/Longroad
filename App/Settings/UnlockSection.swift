import AppCore
import AppPresentation
// `manageSubscriptionsSheet(isPresented:)` (Apple's manage-subscriptions sheet) is StoreKit's SwiftUI modifier. Nothing else here
// touches StoreKit: the purchase goes through `EntitlementPort`.
import StoreKit
import SwiftUI

/// 设置的购买一节「Longroad plans」（阶段 6 第 3.4 节；样稿 `p-set` 的 `unlockSection`; three tiers since 20 November 2026）：此刻的权益一行
///（`PurchaseStatus`）——
///
/// - The yearly plan's free trial：Free trial ··· ends Dec 4，下面一排成组的刻痕（14 道里数到今天）与「Day 6 of 14」（`TrialDates`），
///   and whether it turns into the yearly plan or ends (auto-renew).
/// - A paid plan：Yearly plan / Monthly plan ··· renews Nov 30, 2027 (or ends …, auto-renew off; or "until …" when StoreKit gave no
///   renewal info); in Apple's billing grace period a line asking to update the payment details.
/// - Lifetime ··· ✓ yours for good.
/// - 试用结束 / subscription ended：Free trial / Subscription ··· ended Oct 9 ——「Nightly sync and hillside updates are paused.」
/// - 从没买过：Free trial ··· not started ——「The yearly plan starts with a free trial.」
/// - 退款：标题与说明同锁定卡（`LockReason+Copy`）。还没判定：Checking purchase status。
///
/// 下面一行钢笔链接：the paywall (locked:「Start free trial」 or「See plans」; a subscriber:「See other plans」, to move to another plan or
/// buy the lifetime)，「Manage subscription」 (Apple's sheet: cancel, change plan, billing; `PurchaseStatus.offersManageSubscription`)
/// and「Restore purchases」（指南 3.1.1 的第三处入口；除终身外都有）。设置不读商品，不写价格。恢复的结果写成状态行（没找到、连不上），
/// 不弹提示框。脚注：导出、导入、删除不看方案（R-P6-9）。
struct UnlockSection: View {
    private let port: any EntitlementPort
    @State private var model: PaywallModel
    @State private var showsPaywall = false
    @State private var showsManageSubscriptions = false
    /// 上一次恢复结束时的权益状态：恢复的结果只在状态还是它时显示（之后在付费墙里买了、开了试用，结果就不再适用）。
    @State private var restoreSettledStatus: PurchaseStatus?

    init(port: any EntitlementPort) {
        self.port = port
        _model = State(initialValue: PaywallModel(port: port, entryPoint: .settings))
    }

    var body: some View {
        IndexSection(
            mark: .tag, title: Text("paywall.purchase.header"), footnote: Text("paywall.purchase.footer"),
            style: .card(seed: SettingsCardSeed.purchase)
        ) {
            UnlockStatusRow(status: status, entitlement: port.entitlement)
                .accessibilityIdentifier(AccessibilityID.Paywall.purchaseSection)
            if status.offersPurchase || status.offersRestore || status.offersManageSubscription {
                RuledActions {
                    actions
                }
            }
            restoreOutcome
        }
        .sheet(isPresented: $showsPaywall) {
            PaywallSheet(entryPoint: .settings)
        }
        .manageSubscriptionsSheet(isPresented: $showsManageSubscriptions)
    }

    private var status: PurchaseStatus {
        PurchaseStatus(entitlement: port.entitlement)
    }

    @ViewBuilder
    private var actions: some View {
        if status.offersPurchase {
            Button {
                showsPaywall = true
            } label: {
                Text(purchaseKey)
            }
            .buttonStyle(.notebookLink(.regular))
            .accessibilityIdentifier(AccessibilityID.Paywall.plansButton)
        }
        if status.offersManageSubscription {
            Button {
                showsManageSubscriptions = true
            } label: {
                Text("paywall.action.manage")
            }
            .buttonStyle(.notebookLink(.regular))
            .accessibilityIdentifier(AccessibilityID.Paywall.manageButton)
        }
        if status.offersRestore {
            Button {
                Task {
                    await model.restore()
                    restoreSettledStatus = status
                }
            } label: {
                Text("paywall.action.restore")
            }
            .buttonStyle(.notebookLink(.regular))
            .disabled(model.isWorking)
            .accessibilityIdentifier(AccessibilityID.Paywall.restoreButton)
        }
    }

    /// 恢复进行中「Checking purchase status」；没恢复到（没有可恢复的 / 连不上 App Store）写原因——只在权益状态还是恢复结束时那样时写：
    /// 本节的模型不买（买在付费墙自己的模型里），它的 `failure` 不会因为后来买了、开了试用而清掉。A subscriber's restore finds the plan
    /// it already has: no failure.
    @ViewBuilder
    private var restoreOutcome: some View {
        if model.isWorking {
            StatusLine(Text("paywall.purchase.checking"))
                .padding(.leading, NotebookMetrics.textLeading)
                .padding(.trailing, 24)
                .padding(.top, 8)
        } else if let failure = model.failure, restoreSettledStatus == status {
            StatusLine(Text(failure.messageKey), headline: Text(failure.titleKey))
                .padding(.leading, NotebookMetrics.textLeading)
                .padding(.trailing, 24)
                .padding(.top, 8)
        }
    }

    /// 开付费墙的链接：锁定且从没买过是「Start free trial」，其余锁定「See plans」，a subscriber「See other plans」。
    private var purchaseKey: LocalizedStringKey {
        switch status {
        case .locked(let reason): reason.primaryActionKey
        case .subscribed, .pending, .lifetime: "paywall.action.otherPlans"
        }
    }
}

/// 权益那一行（样稿 `.ln` + `.ln-sub`）：名字、点线引导、值，下面一行说明或刻痕；一条印刷横线。读屏当一句读。
private struct UnlockStatusRow: View {
    let status: PurchaseStatus
    let entitlement: EntitlementState?

    var body: some View {
        switch status {
        case .pending:
            UnlockRowLayout(title: Text("paywall.purchase.checking")) {
                EmptyView()
            } detail: {
                EmptyView()
            }
        case .subscribed(let subscription) where subscription.isTrial:
            UnlockRowLayout(title: Text("paywall.terms.trial")) {
                Text("settings.unlock.ends \(subscription.accessEndsAt, format: .dateTime.month(.abbreviated).day())")
                    .notebookText(.secondary)
            } detail: {
                VStack(alignment: .leading, spacing: 4) {
                    TrialProgress(dates: TrialDates(start: subscription.periodStart, end: subscription.expiresAt))
                    Text(Self.trialRenewalKey(subscription))
                        .notebookText(.fine)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
        case .subscribed(let subscription):
            UnlockRowLayout(title: Text(Self.planKey(subscription.product))) {
                PlanDateValue(subscription: subscription)
            } detail: {
                if subscription.inGracePeriod {
                    Text("settings.unlock.billingIssue")
                        .notebookText(.fine)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
        case .lifetime:
            UnlockRowLayout(title: Text("paywall.plan.lifetime")) {
                LifetimeValue()
            } detail: {
                EmptyView()
            }
        case .locked(let reason):
            lockedRow(reason)
        }
    }

    @ViewBuilder
    private func lockedRow(_ reason: LockReason) -> some View {
        switch reason {
        case .neverSubscribed:
            UnlockRowLayout(title: Text("paywall.terms.trial")) {
                Text("settings.unlock.notStarted")
                    .notebookText(.secondary)
            } detail: {
                Text("settings.unlock.trialNote")
                    .notebookText(.fine)
                    .fixedSize(horizontal: false, vertical: true)
            }
        case .trialEnded, .subscriptionEnded:
            UnlockRowLayout(title: Text(Self.endedTitleKey(reason))) {
                endedValue
            } detail: {
                Text("settings.unlock.paused")
                    .notebookText(.fine)
            }
        case .refunded:
            UnlockRowLayout(title: Text(reason.titleKey)) {
                EmptyView()
            } detail: {
                Text(reason.messageKey)
                    .notebookText(.fine)
            }
        }
    }

    @ViewBuilder
    private var endedValue: some View {
        if let ended = entitlement?.lockStart {
            Text("settings.unlock.ended \(ended, format: .dateTime.month(.abbreviated).day())")
                .notebookText(.secondary)
        }
    }

    /// The ended row's name: the free trial, or the subscription.
    static func endedTitleKey(_ reason: LockReason) -> LocalizedStringKey {
        reason == .trialEnded ? "paywall.terms.trial" : "settings.unlock.subscription"
    }

    static func planKey(_ product: EntitlementProduct) -> LocalizedStringKey {
        switch product {
        case .yearly: "settings.unlock.plan.yearly"
        case .monthly: "settings.unlock.plan.monthly"
        case .lifetime: "paywall.plan.lifetime"
        }
    }

    /// Under the trial's tally: it turns into the yearly plan, it ends (auto-renew off), or nothing known.
    static func trialRenewalKey(_ subscription: EntitlementSubscription) -> LocalizedStringKey {
        switch subscription.willRenew {
        case true?: "settings.unlock.trialRenews"
        case false?: "settings.unlock.trialEnds"
        case nil: "settings.unlock.trialManage"
        }
    }
}

/// A paid plan's date: renews on, ends on (auto-renew off), or until (no renewal info); in a billing grace period, until its end.
private struct PlanDateValue: View {
    let subscription: EntitlementSubscription

    var body: some View {
        let format: Date.FormatStyle = .dateTime.year().month(.abbreviated).day()
        let date: Date = subscription.inGracePeriod ? subscription.accessEndsAt : subscription.expiresAt
        Group {
            if subscription.inGracePeriod || subscription.willRenew == nil {
                Text("settings.unlock.until \(date, format: format)")
            } else if subscription.willRenew == true {
                Text("settings.unlock.renews \(date, format: format)")
            } else {
                Text("settings.unlock.ends \(date, format: format)")
            }
        }
        .notebookText(.secondary)
    }
}

/// 试用中的刻痕：14 道里数到今天（成组的刻痕）+「Day 6 of 14」。
private struct TrialProgress: View {
    let dates: TrialDates

    var body: some View {
        let day: Int = dates.day(at: AppClock.now(), calendar: .autoupdatingCurrent)
        HStack(alignment: .center, spacing: 9) {
            TallyGates(total: dates.lengthDays, counted: day)
            Text("settings.unlock.day \(day) \(dates.lengthDays)")
                .notebookText(.fine)
                .fixedSize(horizontal: false, vertical: true)
        }
    }
}

/// 终身的值：钢笔蓝的勾 +「Yours for good」（墨色）。
private struct LifetimeValue: View {
    @ScaledMetric(relativeTo: .body) private var checkSize: CGFloat = 18

    var body: some View {
        HStack(alignment: .center, spacing: 4) {
            MarkImage(.check)
                .frame(width: checkSize, height: checkSize)
                .foregroundStyle(NotebookColor.pen.color)
            Text("settings.unlock.forGood")
                .notebookText(.secondary, color: .ink)
        }
    }
}

/// 一行的版面：正文列里名字（16.5）、点线引导、值；下面一行说明（可空）；底下一条横线。至少 46 高。辅助功能字号下与 `RuledRow`
/// 一样上下叠：名字在上、值在下，不画点线（不挤扁名字）。
private struct UnlockRowLayout<Value: View, Detail: View>: View {
    let title: Text
    let value: Value
    let detail: Detail

    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    init(title: Text, @ViewBuilder value: () -> Value, @ViewBuilder detail: () -> Detail) {
        self.title = title
        self.value = value()
        self.detail = detail()
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            line
            detail
        }
        .padding(.vertical, 12)
        .padding(.leading, NotebookMetrics.textLeading)
        .padding(.trailing, NotebookMetrics.trailingGutter)
        .frame(maxWidth: .infinity, minHeight: 46, alignment: .leading)
        .overlay(alignment: .bottom) {
            NotebookRule()
        }
        .accessibilityElement(children: .combine)
    }

    /// 名字 · 点线 · 值；辅助功能字号上下叠、不画点线。
    @ViewBuilder
    private var line: some View {
        if dynamicTypeSize.isAccessibilitySize {
            VStack(alignment: .leading, spacing: 4) {
                titleText
                value
            }
        } else {
            HStack(alignment: .firstTextBaseline, spacing: 6) {
                titleText
                DottedLeader()
                    .stroke(NotebookColor.ink3.color.opacity(0.5), style: StrokeStyle(lineWidth: 1.5, lineCap: .round, dash: [0, 3.5]))
                    .frame(minWidth: 10, maxWidth: .infinity)
                    .frame(height: 1.5)
                    .accessibilityHidden(true)
                value
                    .layoutPriority(1)
            }
        }
    }

    private var titleText: some View {
        title
            .notebookFont(NotebookFont.lead)
            .foregroundStyle(NotebookColor.ink.color)
            .fixedSize(horizontal: false, vertical: true)
    }
}
