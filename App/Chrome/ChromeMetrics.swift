import SwiftUI

/// 界面基础件的度量（阶段 6 第 4、5 节）：间距、圆角、点击区与场景屏上的字号上限。视图里不另写这些数。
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
    /// 场景屏的叠层行与会话面板的字号上限（第 4 节：不让字盖掉整幅画）；表单、引导、付费墙、方法页不设上限。
    static let sceneChromeDynamicTypeLimit: DynamicTypeSize = .accessibility2
    /// 场景字幕最多两行，放不下时最多缩到 0.85（第 4 节）。
    static let subtitleLineLimit = 2
    static let subtitleMinimumScaleFactor: CGFloat = 0.85
}
