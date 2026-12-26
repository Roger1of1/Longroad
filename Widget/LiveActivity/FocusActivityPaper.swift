import SwiftUI

/// Live Activity 那一条的版面数（样稿 focus-and-feeling p9 `.la`，像素即点）：页边栏比 app 的页面宽 4、线在 61。
enum FocusActivityMetrics {
    /// 页边栏宽（`.la` 的第一列）：姿势小人居中挂在这里。
    static let marginColumn: CGFloat = 64
    /// 双页边线左边那条的横坐标（`.la::before` 的 left）；两条各 1 pt、外沿相距 4 pt，同 `NotebookMetrics.marginRuleWidth`。
    static let marginRuleX: CGFloat = 61
    /// 正文列在页边栏之后空出的距离（`.la-tx` 的 padding-left）。
    static let textGap: CGFloat = 14
    /// 那一条的内边距（`.la` 的 padding：上 14、右 18、下 16，左边是页边栏本身）。
    static let topInset: CGFloat = 14
    static let trailingInset: CGFloat = 18
    static let bottomInset: CGFloat = 16
    /// 锁屏页边栏里的姿势小人（`.la-fig svg`），顶上空 2。
    static let figureWidth: CGFloat = 44
    static let figureHeight: CGFloat = 56
    static let figureTop: CGFloat = 2
    /// 灵动岛：展开态左上的小人（`.di .x .xf svg`）、紧凑态与最小态的小人（`.c-lead svg`）、紧凑态右边的圆环与记号（`.c-trail svg`）。
    static let islandFigureWidth: CGFloat = 40
    static let islandFigureHeight: CGFloat = 51
    static let compactFigureWidth: CGFloat = 19
    static let compactFigureHeight: CGFloat = 24
    static let compactTrailing: CGFloat = 22
    /// 锁屏那一条与灵动岛展开态的字号上限：两处高度都由系统封顶 160 pt、超出从底下截掉，底下是固定高的评分的脸行；
    /// 那一句排成两行时加小人行在 xLarge 约 158 pt（锁屏），再大就截到小人（结束句 since 25 December 2026 is one line）。
    static let dynamicTypeLimit: DynamicTypeSize = .xLarge
}

/// Live Activity 锁屏那一条的纸（D-UI-9；样稿 `.la`）：15 pt 淡印方格与双页边线。底色由 `activityBackgroundTint` 给
///（`FocusLiveActivity`，纸色令牌），这里只画印上去的纹样。纹样是装饰，读屏不读。
///
/// 两种形状与 app 的纸同一份（`Shared/Notebook/NotebookPaperShapes.swift` 的 `GridLines`、`MarginRule`）；这一条的页边栏比页面宽 4，
/// 线在 61（`FocusActivityMetrics.marginRuleX`）。
///
/// Pad A (D-UI-15 v3) through the shared tokens: the aged cream, by night the warm deep brown (`paper`), the warm grey-brown grid
/// and the faded red margin rule, as on every app page. The strip is a piece of the pad, not a card: the system already draws
/// it as a rounded platter, and a card inside it would be a second outline (checked 28 October 2026). The pad's faint grain
/// (`paper-grain`, about 1% on average) is not drawn here: the tile is in the app's asset catalog only.
struct FocusActivityPaper: View {
    var body: some View {
        ZStack(alignment: .topLeading) {
            GridLines(spacing: NotebookMetrics.gridSpacing, offset: 0)
                .fill(NotebookColor.grid.color)
            MarginRule(x: FocusActivityMetrics.marginRuleX)
                .fill(NotebookColor.margin.color)
        }
        .accessibilityHidden(true)
    }
}
