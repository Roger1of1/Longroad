import AppCore
import SwiftUI

/// app 屏底部的小入口（规格 10.6）：Open WHOOP（universal link，未装则落网页）、Open Health。深挖数据不在本 app 做。
/// Open WHOOP 只在生效的夜间来源是 WHOOP 时出现（附录 C 裁定 R-P6-36；`SceneScreenModel.showsWhoopLink`），只戴 Apple Watch 时只有 Open Health。
struct BottomLinks: View {
    let showsWhoop: Bool

    var body: some View {
        HStack(spacing: ChromeMetrics.sectionSpacing) {
            if showsWhoop, let whoop = URL(string: AppCoreConstants.Links.whoop) {
                Link("scene.link.whoop", destination: whoop)
            }
            if let health = URL(string: AppCoreConstants.Links.health) {
                Link("scene.link.health", destination: health)
            }
        }
        .font(.footnote)
        .foregroundStyle(.secondary)
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier(AccessibilityID.Scene.bottomLinks)
    }
}
