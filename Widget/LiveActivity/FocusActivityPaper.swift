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
    /// 锁屏那一条与灵动岛展开态的字号上限：两处高度都由系统封顶 160 pt、超出从底下截掉，底下是固定高的评分小人行；
    /// 收尾两行成本句加小人行在 xLarge 约 158 pt（锁屏），再大就截到小人。
    static let dynamicTypeLimit: DynamicTypeSize = .xLarge
}

/// Live Activity 锁屏那一条的纸（D-UI-9；样稿 `.la`）：15 pt 淡印方格与杏色双页边线。底色由 `activityBackgroundTint` 给
///（`FocusLiveActivity`，纸色令牌），这里只画印上去的纹样。纹样是装饰，读屏不读。
///
/// app 的纸（`App/Notebook/NotebookPaper.swift`）只编进 app，这里照它的写法给 widget 另画两种形状；页边栏比页面宽，线的位置不同。
struct FocusActivityPaper: View {
    var body: some View {
        ZStack(alignment: .topLeading) {
            FocusActivityGrid(spacing: NotebookMetrics.gridSpacing, line: NotebookMetrics.hairline)
                .fill(NotebookColor.grid.color)
            FocusActivityMarginRule(
                x: FocusActivityMetrics.marginRuleX, width: NotebookMetrics.marginRuleWidth, line: NotebookMetrics.hairline
            )
            .fill(NotebookColor.margin.color)
        }
        .accessibilityHidden(true)
    }
}

/// 方格：每格顶边与左边各一条细线（样稿 `--gridbg` 的两道 `linear-gradient`）。
/// `path(in:)` 是 `Shape` 的不隔离要求（视图类型却是主线程隔离的），里面只读本身的 `let`。
struct FocusActivityGrid: Shape {
    let spacing: CGFloat
    let line: CGFloat

    nonisolated func path(in rect: CGRect) -> Path {
        var path = Path()
        guard spacing > 0 else { return path }
        var y: CGFloat = rect.minY
        while y < rect.maxY {
            path.addRect(CGRect(x: rect.minX, y: y, width: rect.width, height: line))
            y += spacing
        }
        var x: CGFloat = rect.minX
        while x < rect.maxX {
            path.addRect(CGRect(x: x, y: rect.minY, width: line, height: rect.height))
            x += spacing
        }
        return path
    }
}

/// 杏色双页边线：离左边 `x`、两条细线、外沿相距 `width`，上下贯通（样稿 `.la::before`）。
struct FocusActivityMarginRule: Shape {
    let x: CGFloat
    let width: CGFloat
    let line: CGFloat

    nonisolated func path(in rect: CGRect) -> Path {
        var path = Path()
        let left: CGFloat = rect.minX + x
        let right: CGFloat = left + width - line
        path.addRect(CGRect(x: left, y: rect.minY, width: line, height: rect.height))
        path.addRect(CGRect(x: right, y: rect.minY, width: line, height: rect.height))
        return path
    }
}
