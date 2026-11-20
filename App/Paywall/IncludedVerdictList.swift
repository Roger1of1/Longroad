import SwiftUI

/// 付费墙上的「What's included」（样稿 `.mlist`）：每一项页边栏一个记号、一句平常话 (what every plan includes). While locked after a trial,
/// a subscription or a refund each row carries a small-caps verdict: the five that stopped say「Paused」, the last「数据留在这台 iPhone 上、
/// 随时可导出或删除」says「Kept」（钢笔蓝，R-P6-9），and the head carries「Paused since Oct 9」。来源中立（每晚的数据同步，不点名 WHOOP，R-P6-36）。
///
/// Otherwise no verdict (`verdict == nil`; since the three tiers, 20 November 2026, the yearly plan's trial renews instead of
/// stopping, so the earlier「Stops」 after the trial is gone). 整块是一个容器元素 `paywall.includedList`；每一行读屏当一句读（「Nightly data
/// sync, paused」）。
/// 铺满整页宽（页边栏在组件里）：the paywall lays it on a card that spans the sheet (`NotebookCard` `.sheetSpan`), its marks in the
/// card's left column and the rule under its last row hidden by the card.
struct IncludedVerdictList: View {
    /// The verdict while locked.
    enum Verdict: Sendable {
        /// The trial or the subscription ended, or a refund: stopped.
        case paused
    }

    let verdict: Verdict?
    /// 表头右边的小注（`paused since …`）；nil 不写。
    let stamp: Text?

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            head
            NotebookRule()
            row(.moon, Text("paywall.included.sync"))
            row(.slope, Text("paywall.included.analysis"))
            row(.weatherClear, Text("paywall.included.scene"))
            row(.bell, Text("paywall.included.alerts"))
            row(.focus, Text("paywall.included.focus"))
            IncludedVerdictRow(mark: .phone, text: Text("paywall.included.data"),
                               verdict: verdict == nil ? nil : Text("paywall.included.kept"), verdictIsPen: true)
        }
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier(AccessibilityID.Paywall.includedList)
    }

    /// 表头（样稿 `h3.plain`：小型大写的「What's included」左，小注右）。
    ///
    /// `LabelStampLayout` with the stamp at the line's end, at least 24 pt after the title (the 8 pt spacing on both sides of the
    /// `Spacer`'s 8 pt minimum it first had): same look whenever both fit, the stamp under the title when they do not, so the
    /// title is never squeezed (the audit flagged it beside the `Spacer`, Mac close-out of 22 October 2026; see
    /// `LabelStampLayout` for the audit lab's result).
    private var head: some View {
        LabelStampLayout(alignment: .firstTextBaseline, gap: 24, placement: .lineEnd) {
            Text("paywall.included.title")
                .notebookText(.sectionCaption)
                .fixedSize(horizontal: false, vertical: true)
                .accessibilityAddTraits(.isHeader)
            if let stamp {
                stamp
                    .notebookText(.stamp)
            }
        }
        .padding(.leading, NotebookMetrics.textLeading)
        .padding(.trailing, NotebookMetrics.trailingGutter)
        .padding(.bottom, 8)
    }

    private func row(_ mark: NotebookMark, _ text: Text) -> some View {
        IncludedVerdictRow(mark: mark, text: text, verdict: verdictText, verdictIsPen: false)
    }

    private var verdictText: Text? {
        switch verdict {
        case .paused?: Text("paywall.included.paused")
        case nil: nil
        }

    }
}

/// 一项：页边栏里 22 pt 的记号、一句（15.5）、右边小型大写的结论（次要墨；「Kept」钢笔蓝），下面一条印刷横线，至少 46 高。
private struct IncludedVerdictRow: View {
    let mark: NotebookMark
    let text: Text
    let verdict: Text?
    let verdictIsPen: Bool

    @ScaledMetric(relativeTo: .body) private var iconSize: CGFloat = NotebookMetrics.smallIcon

    var body: some View {
        SurfaceMarginRow(alignment: .center) {
            MarkImage(mark)
                .frame(width: iconSize, height: iconSize)
                .foregroundStyle(NotebookColor.ink.color)
        } content: {
            HStack(alignment: .firstTextBaseline, spacing: 12) {
                text
                    .notebookText(.body)
                    .fixedSize(horizontal: false, vertical: true)
                    .frame(maxWidth: .infinity, alignment: .leading)
                if let verdict {
                    verdict
                        .notebookText(verdictIsPen ? .penCaption : .sectionCaption)
                }
            }
            .padding(.vertical, 11)
            .padding(.trailing, NotebookMetrics.trailingGutter)
            .frame(minHeight: 46)
            .overlay(alignment: .bottom) {
                Rectangle()
                    .fill(NotebookColor.rule.color)
                    .frame(height: NotebookMetrics.hairline)
                    .padding(.trailing, NotebookMetrics.trailingGutter)
            }
        }
        .accessibilityElement(children: .combine)
    }
}
