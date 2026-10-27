import SwiftUI

/// 页脚（样稿 first-launch 的 `.foot`：「小字、一个长链接，然后是每页同一个位置的动作行」）：贴在页面底边，内容从正文列起竖排、隔 6
///（左 72、右 16、上 8、下 12 + 安全区）。垫一条这一页的素纸（纸色 + 页边线，不印方格：页脚浮在滚动的内容之上，方格对不齐），
/// 免得滚动的字从按钮后面透过来。
///
/// 用法：`.safeAreaInset(edge: .bottom) { PageFooter { … } }`，页面滚动时页脚不动。弹层里用 `DetailSheetFooter`（多一条横线）。
/// 字与按钮都由调用方放。Buttons side by side go in `RowOrColumnLayout` (stacked when the line is too narrow), not in
/// `ViewThatFits`: the audit flags texts in its hidden copies (see `RowOrColumnLayout`). `leading` moves the content's left edge
/// (Home's footer spans the picture's width from 16 pt, D-UI-14 mock A2; every other footer starts at the text column);
/// `trailing` its right edge (Home's actions sit inside their strip, D-UI-15 v3).
struct PageFooter<Content: View>: View {
    let surface: NotebookSurface
    let leading: CGFloat
    let trailing: CGFloat
    let content: Content

    init(
        surface: NotebookSurface = .page, leading: CGFloat = NotebookMetrics.textLeading,
        trailing: CGFloat = NotebookMetrics.trailingGutter, @ViewBuilder content: () -> Content
    ) {
        self.surface = surface
        self.leading = leading
        self.trailing = trailing
        self.content = content()
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            content
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.top, 8)
        .padding(.leading, leading)
        .padding(.trailing, trailing)
        .padding(.bottom, 12)
        .background {
            NotebookPaper(surface, pattern: .plain)
                .ignoresSafeArea(edges: .bottom)
        }
    }
}

#if DEBUG
/// 预览：引导一页的页脚（小字 + 主按钮与次按钮）；浅色与深色各一份。
private struct PageFooterPreview: View {
    var body: some View {
        ScrollView {
            Text(verbatim: "Longroad needs a few weeks to learn your normal. Until then, the figure is an unfinished sketch.")
                .notebookText(.lead)
                .fixedSize(horizontal: false, vertical: true)
                .padding(.leading, NotebookMetrics.textLeading)
                .padding(.trailing, 24)
                .padding(.top, 24)
        }
        .safeAreaInset(edge: .bottom) {
            PageFooter {
                Text(verbatim: "You can switch to WHOOP later in Settings.")
                    .notebookText(.fine)
                    .fixedSize(horizontal: false, vertical: true)
                RowOrColumnLayout(rowSpacing: 4, columnSpacing: 4) {
                    buttons
                }
            }
        }
        .notebookPage()
    }

    @ViewBuilder
    private var buttons: some View {
        Button {} label: { Text(verbatim: "Continue") }
            .buttonStyle(.notebookPrimary)
        Button {} label: { Text(verbatim: "Not now") }
            .buttonStyle(.notebookSecondary)
    }
}

#Preview("Page footer, light") {
    PageFooterPreview()
}

#Preview("Page footer, dark") {
    PageFooterPreview()
        .preferredColorScheme(.dark)
}
#endif
