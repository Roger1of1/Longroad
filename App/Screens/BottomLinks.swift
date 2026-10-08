import AppCore
import SwiftUI

/// app 屏底部的小入口（规格 10.6）：Open WHOOP（universal link，未装则落网页）、Open Health。深挖数据不在本 app 做。
/// Open WHOOP 只在生效的夜间来源是 WHOOP 时出现（附录 C 裁定 R-P6-36；`SceneScreenModel.showsWhoopLink`），只戴 Apple Watch 时只有 Open Health。
/// 2026-10-08 起最前面是「我的感觉」（感觉打卡与身体不适，`CheckInSheet`；灰盒，位置随 UI 定稿再定）。
/// 一行放得下就并排，放不下（大字号、长译文、双倍长度伪语言下三个一起）就上下排——不截断（无障碍审计的文字截断一项）。
struct BottomLinks: View {
    let showsWhoop: Bool
    let onCheckIn: () -> Void

    var body: some View {
        ViewThatFits(in: .horizontal) {
            HStack(spacing: ChromeMetrics.sectionSpacing) {
                links
            }
            VStack(spacing: 0) {
                links
            }
        }
        .font(.footnote)
        .foregroundStyle(.primary)
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier(AccessibilityID.Scene.bottomLinks)
    }

    @ViewBuilder
    private var links: some View {
        Button(action: onCheckIn) {
            Text("scene.link.checkIn")
                .frame(minWidth: ChromeMetrics.minimumHitTarget, minHeight: ChromeMetrics.minimumHitTarget)
                .contentShape(.rect)
        }
        .buttonStyle(.plain)
        .accessibilityIdentifier(AccessibilityID.Scene.checkInLink)
        if showsWhoop, let whoop = URL(string: AppCoreConstants.Links.whoop) {
            link("scene.link.whoop", destination: whoop)
        }
        if let health = URL(string: AppCoreConstants.Links.health) {
            link("scene.link.health", destination: health)
        }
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
