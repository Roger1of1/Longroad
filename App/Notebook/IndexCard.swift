import SwiftUI

/// 索引卡（样稿 `.card`：通知落点卡片「放在这一页上的一张索引卡」；`.lcard`：锁定首页的卡）。
///
/// Since 28 October 2026 it is one of Home's cards (D-UI-15 v3, `.notebookPiece`; Roger: change everything to the yellow-pad
/// form): the warm white card with its soft two-layer shadow and 16-pt corners, between Home's edges (the caller pads it 16 pt
/// in from the screen's, as the verdict card sits). No border and no ruled lines (a frame around something that already has an
/// edge reads as a doubled outline; the cards carry no printed pattern). The head line holds the margin icon in the card's left
/// column (centred 38 pt from the screen's edge, as on Home's Notes entries), the small-caps label and its stamp on the text
/// column (72 pt) and an optional close key at the right; a printed rule under it; then the content from the text column with
/// 16 pt of card on its right.
///
/// - 卡只画框；字、数、按钮（「Useful」「Not relevant」的描边药丸）都由调用方放进 `content`。关闭键的读屏标签由调用方给
///  （落点卡片是「Close without answering」：关掉不记任何东西）。
/// - 卡是一个容器元素，标识由调用方挂（`scene.landingCard`、`locked.overlay`）。出现与收起的动画由调用方做（样稿下滑 14 pt + 淡入，
///   「减弱动态效果」下只淡入）。`seed` is a constant per place (see `NotebookMetrics` in NotebookPiece.swift).
struct IndexCard<Content: View>: View {
    let seed: Int
    let mark: NotebookMark
    let label: Text
    let stamp: Text?
    let close: NotebookCloseAction?
    let content: Content

    init(
        seed: Int,
        mark: NotebookMark,
        label: Text,
        stamp: Text? = nil,
        close: NotebookCloseAction? = nil,
        @ViewBuilder content: () -> Content
    ) {
        self.seed = seed
        self.mark = mark
        self.label = label
        self.stamp = stamp
        self.close = close
        self.content = content()
    }

    /// The text column inside the card (72 pt from the screen's edge, the card starting at 16).
    static var textColumn: CGFloat { NotebookMetrics.textLeading - NotebookMetrics.pieceInset }

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            IndexCardHead(mark: mark, label: label, stamp: stamp, close: close)
            Rectangle()
                .fill(NotebookColor.rule.color)
                .frame(height: NotebookMetrics.hairline)
                .padding(.leading, Self.textColumn)
                .padding(.trailing, NotebookMetrics.pieceTextInset)
                .accessibilityHidden(true)
            content
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(.top, 8)
                .padding(.leading, Self.textColumn)
                .padding(.trailing, NotebookMetrics.pieceTextInset)
                .padding(.bottom, 14)
        }
        .notebookPiece(seed: seed)
        .accessibilityElement(children: .contain)
    }
}

/// 卡头：the margin icon in the card's left column (44 pt), the eyebrow from the text column, the close key (44 pt) 4 pt inside
/// the card's right edge, or the card's 16 pt there without one. At least 52 pt high.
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
                .frame(width: NotebookMetrics.pieceColumnWidth)
            eyebrow
                .padding(.leading, NotebookMetrics.textGap)
            closeButton
        }
        .frame(minHeight: 52)
        .padding(.top, 4)
    }

    /// 标签与时刻（可折成两行，样稿 `flex-wrap:wrap;row-gap:3px`）。
    ///
    /// `LabelStampLayout` instead of choosing between an `HStack` and a `VStack`: on one line the stamp follows the label 9 pt
    /// later; when they do not fit, the stamp goes under the label, 3 pt apart as before. The audit's pseudo-language pass
    /// reported "Text of this element may be clipped" without an element on the landing card and the locked card (Mac close-out
    /// of 22 October 2026); with this layout the landing card passed and the locked card did not (23 October). The locked
    /// card's tree (`docs/ui-screenshots/audit_testLocked_pseudo_tree.txt`) shows its combined eyebrow as "Free trial Free trial,
    /// (empty), Ended @ Ended Sat, Oct 17": an empty piece no other eyebrow has, next to a stamp whose format string
    /// ("Ended %@") the doubled pseudo-language garbled. That piece, or the card's two `ViewThatFits` rows (now one layout each,
    /// see `LockCardBody`), are the candidates.
    private var eyebrow: some View {
        LabelStampLayout(alignment: .firstTextBaseline, gap: 9, lineGap: 3) {
            label
                .notebookText(.sectionCaption)
                .fixedSize(horizontal: false, vertical: true)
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
                .padding(.trailing, 4)
        } else {
            Color.clear
                .frame(width: NotebookMetrics.pieceTextInset, height: 1)
                .accessibilityHidden(true)
        }
    }
}

#if DEBUG
/// 预览：周报落点卡片（关闭键、两个描边药丸）与锁定卡；浅色与深色各一份。
private struct IndexCardPreview: View {
    var body: some View {
        VStack(spacing: NotebookMetrics.pieceSpacing) {
            IndexCard(
                seed: 11, mark: .bell, label: Text(verbatim: "Weekly summary"), stamp: Text(verbatim: "Sun, Oct 5"),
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
            IndexCard(seed: 2, mark: .lock, label: Text(verbatim: "Free trial"), stamp: Text(verbatim: "Ended Tue, Oct 20")) {
                Text(verbatim: "Your free trial has ended")
                    .notebookText(.cardHeadline)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .padding(.horizontal, NotebookMetrics.pieceInset)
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
