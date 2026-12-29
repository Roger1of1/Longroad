import SwiftUI

/// 页脚（样稿 first-launch 的 `.foot`：「小字、一个长链接，然后是每页同一个位置的动作行」）：贴在页面底边，内容从正文列起竖排、隔 6
///（左 72、右 16、上 8、下 12）。
///
/// It has no paper of its own (D-UI-15 v3, Roger: no seams): the page's own paper, its grid, margin rule and grain, runs on under
/// it unbroken. A footer of its own plain paper had stopped the grid in a hard line above Home's actions (Mac round of 27
/// October 2026). So a page lays its footer below its scroll view, not over it, and nothing scrolls behind the buttons:
/// `VStack(spacing: 0) { ScrollView { … }; PageFooter { … } }`, the footer staying put while the page scrolls (Home, the
/// onboarding pages). 弹层里用 `DetailSheetFooter`（多一条横线）。字与按钮都由调用方放。Buttons side by side go in `RowOrColumnLayout` (stacked when the line is too narrow), not in
/// `ViewThatFits`: the audit flags texts in its hidden copies (see `RowOrColumnLayout`). `leading` moves the content's left edge
/// (Home's footer spans the picture's width from 16 pt, D-UI-14 mock A2; every other footer starts at the text column);
/// `trailing` its right edge (Home's actions sit inside their strip, D-UI-15 v3).
struct PageFooter<Content: View>: View {
    let leading: CGFloat
    let trailing: CGFloat
    let content: Content

    init(
        leading: CGFloat = NotebookMetrics.textLeading, trailing: CGFloat = NotebookMetrics.trailingGutter,
        @ViewBuilder content: () -> Content
    ) {
        self.leading = leading
        self.trailing = trailing
        self.content = content()
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            content
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.top, NotebookMetrics.footerAir)
        .padding(.leading, leading)
        .padding(.trailing, trailing)
        .padding(.bottom, 12)
    }
}

#if DEBUG
/// 预览：引导一页的页脚（小字 + 主按钮与次按钮）；浅色与深色各一份。
private struct PageFooterPreview: View {
    var body: some View {
        VStack(spacing: 0) {
            ScrollView {
                Text(verbatim: "Longroad needs a few weeks to learn your normal. Until then, the slope is an unfinished sketch.")
                    .notebookText(.lead)
                    .fixedSize(horizontal: false, vertical: true)
                    .padding(.leading, NotebookMetrics.textLeading)
                    .padding(.trailing, 24)
                    .padding(.top, 24)
            }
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
