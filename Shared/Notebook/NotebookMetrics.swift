import SwiftUI

/// Field Notebook 的版面度量（D-UI-9；计划 2026-10-10 第 1b 步）：页边栏、双页边线、正文列、方格与横格的间距、点击区。数取样稿的像素
///（390 点宽，像素即点；地图 map-mock-home.md 第 1.4 节）。视图里不另写这些数；阶段 6 的 `ChromeMetrics` 第 6 步删掉，由它接替。
///
/// - 页边栏是纸的一部分：宽度不随动态字体变（字变大时正文列折行，页边线不挪）。图标的尺寸由各组件按需用 `@ScaledMetric` 放大。
/// - 本文件同时编进 widget（Live Activity 也画页边线，D-UI-10 第 1 条）：只 import SwiftUI。
enum NotebookMetrics {
    /// 页边栏宽：图标居中挂在这一栏里。
    static let marginColumn: CGFloat = 60
    /// 双页边线左边那条的横坐标；两条各 1 pt，外沿相距 4 pt（样稿 `left:59px;width:4px` 加左右边框）。
    static let marginRuleX: CGFloat = 59
    static let marginRuleWidth: CGFloat = 4
    /// 正文列的起点：横线、条目的字从这里开始（页边栏 60 + 12）。
    static let textLeading: CGFloat = 72
    /// 正文列在页边栏之后空出的距离（= `textLeading` − `marginColumn`）。
    static let textGap: CGFloat = 12
    /// 右侧留白。
    static let trailingGutter: CGFloat = 16
    /// 淡印方格的边长；首页的方格下移 7（样稿 `background-position:0 7px`），弹层不移。
    static let gridSpacing: CGFloat = 15
    static let homeGridOffset: CGFloat = 7
    /// 索引卡上的淡横格（字坐在线上）。
    static let ruledSpacing: CGFloat = 24
    /// 最小点击区（HIG）。
    static let minimumHitTarget: CGFloat = 44
    /// 读数条目右边箭头那一栏。
    static let chevronColumn: CGFloat = 34
    /// 图标：读数条目的页边图标 26、页眉与设置行 24、关闭与次按钮 22、链接箭头与右箭头 14 / 16。
    static let entryIcon: CGFloat = 26
    static let marginIcon: CGFloat = 24
    static let smallIcon: CGFloat = 22
    static let chevron: CGFloat = 16
    static let linkChevron: CGFloat = 14
    /// Side bearings of two marks, as a share of the frame they are drawn in: the white each glyph keeps inside its 32-unit
    /// grid (`tools/notebook-icons`: the check's ink starts at 7.3 of 32, the chevron's ends at 20.3). A mark that starts or
    /// ends a line of text is hung out by its bearing, so that its ink, not its frame, sits on the edge the text keeps: a check
    /// that opens a line starts on the text column, a chevron that closes a row ends where the row's values end.
    static let checkLeadingBearing: CGFloat = 0.2
    static let chevronTrailingBearing: CGFloat = 0.33
    /// 详情页与弹层上沿的圆角。
    static let sheetCornerRadius: CGFloat = 26
    /// 主按钮：高 50、圆角 4。
    static let buttonHeight: CGFloat = 50
    static let buttonCornerRadius: CGFloat = 4
    /// 印刷横线的粗细。
    static let hairline: CGFloat = 1
}
