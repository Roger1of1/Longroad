import SwiftUI

/// 首页页眉（样稿 `.hdr`：高 48，左边 44 × 44 的设置图标按钮、图标 24，隔 20 是日期）。设置放左上：
/// 右上角在画里是天气的固定位置（规格 10.1）。锁定时照常可点（R-P6-9）。日期按分钟更新（过了午夜换成新的一天）。
///
/// The date is written out in Home's upright type, "Saturday, October 24" (D-UI-14, mock A2: 18 pt Regular, lining figures),
/// no longer in letter-spaced small caps; the order and the words follow the app's language ("10月24日星期六").
struct HomeHeader: View {
    let onSettings: () -> Void
    /// Opens the Notebook hub; nil: no button (the example's Home).
    var onNotebook: (() -> Void)? = nil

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
                Text(AppClock.shown(context.date), format: .dateTime.weekday(.wide).month(.wide).day())
                    .notebookText(.homeDate)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .padding(.leading, 20)
            Spacer(minLength: NotebookMetrics.trailingGutter)
            if let onNotebook {
                Button(action: onNotebook) {
                    MarkImage(.page)
                        .frame(width: iconSize, height: iconSize)
                }
                .buttonStyle(.notebookIcon)
                .accessibilityLabel(Text("scene.notebook.button"))
                .accessibilityIdentifier(AccessibilityID.Scene.notebookButton)
                .padding(.trailing, 8)
            }
        }
        .frame(minHeight: 48)
    }
}
