import SwiftUI

/// 付费墙上的「What's included」（样稿 `.mlist`：包含哪些功能与试用之后它们怎样是一张表）：每一项页边栏一个记号、一句平常话，右边一个小型大写的结论——
/// 试用结束后会停的五项写「Stops」（已经停了写「Paused」），最后一项「数据留在这台 iPhone 上、随时可导出或删除」写「Kept」（钢笔蓝，R-P6-9）。
/// 表头右边一个小注：「After the trial」或「Paused since Oct 9」。来源中立（每晚的数据同步，不点名 WHOOP，R-P6-36）。
///
/// 已解锁时没有结论（`verdict == nil`）。整块是一个容器元素 `paywall.includedList`；每一行读屏当一句读（「Nightly data sync, stops」）。
/// 铺满整页宽（页边栏在组件里）：放进正文从 72 起的弹层里时调用方给 `.padding(.leading, -NotebookMetrics.textLeading)`。
struct IncludedVerdictList: View {
    /// 试用之后的结论。
    enum Verdict: Sendable {
        /// 试用中或还没开始：到期会停。
        case stops
        /// 试用已结束或退款：已经停了。
        case paused
    }

    let verdict: Verdict?
    /// 表头右边的小注（`after the trial` / `paused since …`）；nil 不写。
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
        .padding(.top, 22)
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier(AccessibilityID.Paywall.includedList)
    }

    /// 表头（样稿 `h3.plain`：小型大写的「What's included」左，小注右）。
    ///
    /// The title fills the line up to the stamp through its own flexible frame instead of sitting next to a Spacer: next to the
    /// Spacer it was offered exactly its own width and the audit flagged it as possibly clipped (Mac close-out of 22 October 2026).
    /// Same look (title left, stamp right); the spacing keeps the two at least 24 pt apart when the line gets crowded (the old
    /// 8 pt spacing on both sides of the Spacer's 8 pt minimum). Whether the offered width matters to the audit is still a
    /// hypothesis under test (see `LabelStampLayout`).
    private var head: some View {
        HStack(alignment: .firstTextBaseline, spacing: 24) {
            Text("paywall.included.title")
                .notebookText(.sectionCaption)
                .fixedSize(horizontal: false, vertical: true)
                .frame(maxWidth: .infinity, alignment: .leading)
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
        case .stops?: Text("paywall.included.stops")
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
        MarginRow(alignment: .center) {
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
