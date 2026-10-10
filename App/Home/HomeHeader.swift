import SwiftUI

/// 首页页眉（样稿 `.hdr`：高 48，左边 44 × 44 的设置图标按钮、图标 24，隔 20 是小型大写的日期「Thu, Oct 9」）。设置放左上：
/// 右上角在画里是天气的固定位置（规格 10.1）。锁定时照常可点（R-P6-9）。日期按分钟更新（过了午夜换成新的一天）。
struct HomeHeader: View {
    let onSettings: () -> Void

    @ScaledMetric(relativeTo: .body) private var iconSize: CGFloat = NotebookMetrics.marginIcon

    var body: some View {
        HStack(alignment: .center, spacing: 0) {
            Button(action: onSettings) {
                MarkImage(.settings)
                    .frame(width: iconSize, height: iconSize)
            }
            .buttonStyle(.notebookIcon)
            .accessibilityLabel(Text("common.settings"))
            .accessibilityIdentifier(AccessibilityID.Scene.settingsButton)
            .padding(.leading, 8)
            TimelineView(.everyMinute) { context in
                ReadoutText.weekdayDay(context.date)
                    .notebookText(.headerLabel)
            }
            .padding(.leading, 20)
            Spacer(minLength: NotebookMetrics.trailingGutter)
        }
        .frame(minHeight: 48)
    }
}
