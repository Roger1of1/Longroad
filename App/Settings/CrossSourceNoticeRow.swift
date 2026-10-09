import SwiftUI

/// Connections 顶部的跨源不一致提示（规格 12「设置页提示」；阶段 6 裁定 R-P6-14）：只在 `CrossSourceNotice.shows` 为真时由设置根放上来。
/// 定性：两台设备的静息心率差离开了平常的差值约两周、依赖它的提醒先暂停、检查佩戴；不给数（数在方法页与报告里）。
/// 「Learn More」推到方法页（数据来源一节在那一页里）。
struct CrossSourceNoticeRow: View {
    let onLearnMore: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: ChromeMetrics.itemSpacing / 2) {
            Label {
                Text("settings.crossSource.title")
                    .font(.subheadline)
                    .bold()
            } icon: {
                Image(systemName: "exclamationmark.triangle")
                    .foregroundStyle(.orange)
            }
            FootnoteText("settings.crossSource.body", learnMore: onLearnMore)
        }
        .accessibilityIdentifier(AccessibilityID.Settings.crossSourceNotice)
    }
}
