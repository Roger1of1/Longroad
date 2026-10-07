import AppCore
import SwiftUI

/// app 屏底部的小入口（规格 10.6）：Open WHOOP（universal link，未装则落网页）、Open Health。深挖数据不在本 app 做。
/// Open WHOOP 只在生效的夜间来源是 WHOOP 时出现（附录 C 裁定 R-P6-36；`SceneScreenModel.showsWhoopLink`），只戴 Apple Watch 时只有 Open Health。
struct BottomLinks: View {
    let showsWhoop: Bool

    var body: some View {
        HStack(spacing: ChromeMetrics.sectionSpacing) {
            if showsWhoop, let whoop = URL(string: AppCoreConstants.Links.whoop) {
                link("scene.link.whoop", destination: whoop)
            }
            if let health = URL(string: AppCoreConstants.Links.health) {
                link("scene.link.health", destination: health)
            }
        }
        .font(.footnote)
        .foregroundStyle(.primary)
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier(AccessibilityID.Scene.bottomLinks)
    }

    /// 点击区至少 44 × 44（无障碍审计）：字小，框在字外面撑开，不改字的位置。
    private func link(_ key: LocalizedStringKey, destination: URL) -> some View {
        Link(destination: destination) {
            Text(key)
                .frame(minWidth: ChromeMetrics.minimumHitTarget, minHeight: ChromeMetrics.minimumHitTarget)
                .contentShape(.rect)
        }
    }
}
