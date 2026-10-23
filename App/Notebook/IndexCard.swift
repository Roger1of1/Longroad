import SwiftUI

/// 索引卡（样稿 `.card`：通知落点卡片「放在这一页上的一张索引卡」；`.lcard`：锁定首页的卡）：弹层色的卡、圆角 3、一像素细边与 1–2 pt 的软影
///（夜里没有影，靠更亮一档浮起来）；头一行是页边图标、小型大写的标签 + 时刻、可选的关闭键；头下面一道杏色双线；正文从 52 起，
/// 落点卡片的正文坐在每 24 pt 一条的淡横格上（`isRuled`）。
///
/// - 卡只画框；字、数、按钮（「Useful」「Not relevant」的描边药丸）都由调用方放进 `content`。关闭键的读屏标签由调用方给
///  （落点卡片是「Close without answering」：关掉不记任何东西）。
/// - 卡是一个容器元素，标识由调用方挂（`scene.landingCard`、`locked.overlay`）。出现与收起的动画由调用方做（样稿下滑 14 pt + 淡入，
///   「减弱动态效果」下只淡入）。
struct IndexCard<Content: View>: View {
    let mark: NotebookMark
    let label: Text
    let stamp: Text?
    let close: NotebookCloseAction?
    let isRuled: Bool
    let content: Content

    init(
        mark: NotebookMark,
        label: Text,
        stamp: Text? = nil,
        close: NotebookCloseAction? = nil,
        isRuled: Bool = true,
        @ViewBuilder content: () -> Content
    ) {
        self.mark = mark
        self.label = label
        self.stamp = stamp
        self.close = close
        self.isRuled = isRuled
        self.content = content()
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            IndexCardHead(mark: mark, label: label, stamp: stamp, close: close)
            DoubleMarginLine()
            content
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(.top, 6)
                .padding(.leading, 52)
                .padding(.trailing, 18)
                .padding(.bottom, 12)
        }
        .background { cardPaper }
        .clipShape(RoundedRectangle(cornerRadius: 3))
        .overlay {
            RoundedRectangle(cornerRadius: 3)
                .strokeBorder(NotebookColor.sceneEdge.color, lineWidth: NotebookMetrics.hairline)
        }
        .background {
            RoundedRectangle(cornerRadius: 3)
                .fill(NotebookColor.sheet.color)
                .shadow(color: NotebookColor.liftShadow.color, radius: 2, x: 0, y: 1)
        }
        .accessibilityElement(children: .contain)
    }

    /// 卡纸：弹层色；落点卡片从头下面（60 + 双线 3）起每 24 pt 一条淡横格，第一条在 85（样稿 `background-position:0 62px` 的 23 px 处）。
    private var cardPaper: some View {
        NotebookPaper(.sheet, pattern: isRuled ? .ruled(firstLine: 85) : .plain, showsMarginRule: false)
    }
}

/// 卡头（样稿 `.card-head`：高 60，列 52 | 1fr | 52，居中对齐）。
private struct IndexCardHead: View {
    let mark: NotebookMark
    let label: Text
    let stamp: Text?
    let close: NotebookCloseAction?

    @ScaledMetric(relativeTo: .body) private var iconSize: CGFloat = NotebookMetrics.marginIcon

    var body: some View {
        HStack(alignment: .center, spacing: 0) {
            MarkImage(mark)
                .frame(width: iconSize, height: iconSize)
                .foregroundStyle(NotebookColor.ink.color)
                .frame(width: 52)
            eyebrow
            closeButton
        }
        .frame(minHeight: 60)
        .background(NotebookColor.sheet.color)
    }

    /// 标签与时刻（可折成两行，样稿 `flex-wrap:wrap;row-gap:3px`）。
    ///
    /// `LabelStampLayout` instead of choosing between an `HStack` and a `VStack`: on one line the label is offered all the
    /// width the stamp leaves and its own frame spans it (a flexible frame), with the stamp still 9 pt after the text; when they
    /// do not fit, the stamp goes under the label, 3 pt apart as before. This is the same treatment as every other eyebrow, not
    /// a fix for a known finding. The audit's pseudo-language pass reported "Text of this element may be clipped" without an
    /// element on the locked card and the landing card (Mac close-out of 22 October 2026). This eyebrow is one candidate, and
    /// an unverified one. Every SwiftUI text finding reads "Text of this SwiftUI.AccessibilityNode", the session-end findings
    /// without an element included, and labels inside other combined eyebrows ("Longroad Unlock") were reported as texts of
    /// their own. So the different wording points at a node that is not a plain SwiftUI text, perhaps a container such as the
    /// card itself. The pass's accessibility tree (`audit_<test>_pseudo_tree`) is what can narrow it down.
    private var eyebrow: some View {
        LabelStampLayout(alignment: .firstTextBaseline, gap: 9, lineGap: 3) {
            label
                .notebookText(.sectionCaption)
                .fixedSize(horizontal: false, vertical: true)
                .frame(maxWidth: .infinity, alignment: .leading)
            if let stamp {
                stamp
                    .notebookText(.stamp)
            }
        }
        .fixedSize(horizontal: false, vertical: true)
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.vertical, 8)
        .accessibilityElement(children: .combine)
    }

    @ViewBuilder
    private var closeButton: some View {
        if let close {
            NotebookCloseButton(close: close)
                .frame(width: 52)
        } else {
            Color.clear
                .frame(width: 18, height: 1)
                .accessibilityHidden(true)
        }
    }
}

/// 卡头下面的杏色双线（样稿 `border-bottom:3px double var(--margin)`：两条 1 pt、中间空 1 pt）。
private struct DoubleMarginLine: View {
    var body: some View {
        VStack(spacing: 1) {
            NotebookColor.margin.color
                .frame(height: NotebookMetrics.hairline)
            NotebookColor.margin.color
                .frame(height: NotebookMetrics.hairline)
        }
        .accessibilityHidden(true)
    }
}

#if DEBUG
/// 预览：周报落点卡片（横格、关闭键、两个描边药丸）与锁定卡（不带横格）；浅色与深色各一份。
private struct IndexCardPreview: View {
    var body: some View {
        VStack(spacing: 24) {
            IndexCard(
                mark: .bell, label: Text(verbatim: "Weekly summary"), stamp: Text(verbatim: "Sun, Oct 5"),
                close: NotebookCloseAction(identifier: "preview.close", spokenLabel: Text(verbatim: "Close without answering"), action: {})
            ) {
                VStack(alignment: .leading, spacing: 0) {
                    Text(verbatim: "This week’s change")
                        .notebookText(.sectionTitle)
                    Text(verbatim: "Your walking heart rate has trended higher over the past few weeks.")
                        .notebookText(.body)
                        .fixedSize(horizontal: false, vertical: true)
                    HStack(spacing: 8) {
                        Button {} label: { Text(verbatim: "Useful") }
                            .buttonStyle(NotebookPillButtonStyle(minWidth: 96))
                        Button {} label: { Text(verbatim: "Not relevant") }
                            .buttonStyle(NotebookPillButtonStyle(minWidth: 96))
                    }
                    .padding(.top, 10)
                }
            }
            IndexCard(mark: .lock, label: Text(verbatim: "Trial ended"), isRuled: false) {
                Text(verbatim: "Your free trial has ended")
                    .notebookText(.cardHeadline)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .padding(.horizontal, 14)
        .frame(maxHeight: .infinity, alignment: .top)
        .padding(.top, 24)
        .notebookPage()
    }
}

#Preview("Index card, light") {
    IndexCardPreview()
}

#Preview("Index card, dark") {
    IndexCardPreview()
        .preferredColorScheme(.dark)
}
#endif
