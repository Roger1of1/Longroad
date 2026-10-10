import SwiftUI

/// Connections 里的跨源不一致提示（规格 12「设置页提示」；阶段 6 裁定 R-P6-14）：只在 `CrossSourceNotice.shows` 为真时由设置首页放上来。
/// 定性：两台设备的静息心率差离开了平常的差值约两周、依赖它的提醒先暂停、检查佩戴；不给数（数在方法页与报告里）。
/// 样稿没画，按本系统：一句墨色的标题、一句小字、一个「Learn more ›」钢笔链接（推到方法页「数字从哪来」一节），下面一条横线；没有橙色三角。
struct CrossSourceNoticeRow: View {
    let onLearnMore: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            Text("settings.crossSource.title")
                .notebookText(.entrySentence)
                .fixedSize(horizontal: false, vertical: true)
            Text("settings.crossSource.body")
                .notebookText(.fine)
                .fixedSize(horizontal: false, vertical: true)
            Button(action: onLearnMore) {
                Text("common.learnMore")
            }
            .buttonStyle(.notebookLink(.small, showsChevron: true))
            .padding(.leading, -6)
        }
        .padding(.top, 12)
        .padding(.bottom, 4)
        .padding(.leading, NotebookMetrics.textLeading)
        .padding(.trailing, 24)
        .frame(maxWidth: .infinity, alignment: .leading)
        .overlay(alignment: .bottom) {
            NotebookRule()
        }
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier(AccessibilityID.Settings.crossSourceNotice)
    }
}
