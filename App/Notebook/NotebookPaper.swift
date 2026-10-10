import SwiftUI

/// 纸面：页面（`paper`，首页、设置、引导）或弹层（`sheet`，详情页与各种弹层；夜里亮一档、靠这个浮起来，不靠阴影）。
enum NotebookSurface: Sendable {
    case page
    case sheet

    /// 底色。
    var color: Color {
        switch self {
        case .page: NotebookColor.paper.color
        case .sheet: NotebookColor.sheet.color
        }
    }

    /// 双页边线的颜色（不透明度已在令牌里：页面 .85 / 夜里 .8，弹层两种外观都是 .5）。
    var marginColor: Color {
        switch self {
        case .page: NotebookColor.margin.color
        case .sheet: NotebookColor.marginSheet.color
        }
    }
}

/// 纸上印的纹样：15 pt 淡印方格（样稿的 `--gridbg`）、24 pt 的淡横格（索引卡）、或素纸。
enum NotebookPaperPattern: Sendable, Equatable {
    /// 方格；`offset` 是第一条横线离顶边的距离（首页 7，`NotebookMetrics.homeGridOffset`；弹层 0）。
    case grid(offset: CGFloat)
    /// 横格；`firstLine` 是第一条线的纵坐标（索引卡的头 60 + 双线 3 之后，字坐在 85、109……上）。
    case ruled(firstLine: CGFloat)
    case plain
}

/// Field Notebook 的纸（D-UI-9；地图 map-mock-home.md 第 1.4 节）：底色、印刷纹样与页边栏的杏色双页边线，整张铺满。
/// 只画纸，不放内容；页面用 `.notebookPage(…)` 垫在底下，弹层用 `DetailSheetFrame`（它自己垫）。纹样与页边线都是装饰，读屏不读。
struct NotebookPaper: View {
    let surface: NotebookSurface
    let pattern: NotebookPaperPattern
    let showsMarginRule: Bool

    init(_ surface: NotebookSurface, pattern: NotebookPaperPattern = .grid(offset: 0), showsMarginRule: Bool = true) {
        self.surface = surface
        self.pattern = pattern
        self.showsMarginRule = showsMarginRule
    }

    var body: some View {
        ZStack(alignment: .topLeading) {
            surface.color
            printedPattern
            if showsMarginRule {
                MarginRule()
                    .fill(surface.marginColor)
            }
        }
        .accessibilityHidden(true)
    }

    @ViewBuilder
    private var printedPattern: some View {
        switch pattern {
        case .grid(let offset):
            GridLines(spacing: NotebookMetrics.gridSpacing, offset: offset)
                .fill(NotebookColor.grid.color)
        case .ruled(let firstLine):
            RuledLines(spacing: NotebookMetrics.ruledSpacing, firstLine: firstLine)
                .fill(NotebookColor.cardRule.color)
        case .plain:
            EmptyView()
        }
    }
}

/// 方格：每格顶边与左边各一条 1 pt 的线（CSS 两道 `linear-gradient(var(--grid) 1px, transparent 1px)` 的样子）。
///
/// 本目录的形状都把 `path(in:)` 标成 `nonisolated`（`Shape` 的这条要求本身是 nonisolated 的，视图类型却是主线程隔离的），
/// 里面只读本身的 `let` 与不隔离的常量（`NotebookMetrics`、文件级的 `let`），不读形状类型上的静态量。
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

/// 横格：从 `firstLine` 起每隔 `spacing` 一条 1 pt 的横线。
struct RuledLines: Shape {
    let spacing: CGFloat
    let firstLine: CGFloat

    nonisolated func path(in rect: CGRect) -> Path {
        var path = Path()
        guard spacing > 0 else { return path }
        var y: CGFloat = rect.minY + firstLine
        while y < rect.maxY {
            path.addRect(CGRect(x: rect.minX, y: y, width: rect.width, height: NotebookMetrics.hairline))
            y += spacing
        }
        return path
    }
}

/// 杏色双页边线：离左边 59 pt、两条 1 pt、外沿相距 4 pt，上下贯通（样稿 `.screen::before`）。
struct MarginRule: Shape {
    nonisolated func path(in rect: CGRect) -> Path {
        var path = Path()
        let left: CGFloat = rect.minX + NotebookMetrics.marginRuleX
        let right: CGFloat = left + NotebookMetrics.marginRuleWidth - NotebookMetrics.hairline
        path.addRect(CGRect(x: left, y: rect.minY, width: NotebookMetrics.hairline, height: rect.height))
        path.addRect(CGRect(x: right, y: rect.minY, width: NotebookMetrics.hairline, height: rect.height))
        return path
    }
}

/// 印刷的横线（`--rule`）：从正文列起点（72）到右侧留白（16）为止。读数条目、横线行、来源行上下都是它。
struct NotebookRule: View {
    var body: some View {
        Rectangle()
            .fill(NotebookColor.rule.color)
            .frame(height: NotebookMetrics.hairline)
            .padding(.leading, NotebookMetrics.textLeading)
            .padding(.trailing, NotebookMetrics.trailingGutter)
            .accessibilityHidden(true)
    }
}

/// 页边栏一行：左边 60 pt 的页边栏（图标居中），右边是正文列（从 72 起）。横线行、页边注都按这个对齐。
/// 页边栏没有图标时照样空出 60 pt（垫一块 60 × 0 的透明，免得空的 `if` 连同 `.frame` 一起被折叠掉、正文挤到左边）。
struct MarginRow<Margin: View, Content: View>: View {
    let alignment: VerticalAlignment
    let margin: Margin
    let content: Content

    init(alignment: VerticalAlignment = .top, @ViewBuilder margin: () -> Margin, @ViewBuilder content: () -> Content) {
        self.alignment = alignment
        self.margin = margin()
        self.content = content()
    }

    var body: some View {
        HStack(alignment: alignment, spacing: 0) {
            ZStack(alignment: Alignment(horizontal: .center, vertical: alignment)) {
                Color.clear
                    .frame(width: NotebookMetrics.marginColumn, height: 0)
                margin
            }
            content
                .padding(.leading, NotebookMetrics.textGap)
                .frame(maxWidth: .infinity, alignment: .leading)
        }
    }
}

extension View {
    /// 把这一页垫在 Field Notebook 的纸上（铺满，包括安全区）：首页用 `.grid(offset: NotebookMetrics.homeGridOffset)`，其余页面缺省方格。
    func notebookPage(
        _ surface: NotebookSurface = .page,
        pattern: NotebookPaperPattern = .grid(offset: 0),
        showsMarginRule: Bool = true
    ) -> some View {
        background {
            NotebookPaper(surface, pattern: pattern, showsMarginRule: showsMarginRule)
                .ignoresSafeArea()
        }
    }
}

#if DEBUG
/// 预览：首页的纸（方格下移 7）上一段正文，弹层的纸并排；浅色与深色各一份。
private struct NotebookPaperPreview: View {
    var body: some View {
        VStack(spacing: 0) {
            MarginRow {
                MarkImage(.slope)
                    .frame(width: NotebookMetrics.marginIcon, height: NotebookMetrics.marginIcon)
                    .foregroundStyle(NotebookColor.ink.color)
            } content: {
                Text(verbatim: "A page of the notebook: cool paper, a faint 15-point grid and the apricot double margin rule.")
                    .notebookText(.body)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .padding(.vertical, 24)
            NotebookRule()
            NotebookPaper(.sheet)
                .frame(height: 200)
                .clipShape(RoundedRectangle(cornerRadius: NotebookMetrics.sheetCornerRadius))
                .padding(.top, 24)
        }
        .frame(maxHeight: .infinity, alignment: .top)
        .notebookPage(pattern: .grid(offset: NotebookMetrics.homeGridOffset))
    }
}

#Preview("Paper, light") {
    NotebookPaperPreview()
}

#Preview("Paper, dark") {
    NotebookPaperPreview()
        .preferredColorScheme(.dark)
}
#endif
