import AppPresentation
import SwiftUI

/// 锁定叠层（阶段 6 第 3.3、3.5 节；裁定 R-P6-8、R-P6-9）：叠在线稿场景上的一张居中卡片——原因相关的标题与说明、主按钮（从没试用过是
/// Start Free Trial，否则 Unlock；都开付费墙，试用要先在付费墙上看条款）、Restore Purchases、What's Included（开付费墙）、Settings
///（开设置；锁定时设置照常可用，导出与删除随时可做）。独占场景屏的叠层行；不显示任何上次的数据（场景画线稿，R-P5-B6）。
///
/// 卡片之外不接点按：单击场景开付费墙由场景屏处理（R-P6-31 的过渡接线，T9 由 `SceneChrome` 接上）。卡片居中，不与左上的设置按钮和
/// 底部的两个入口重叠。字号上限与场景屏的叠层同一档（第 4 节：不让字盖掉整幅画）。
///
/// 跨车道视图桩（Task 1）：init 签名经地基闸冻结，Task 4 只改 body 与私有成员（What's Included 与 Settings 由叠层自己弹出）。
struct LockedOverlay: View {
    let reason: LockReason
    let onUnlock: () -> Void
    let onRestore: () -> Void
    @State private var showsIncluded = false
    @State private var showsSettings = false

    var body: some View {
        card
            // 上限只给卡片：弹出的付费墙与设置不设上限（第 4 节）。
            .dynamicTypeSize(...ChromeMetrics.sceneChromeDynamicTypeLimit)
            .padding(ChromeMetrics.screenPadding)
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .sheet(isPresented: $showsIncluded) {
                PaywallSheet(entryPoint: .locked)
            }
            .sheet(isPresented: $showsSettings) {
                SettingsScreen()
            }
    }

    private var card: some View {
        VStack(alignment: .leading, spacing: ChromeMetrics.itemSpacing) {
            Text(reason.titleKey)
                .font(.title2)
                .bold()
                .fixedSize(horizontal: false, vertical: true)
                .accessibilityAddTraits(.isHeader)
            Text(reason.messageKey)
                .foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)
            Button(action: onUnlock) {
                Text(reason.primaryActionKey)
                    .frame(maxWidth: .infinity, minHeight: ChromeMetrics.minimumHitTarget)
            }
            .buttonStyle(.glassProminent)
            .accessibilityIdentifier(AccessibilityID.Locked.primaryButton)
            Button(action: onRestore) {
                Text("paywall.action.restore")
                    .frame(maxWidth: .infinity, minHeight: ChromeMetrics.minimumHitTarget)
            }
            .buttonStyle(.glass)
            .accessibilityIdentifier(AccessibilityID.Locked.restoreButton)
            HStack {
                Button("locked.included") { showsIncluded = true }
                    .accessibilityIdentifier(AccessibilityID.Locked.includedButton)
                Spacer(minLength: ChromeMetrics.itemSpacing)
                Button("common.settings") { showsSettings = true }
                    .accessibilityIdentifier(AccessibilityID.Locked.settingsButton)
            }
            .frame(minHeight: ChromeMetrics.minimumHitTarget)
            FootnoteText("locked.dataNote")
        }
        .padding(ChromeMetrics.screenPadding)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(.regularMaterial, in: .rect(cornerRadius: ChromeMetrics.cornerRadius))
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier(AccessibilityID.Locked.overlay)
    }
}
