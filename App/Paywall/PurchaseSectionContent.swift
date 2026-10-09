import AppCore
import AppPresentation
import SwiftUI

/// 设置购买节的本体（`PurchaseSection` 带着组合根构造；阶段 6 第 3.4 节）。
///
/// 状态来自端口此刻的权益（`PurchaseStatus`）：试用中「Free Trial Ends」+ 到期日，已解锁「Unlocked」，锁定显示原因（与锁定叠层同一张表）。
/// 试用中与锁定时有开付费墙的按钮（试用中也能提前买），除已解锁外都有恢复购买（指南 3.1.1 的第三处入口；结果与付费墙同一映射，
/// `PaywallModel`，这里不读商品）。锁定时整个设置照常可用（R-P6-9），脚注写明。
struct PurchaseSectionContent: View {
    private let port: any EntitlementPort
    @State private var model: PaywallModel
    @State private var showsPaywall = false

    init(port: any EntitlementPort) {
        self.port = port
        _model = State(initialValue: PaywallModel(port: port, entryPoint: .settings))
    }

    var body: some View {
        Section {
            statusRow
                .accessibilityElement(children: .combine)
                .accessibilityIdentifier(AccessibilityID.Paywall.purchaseSection)
                // 弹层挂在一行上：挂在 Section 上会分到每一行。
                .sheet(isPresented: $showsPaywall) {
                    PaywallSheet(entryPoint: .settings)
                }
                .alert(failureTitle, isPresented: $model.isShowingFailure, presenting: model.failure) { _ in
                    Button("common.ok", role: .cancel) {}
                } message: { failure in
                    Text(failure.messageKey)
                }
            if status.offersPurchase {
                Button(purchaseKey) {
                    showsPaywall = true
                }
                .accessibilityIdentifier(AccessibilityID.Paywall.unlockButton)
            }
            if status.offersRestore {
                restoreButton
            }
        } header: {
            Text("paywall.purchase.header").sectionCaption()
        } footer: {
            Text("paywall.purchase.footer").sectionCaption()
        }
    }

    private var status: PurchaseStatus {
        PurchaseStatus(entitlement: port.entitlement)
    }

    @ViewBuilder
    private var statusRow: some View {
        switch status {
        case .pending:
            HStack {
                Text("paywall.purchase.checking")
                Spacer()
                ProgressView()
            }
        case .trial(let endsAt):
            LabeledContent("paywall.purchase.trialEnds") {
                Text(endsAt, format: .dateTime.month(.abbreviated).day())
            }
        case .unlocked:
            HStack(spacing: ChromeMetrics.itemSpacing) {
                Image(systemName: "checkmark.seal")
                    .foregroundStyle(.tint)
                    .accessibilityHidden(true)
                Text("paywall.purchase.unlocked")
                    .fixedSize(horizontal: false, vertical: true)
                    .frame(maxWidth: .infinity, alignment: .leading)
            }
        case .locked(let reason):
            Text(reason.titleKey)
        }
    }

    /// 开付费墙的按钮：锁定且从没试用过是「Start Free Trial」，其余（试用中、试用结束、退款）是「Unlock」。
    private var purchaseKey: LocalizedStringKey {
        guard case .locked(let reason) = status else { return "paywall.action.unlock" }
        return reason.primaryActionKey
    }

    private var restoreButton: some View {
        Button {
            Task { await model.restore() }
        } label: {
            HStack {
                Text("paywall.action.restore")
                Spacer()
                if model.isWorking {
                    ProgressView()
                }
            }
        }
        .disabled(model.isWorking)
        .accessibilityIdentifier(AccessibilityID.Paywall.restoreButton)
    }

    /// alert 的标题（只在有失败时显示）。
    private var failureTitle: LocalizedStringKey {
        model.failure?.titleKey ?? ""
    }
}
