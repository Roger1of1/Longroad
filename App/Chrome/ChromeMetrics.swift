import SwiftUI

/// 界面基础件的度量（阶段 6 第 4、5 节）：间距、圆角与点击区。视图里不另写这些数。Field Notebook 的首页用 `NotebookMetrics`；
/// 场景屏的字号上限与字幕缩字随旧的叠层行一起删了（第 2 步）。
enum ChromeMetrics {
    /// 最小点击区（HIG；第 5 节「点击区 ≥ 44 pt」）。
    static let minimumHitTarget: CGFloat = 44
    /// 屏幕两侧与底部操作栏的内边距。
    static let screenPadding: CGFloat = 20
    /// 分块之间的间距。
    static let sectionSpacing: CGFloat = 20
    /// 同一块里各项之间的间距。
    static let itemSpacing: CGFloat = 12
    /// 卡片与浮动面板的圆角。
    static let cornerRadius: CGFloat = 16
}
