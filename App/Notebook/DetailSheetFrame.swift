import SwiftUI

/// 弹层与索引卡的关闭按钮：动作与标识（读屏标签缺省是 `common.close`；落点卡片给「Close without answering」）。
/// 动作与现有视图的回调同一种写法（`() -> Void`，原样交给 `Button(action:)`，同首页的 `HomeHeader`、`LockCard`）。
struct NotebookCloseAction {
    let identifier: String
    /// `nil` 时读屏读 `common.close`（「Close」）。
    let spokenLabel: Text?
    let action: () -> Void

    init(identifier: String, spokenLabel: Text? = nil, action: @escaping () -> Void) {
        self.identifier = identifier
        self.spokenLabel = spokenLabel
        self.action = action
    }
}

/// 弹层与索引卡共用的关闭键：44 pt 的图标按钮、22 pt 的 `close` 记号 (20 pt on the sheets with even margins, `NotebookMargins.closeMark`;
/// the pages behind Home's picture have theirs in `SheetTopRow`)。
struct NotebookCloseButton: View {
    let close: NotebookCloseAction

    @Environment(\.notebookMargins) private var margins
    @ScaledMetric(relativeTo: .body) private var textScale: CGFloat = 1

    var body: some View {
        let side: CGFloat = margins.closeMark * textScale
        Button(action: close.action) {
            MarkImage(.close)
                .frame(width: side, height: side)
        }
        .buttonStyle(.notebookIcon)
        .accessibilityLabel(close.spokenLabel ?? Text("common.close"))
        .accessibilityIdentifier(close.identifier)
    }
}

/// 详情页与其他弹层的框（样稿 `.sheet`、`.sheet-top`、`.sheet-body`、`.sheet-foot`）：新的一页纸（`sheet`，夜里亮一档）、方格、
/// .5 的双页边线；顶上一行是抓手、页边图标、小型大写的标签 + 时刻、关闭按钮；下面是可滚动的正文（标题在最前），可选一个页脚放按钮。
///
/// - 用在系统弹层里：调用方 `.sheet { DetailSheetFrame(…) { … }.presentationDetents([.large]) }`（结束弹层用 72% 高）。框自己挂
///   `.presentationBackground`（纸）、`.presentationCornerRadius(26)` 并藏起系统的抓手，画自己的铅笔抓手（`grabber`，ink-3 .75）。
///   压暗用系统弹层自己的；纸是不透明的，「降低透明度」下也一样。
/// - 关闭按钮可选：给了 `close` 才有（结束弹层没有关闭键，只有 Skip）；标识由调用方给（`detail.close`）。
///   整个框的标识也由调用方给（`identifier`，例如 `detail.sheet`）：框是一个容器元素，里面的东西照常可被找到。
/// - 正文的左边对齐正文列（72），右边留 22，底下留 72（样稿 `padding:2px 22px 72px 72px`）。样稿底部 64 pt 的渐隐不做：
///   渐隐会让滚到底边的字对比度不够（无障碍审计）。
/// - On the sheets the scene Home opens (`NotebookMargins.even`, D-UI-30) there is no margin rule and no icon beside it: the words begin 22 pt
///   from either edge, and the row at the top is the one the pages with a picture have (`SheetTopRow`).
struct DetailSheetFrame<Content: View, Footer: View>: View {
    let mark: NotebookMark?
    let label: Text
    let stamp: Text?
    /// The label and stamp are the sheet's heading for VoiceOver: a sheet with no title (the session's end, 28 November 2026; body age,
    /// whose first card says it).
    let labelIsHeading: Bool
    let title: Text?
    let close: NotebookCloseAction?
    let identifier: String?
    let content: Content
    let footer: Footer

    @Environment(\.notebookMargins) private var margins

    init(
        mark: NotebookMark? = nil,
        label: Text,
        stamp: Text? = nil,
        labelIsHeading: Bool = false,
        title: Text? = nil,
        close: NotebookCloseAction? = nil,
        identifier: String? = nil,
        @ViewBuilder content: () -> Content,
        @ViewBuilder footer: () -> Footer
    ) {
        self.mark = mark
        self.label = label
        self.stamp = stamp
        self.labelIsHeading = labelIsHeading
        self.title = title
        self.close = close
        self.identifier = identifier
        self.content = content()
        self.footer = footer()
    }

    var body: some View {
        VStack(spacing: 0) {
            DetailSheetHeader(mark: mark, label: label, stamp: stamp, isHeading: labelIsHeading, close: close)
            ScrollView {
                sheetBody
            }
            .scrollIndicators(.hidden)
            footer
        }
        #if DEBUG
        // `-DVLayoutWidth 320`: the sheet laid out as a 320-pt layout lays it out (`DebugSheetLayoutWidth`; the UI tests).
        .modifier(DebugSheetLayoutWidth())
        #endif
        // 纸只垫一层（弹层的背景）：再垫一层 `.background` 会把方格叠成两层、颜色加深。
        .presentationBackground {
            NotebookPaper(.sheet, margins: margins)
                #if DEBUG
                .modifier(DebugSheetLayoutWidth(isPaper: true))
                #endif
        }
        .presentationCornerRadius(NotebookMetrics.sheetCornerRadius)
        .presentationDragIndicator(.hidden)
        .modifier(NotebookContainerIdentifier(identifier: identifier))
    }

    private var sheetBody: some View {
        VStack(alignment: .leading, spacing: 0) {
            if let title {
                DetailPageTitle(title)
            }
            content
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.top, 2)
        .padding(.leading, margins.textLeading)
        .padding(.trailing, margins.textTrailing)
        .padding(.bottom, 72)
        // The paper rises as the sheet arrives, and what is written on it waits for it (`Paper.sheetRise`, `Paper.sheetLead`).
        .sheetPaper()
    }
}

extension DetailSheetFrame where Footer == EmptyView {
    /// 没有页脚的弹层（详情页）。
    init(
        mark: NotebookMark? = nil,
        label: Text,
        stamp: Text? = nil,
        labelIsHeading: Bool = false,
        title: Text? = nil,
        close: NotebookCloseAction? = nil,
        identifier: String? = nil,
        @ViewBuilder content: () -> Content
    ) {
        self.init(
            mark: mark, label: label, stamp: stamp, labelIsHeading: labelIsHeading, title: title, close: close, identifier: identifier,
            content: content
        ) {
            EmptyView()
        }
    }
}

/// A sheet's title (the first thing under the header, a heading for VoiceOver). The frame draws it from `title`; a detail page
/// laid on paper pieces (D-UI-15) passes no `title` and puts this on its first piece instead.
struct DetailPageTitle: View {
    let title: Text

    init(_ title: Text) {
        self.title = title
    }

    var body: some View {
        title
            .notebookText(.pageTitle)
            .fixedSize(horizontal: false, vertical: true)
            .padding(.bottom, 12)
            .accessibilityAddTraits(.isHeader)
    }
}

/// 弹层顶上一行（样稿 `.sheet-top`：高 62，列 60 | 1fr | 54，底边对齐，下留 6；抓手 40 × 6 居中在顶上 8）; with even margins the pages' own row.
private struct DetailSheetHeader: View {
    let mark: NotebookMark?
    let label: Text
    let stamp: Text?
    let isHeading: Bool
    let close: NotebookCloseAction?

    @ScaledMetric(relativeTo: .body) private var iconSize: CGFloat = NotebookMetrics.marginIcon
    @Environment(\.sampleMark) private var sampleMark
    @Environment(\.notebookMargins) private var margins

    private var shownStamp: Text? {
        sampleMark.map { Text($0.key) } ?? stamp
    }

    var body: some View {
        row
            .padding(.bottom, 6)
            .modifier(NotebookSheetGrabber())
    }

    @ViewBuilder
    private var row: some View {
        switch margins {
        case .column:
            HStack(alignment: .bottom, spacing: 0) {
                marginIcon
                eyebrow
                closeButton
            }
            .frame(minHeight: 56, alignment: .bottom)
        case .even:
            SheetTopRow(name: label, note: stamp, isHeading: isHeading, close: close)
        }
    }

    /// 页边图标；没有图标时照样空出 60 pt 的页边栏（见 `MarginRow`）。
    private var marginIcon: some View {
        ZStack(alignment: .bottom) {
            Color.clear
                .frame(width: NotebookMetrics.marginColumn, height: 0)
            if let mark {
                MarkImage(mark)
                    .frame(width: iconSize, height: iconSize)
                    .foregroundStyle(NotebookColor.ink.color)
            }
        }
        .padding(.bottom, 9)
    }

    /// 标签与时刻（样稿 `.eb`：小型大写 + Reddit Mono，隔 9，下留 13）。Over sample data the stamp says so instead ("Example", "Sample
    /// day": `SampleMark`), so every page of it is marked as such.
    ///
    /// `LabelStampLayout` instead of an `HStack` (same look whenever both fit): when they do not (long translations, larger text
    /// sizes) the stamp goes on its own line under the label instead of squeezing it. With the `HStack` the audit flagged
    /// "Longroad Unlock" on the paywall (Mac close-out of 22 October 2026; see `LabelStampLayout` for the audit lab's result).
    private var eyebrow: some View {
        LabelStampLayout(alignment: .firstTextBaseline, gap: 9) {
            label
                .notebookText(.sectionCaption)
                .fixedSize(horizontal: false, vertical: true)
            if let shownStamp {
                shownStamp
                    .notebookText(.stamp)
            }
        }
        .fixedSize(horizontal: false, vertical: true)
        .padding(.leading, 13)
        .padding(.bottom, 13)
        .frame(maxWidth: .infinity, alignment: .leading)
        .accessibilityElement(children: .combine)
        .accessibilityAddTraits(isHeading ? .isHeader : [])
    }

    /// The close button in the header's last column, 54 pt (the mock's `.sheet-top` grid), or the button's own width when that is
    /// more: its mark grows with the text (69 pt at AX5), and in a fixed 54-pt column it ran 15 pt past the sheet's right edge
    /// (30 November 2026).
    @ViewBuilder
    private var closeButton: some View {
        if let close {
            NotebookCloseButton(close: close)
                .frame(minWidth: 54, alignment: .leading)
        } else {
            Color.clear
                .frame(width: 54, height: NotebookMetrics.minimumHitTarget)
                .accessibilityHidden(true)
        }
    }
}

/// The pencil grabber at the middle of a sheet's top edge.
struct NotebookSheetGrabber: ViewModifier {
    func body(content: Content) -> some View {
        content.overlay(alignment: .top) {
            MarkImage(.grabber)
                .frame(width: 40, height: 6)
                .foregroundStyle(NotebookColor.ink3.color.opacity(0.75))
                .padding(.top, 8)
                .accessibilityHidden(true)
        }
    }
}

/// 容器的标识：有就把它挂成一个容器元素（里面的元素照常可被找到），没有就不挂。
struct NotebookContainerIdentifier: ViewModifier {
    let identifier: String?

    @ViewBuilder
    func body(content: Content) -> some View {
        if let identifier {
            content
                .accessibilityElement(children: .contain)
                .accessibilityIdentifier(identifier)
        } else {
            content
        }
    }
}

/// 弹层的页脚（样稿 `.sheet-foot`）：上面一条印刷横线、纸色的底，内容从正文列起排（左 72、右 16、上 10、下 16 + 安全区），
/// 竖着排、隔 4。Buttons side by side go in `RowOrColumnLayout` (stacked when the line is too narrow), not in `ViewThatFits`:
/// the audit flags texts in its hidden copies (see `RowOrColumnLayout`).
struct DetailSheetFooter<Content: View>: View {
    let content: Content

    init(@ViewBuilder content: () -> Content) {
        self.content = content()
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            content
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.top, 10)
        .padding(.leading, NotebookMetrics.textLeading)
        .padding(.trailing, NotebookMetrics.trailingGutter)
        .padding(.bottom, 16)
        .background {
            NotebookColor.sheet.color
                .ignoresSafeArea(edges: .bottom)
        }
        .overlay(alignment: .top) {
            Rectangle()
                .fill(NotebookColor.rule.color)
                .frame(height: NotebookMetrics.hairline)
                .accessibilityHidden(true)
        }
    }
}

#if DEBUG
/// 预览：一个详情页（关闭键、标题、一段说明、来源行）与一个带页脚的弹层；浅色与深色各一份。
private struct DetailSheetFramePreview: View {
    let showsFooter: Bool

    var body: some View {
        Color.clear
            .sheet(isPresented: .constant(true)) {
                sheet
                    .presentationDetents(showsFooter ? [.medium] : [.large])
            }
    }

    @ViewBuilder
    private var sheet: some View {
        if showsFooter {
            DetailSheetFrame(mark: .timer, label: Text(verbatim: "Focus ended"), stamp: Text(verbatim: "10:02 – 11:47 AM"),
                             title: Text(verbatim: "You focused for 1h\u{00A0}35m")) {
                Text(verbatim: "How did this session feel?")
                    .notebookText(.lead)
            } footer: {
                DetailSheetFooter {
                    Button {} label: { Text(verbatim: "Skip") }
                        .buttonStyle(.notebookLink(.regular))
                }
            }
        } else {
            DetailSheetFrame(
                mark: .slope, label: Text(verbatim: "Slope"), stamp: Text(verbatim: "since Fri, Oct 3"),
                title: Text(verbatim: "Flat · Steady"),
                close: NotebookCloseAction(identifier: "preview.close", action: {}), identifier: "preview.sheet"
            ) {
                Text(verbatim: "We compare your last 7 nights of HRV with your own past 4 weeks.")
                    .notebookText(.body)
                    .fixedSize(horizontal: false, vertical: true)
                SourceTagLine(Text(verbatim: "Data by WHOOP"))
                    .padding(.top, 16)
            }
        }
    }
}

#Preview("Detail sheet, light") {
    DetailSheetFramePreview(showsFooter: false)
}

#Preview("Detail sheet, dark") {
    DetailSheetFramePreview(showsFooter: false)
        .preferredColorScheme(.dark)
}

#Preview("Sheet with footer, light") {
    DetailSheetFramePreview(showsFooter: true)
}

#Preview("Sheet with footer, dark") {
    DetailSheetFramePreview(showsFooter: true)
        .preferredColorScheme(.dark)
}
#endif
