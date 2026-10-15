import SwiftUI

// Field Notebook 纸上印的两种纹样（D-UI-9；样稿的 `--gridbg` 与 `.screen::before` / `.la::before`）：app 的纸（`App/Notebook/NotebookPaper.swift`）
// 与 Live Activity 那一条（`Widget/LiveActivity/FocusActivityPaper.swift`）共用这一份，所以放在两个 target 都编的 `Shared/Notebook/`
//（计划第 5 节第 6 步：原先 widget 另有一份 `FocusActivityGrid` / `FocusActivityMarginRule`）。只 import SwiftUI。
//
// 形状都把 `path(in:)` 标成 `nonisolated`（`Shape` 的这条要求本身是 nonisolated 的，视图类型却是主线程隔离的），里面只读本身的 `let`
// 与不隔离的常量（`NotebookMetrics`），不读形状类型上的静态量。纹样是装饰，读屏不读（由垫纸的视图统一藏掉）。

/// 方格：每格顶边与左边各一条 1 pt 的线（CSS 两道 `linear-gradient(var(--grid) 1px, transparent 1px)` 的样子）。
/// `offset` 是第一条横线离顶边的距离（首页 7，`NotebookMetrics.homeGridOffset`；弹层与 Live Activity 0）。
struct GridLines: Shape {
    let spacing: CGFloat
    let offset: CGFloat

    nonisolated func path(in rect: CGRect) -> Path {
        var path = Path()
        guard spacing > 0 else { return path }
        var y: CGFloat = rect.minY + offset.truncatingRemainder(dividingBy: spacing)
        while y < rect.maxY {
            path.addRect(CGRect(x: rect.minX, y: y, width: rect.width, height: NotebookMetrics.hairline))
            y += spacing
        }
        var x: CGFloat = rect.minX
        while x < rect.maxX {
            path.addRect(CGRect(x: x, y: rect.minY, width: NotebookMetrics.hairline, height: rect.height))
            x += spacing
        }
        return path
    }
}

/// 杏色双页边线：两条 1 pt、外沿相距 4 pt（`NotebookMetrics.marginRuleWidth`），上下贯通。左边那条离左边 `x`：页面与弹层 59
///（`NotebookMetrics.marginRuleX`，样稿 `.screen::before`），Live Activity 那一条的页边栏宽 4，线在 61（`.la::before`）。
struct MarginRule: Shape {
    let x: CGFloat

    init(x: CGFloat = NotebookMetrics.marginRuleX) {
        self.x = x
    }

    nonisolated func path(in rect: CGRect) -> Path {
        var path = Path()
        let left: CGFloat = rect.minX + x
        let right: CGFloat = left + NotebookMetrics.marginRuleWidth - NotebookMetrics.hairline
        path.addRect(CGRect(x: left, y: rect.minY, width: NotebookMetrics.hairline, height: rect.height))
        path.addRect(CGRect(x: right, y: rect.minY, width: NotebookMetrics.hairline, height: rect.height))
        return path
    }
}
