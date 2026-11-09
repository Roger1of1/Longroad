import AppCore
import AppPresentation
import SwiftUI

/// 设置的「Longroad Unlock」一节（阶段 6 第 3.4 节；样稿 `p-set` 的 `unlockSection`）：此刻的权益一行（`PurchaseStatus`）——
///
/// - 试用中：Free trial ··· ends Oct 18，下面一排成组的刻痕（14 道里数到今天）与「Day 6 of 14」（`TrialDates`）。
/// - 试用结束：Free trial ··· ended Oct 9 ——「Nightly sync and hillside updates are paused.」
/// - 从没试用过：Free trial ··· 14 days ——「Not started. No payment info needed.」
/// - 退款：标题与说明同锁定卡（`LockReason+Copy`）。已解锁：Unlocked ··· ✓ one-time purchase。还没判定：Checking purchase status。
///
/// 下面一行钢笔链接：开付费墙（从没试用过「Start free trial」，否则「Unlock」——设置不读商品，不写价格）与「Restore purchases」
///（指南 3.1.1 的第三处入口；除已解锁外都有，`PurchaseStatus.offersRestore`）。恢复的结果写成状态行（没找到、连不上），不弹提示框。
/// 脚注：导出、导入、删除不看解锁（R-P6-9）。
struct UnlockSection: View {
    private let port: any EntitlementPort
    @State private var model: PaywallModel
    @State private var showsPaywall = false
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
            if status.offersPurchase || status.offersRestore {
                RuledActions {
                    actions
                }
            }
            restoreOutcome
        }
        .sheet(isPresented: $showsPaywall) {
            PaywallSheet(entryPoint: .settings)
        }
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
            .accessibilityIdentifier(AccessibilityID.Paywall.unlockButton)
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
    /// 本节的模型不买（买在付费墙自己的模型里），它的 `failure` 不会因为后来解锁、开了试用而清掉。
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

    /// 开付费墙的链接：锁定且从没试用过是「Start free trial」，其余（试用中、试用结束、退款）是「Unlock」。
    private var purchaseKey: LocalizedStringKey {
        guard case .locked(let reason) = status else { return "paywall.action.unlock" }
        return reason.primaryActionKey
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
        case .trial(let endsAt):
            UnlockRowLayout(title: Text("paywall.terms.trial")) {
                Text("settings.unlock.ends \(endsAt, format: .dateTime.month(.abbreviated).day())")
                    .notebookText(.secondary)
            } detail: {
                TrialProgress(dates: TrialDates(end: endsAt, length: AppCoreConstants.Entitlement.trialLength))
            }
        case .unlocked:
            UnlockRowLayout(title: Text("paywall.purchase.unlocked")) {
                UnlockedValue()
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
        case .trialAvailable:
            UnlockRowLayout(title: Text("paywall.terms.trial")) {
                HStack(alignment: .firstTextBaseline, spacing: 3) {
                    Text(PaywallOffer.trialDays, format: .number)
                        .notebookText(.settingValue)
                    Text("paywall.terms.daysUnit")
                        .notebookText(.unit)
                }
            } detail: {
                Text("settings.unlock.notStarted")
                    .notebookText(.fine)
            }
        case .trialEnded:
            UnlockRowLayout(title: Text("paywall.terms.trial")) {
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

/// 已解锁的值：钢笔蓝的勾 +「one-time purchase」（墨色）。
private struct UnlockedValue: View {
    @ScaledMetric(relativeTo: .body) private var checkSize: CGFloat = 18

    var body: some View {
        HStack(alignment: .center, spacing: 4) {
            MarkImage(.check)
                .frame(width: checkSize, height: checkSize)
                .foregroundStyle(NotebookColor.pen.color)
            Text("settings.unlock.oneTime")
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
