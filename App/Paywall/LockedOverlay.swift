import AppPresentation
import SwiftUI
import UIKit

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
        // 放得下就居中显示；大字号或长译文放不下时卡片可滚动，不截字（无障碍审计）。
        ViewThatFits(in: .vertical) {
            card
            ScrollView {
                card
            }
            .scrollBounceBehavior(.basedOnSize)
        }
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
                .foregroundStyle(.primary)
                .fixedSize(horizontal: false, vertical: true)
            Button(action: onUnlock) {
                buttonText(reason.primaryActionKey)
            }
            .buttonStyle(.glassProminent)
            .accessibilityIdentifier(AccessibilityID.Locked.primaryButton)
            Button(action: onRestore) {
                buttonText("paywall.action.restore")
            }
            .buttonStyle(.glass)
            .accessibilityIdentifier(AccessibilityID.Locked.restoreButton)
            // 两个次要入口一行放得下就并排，放不下（大字号、长译文）就上下排。
            ViewThatFits(in: .horizontal) {
                HStack {
                    includedButton
                    Spacer(minLength: ChromeMetrics.itemSpacing)
                    settingsButton
                }
                VStack(alignment: .leading, spacing: 0) {
                    includedButton
                    settingsButton
                }
            }
            FootnoteText("locked.dataNote")
        }
        .padding(ChromeMetrics.screenPadding)
        .frame(maxWidth: .infinity, alignment: .leading)
        // 不透明底（Mac 第四轮无障碍审计：半透明材质上的字会随底下的线稿变淡）。阴影只给底板（第五轮：挂在整张卡上会给每个字描一圈灰影，
        // 字和按钮的对比度全不够）。
        .background {
            RoundedRectangle(cornerRadius: ChromeMetrics.cornerRadius)
                .fill(Color(uiColor: .systemBackground))
                .shadow(color: .black.opacity(0.12), radius: ChromeMetrics.itemSpacing, y: ChromeMetrics.itemSpacing / 3)
        }
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier(AccessibilityID.Locked.overlay)
    }

    /// 主次两个按钮的字：可折行，按钮随字变高（不截断）。
    private func buttonText(_ key: LocalizedStringKey) -> some View {
        Text(key)
            .multilineTextAlignment(.center)
            .fixedSize(horizontal: false, vertical: true)
            .frame(maxWidth: .infinity, minHeight: ChromeMetrics.minimumHitTarget)
    }

    private var includedButton: some View {
        Button {
            showsIncluded = true
        } label: {
            linkText("locked.included")
        }
        .accessibilityIdentifier(AccessibilityID.Locked.includedButton)
    }

    private var settingsButton: some View {
        Button {
            showsSettings = true
        } label: {
            linkText("common.settings")
        }
        .accessibilityIdentifier(AccessibilityID.Locked.settingsButton)
    }

    /// 两个次要入口的字：链接色用 `ChromeColors.linkText`（系统蓝在白卡上对比度不够，第六轮审计）。
    private func linkText(_ key: LocalizedStringKey) -> some View {
        Text(key)
            .foregroundStyle(ChromeColors.linkText)
            .fixedSize(horizontal: false, vertical: true)
            .frame(minHeight: ChromeMetrics.minimumHitTarget)
            .contentShape(.rect)
    }
}
