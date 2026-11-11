import SwiftUI

/// 索引页（D-UI-9「设置 = 页边图标加横线行，不用系统灰色分组列表」；样稿 unlock-settings-methods 的 `.view`、`.phdr`、`.pbody`、`.p-title`、
/// `.p-lead`）：设置、它的各个子页、方法页都是这一种页——笔记本的纸、顶上一行页眉（页边栏里的返回记号 + 小型大写的「回到哪一页」）、
/// 下面一条可滚动的正文：大标题（说明你在哪一页）、可选的导语、各节。
///
/// - 用在 `NavigationStack` 里：系统导航栏藏起来，页眉自己画。返回键调 `dismiss`——推进来的页是退一页，设置的首页（弹层的根）是收起弹层；
///   读屏的「两指 Z」同样退回（`.accessibilityAction(.escape)`）。系统的边缘右滑返回照常（只藏了栏，没藏返回）。
/// - 整页是一个容器元素，标识由调用方给（`settings.screen`、`settings.dataScreen`、`methods.screen`……），里面的元素照常可被找到。
/// - 正文的标题与导语从正文列（72）起；各节（`IndexSection`、横线行）自己带页边栏，铺满整页宽。底下留 96，最后一行不贴着 Home 指示条。
///   样稿的底部渐隐不做（滚到底边的字对比度不够，无障碍审计会报）。
struct IndexPage<Content: View>: View {
    let backLabel: Text
    let backIdentifier: String?
    let title: Text
    let lead: Text?
    let identifier: String
    let content: Content

    @Environment(\.dismiss) private var dismiss

    init(
        backLabel: Text,
        backIdentifier: String? = nil,
        title: Text,
        lead: Text? = nil,
        identifier: String,
        @ViewBuilder content: () -> Content
    ) {
        self.backLabel = backLabel
        self.backIdentifier = backIdentifier
        self.title = title
        self.lead = lead
        self.identifier = identifier
        self.content = content()
    }

    var body: some View {
        VStack(spacing: 0) {
            RunningHead(label: backLabel, identifier: backIdentifier) {
                dismiss()
            }
            ScrollView {
                VStack(alignment: .leading, spacing: 0) {
                    IndexPageTitle(title: title, lead: lead)
                    content
                }
                // Laid down once per run of the app, the first time the page is opened (`Paper.travel`).
                .arrivesOnce(at: "index." + identifier)
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(.bottom, 96)
            }
            .scrollIndicators(.hidden)
        }
        .notebookPage()
        .toolbar(.hidden, for: .navigationBar)
        .modifier(NotebookContainerIdentifier(identifier: identifier))
        .accessibilityAction(.escape) {
            dismiss()
        }
    }
}

/// 页的大标题（27 中等，读屏的标题）与导语（16.5，次要墨）：从正文列起，右留 24。
private struct IndexPageTitle: View {
    let title: Text
    let lead: Text?

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            title
                .notebookText(.pageTitle)
                .fixedSize(horizontal: false, vertical: true)
                .accessibilityAddTraits(.isHeader)
            if let lead {
                lead
                    .notebookText(.lead)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .padding(.top, 6)
        .padding(.bottom, Self.spaceBelow)
        .padding(.leading, NotebookMetrics.textLeading)
        .padding(.trailing, 24)
    }

    /// With the cards' own 12-pt gap above the first card, 22 pt between the title (or lead) and it (D-UI-15 carried to the
    /// settings pages, 28 October 2026), the space the pages kept above their first row before.
    private static var spaceBelow: CGFloat { 10 }
}

/// 页眉（样稿 `.phdr`、`.backbtn`：高 48；返回记号 24 居中在页边栏里一个 44 × 44 的键上，右边隔 20 是小型大写的页名）。
/// 读屏读「Back to <页名>」（`common.backTo %@`），不读记号。整个返回键是一个按钮，按下垫 `ink-wash`。
struct RunningHead: View {
    let label: Text
    let identifier: String?
    let action: () -> Void

    @ScaledMetric(relativeTo: .body) private var iconSize: CGFloat = NotebookMetrics.marginIcon

    var body: some View {
        HStack(spacing: 0) {
            backButton
            Spacer(minLength: 0)
        }
        .padding(.leading, 8)
        .frame(minHeight: 48)
    }

    @ViewBuilder
    private var backButton: some View {
        if let identifier {
            button
                .accessibilityIdentifier(identifier)
        } else {
            button
        }
    }

    /// The page name sits in a `LabelStampLayout` with no trailing piece: the layout reports up to 8 pt more than the name needs,
    /// so the name is offered more than its own width (in the plain `HStack` it got exactly its width, padding or not, and the
    /// audit's pseudo-language pass flagged "Settings" as possibly clipped, Mac close-out of 22 October 2026). The trailing padding
    /// drops from 12 to 4 so that slack plus padding keep the button the same width as before.
    private var button: some View {
        Button(action: action) {
            HStack(spacing: 0) {
                MarkImage(.back)
                    .frame(width: iconSize, height: iconSize)
                    .frame(width: NotebookMetrics.minimumHitTarget, height: NotebookMetrics.minimumHitTarget)
                LabelStampLayout(alignment: .center, gap: 0) {
                    label
                        .notebookText(.headerLabel)
                        .fixedSize(horizontal: false, vertical: true)
                }
                .padding(.leading, 20)
                .padding(.trailing, 4)
            }
        }
        .buttonStyle(.notebookIcon)
        .accessibilityLabel(Text("common.backTo \(label)"))
    }
}

/// 索引页的一节（样稿 `.ix`、`.ixm`、`.ixh`、`.lns`、`.foot`）：一个记号挂在页边栏里、与小型大写的节名（可带一个时刻样的小注）同一行；
/// 下面一条印刷横线，然后是这一节的横线行（`RuledRow`、`TickBoxRow`……各自画底下那条线）；可选的脚注（13.5，次要墨；可以几句，各占一段）。
/// 节名是读屏的标题（可以按标题跳节）。节与节之间空 26。
///
/// `style: .card(seed:)` (D-UI-15 carried to the settings pages, 28 October 2026): the whole section is one card
/// (`NotebookCard`), 12 pt below the one above. The mark sits in the card's left column and the name at the card's top, then the
/// printed rule and the rows; the footnotes are fine print at the card's foot, under the last row's rule. The pad style (the
/// default, the methods contents) is unchanged.
struct IndexSection<Rows: View>: View {
    /// How the section is laid out.
    enum Style: Sendable {
        /// On the pad, 26 pt below the section above.
        case pad
        /// On a card of its own (`seed`, a constant per place).
        case card(seed: Int)
    }

    let mark: NotebookMark
    let title: Text
    let stamp: Text?
    let footnotes: [Text]
    let style: Style
    let rows: Rows

    @ScaledMetric(relativeTo: .body) private var iconSize: CGFloat = NotebookMetrics.marginIcon

    init(mark: NotebookMark, title: Text, stamp: Text? = nil, footnote: Text? = nil, style: Style = .pad,
         @ViewBuilder rows: () -> Rows) {
        self.init(mark: mark, title: title, stamp: stamp, footnotes: footnote.map { [$0] } ?? [], style: style, rows: rows)
    }

    init(mark: NotebookMark, title: Text, stamp: Text? = nil, footnotes: [Text], style: Style = .pad,
         @ViewBuilder rows: () -> Rows) {
        self.mark = mark
        self.title = title
        self.stamp = stamp
        self.footnotes = footnotes
        self.style = style
        self.rows = rows()
    }

    var body: some View {
        switch style {
        case .pad:
            sectionContent
                .padding(.top, 26)
        case .card(let seed):
            NotebookCard(seed: seed, top: 14, bottom: footnotes.isEmpty ? 4 : 15, endsWithRuledRow: footnotes.isEmpty) {
                sectionContent
            }
            .padding(.top, NotebookMetrics.pieceSpacing)
        }
    }

    /// The name line, the rule, the rows and the footnotes (on a card, the name line's mark goes in the card's left column).
    private var sectionContent: some View {
        VStack(alignment: .leading, spacing: 0) {
            SurfaceMarginRow(alignment: .center) {
                MarkImage(mark)
                    .frame(width: iconSize, height: iconSize)
                    .foregroundStyle(NotebookColor.ink.color)
            } content: {
                heading
            }
            .padding(.bottom, 6)
            NotebookRule()
            rows
            if !footnotes.isEmpty {
                VStack(alignment: .leading, spacing: 6) {
                    ForEach(footnotes.indices, id: \.self) { index in
                        footnotes[index]
                            .notebookText(.fine)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                }
                .padding(.leading, NotebookMetrics.textLeading)
                .padding(.trailing, 24)
                .padding(.top, 9)
            }
        }
    }

    /// The section name and its stamp. `LabelStampLayout` instead of an `HStack`: same look when both fit, the stamp under the
    /// name when they do not (see the layout). The audit's pseudo-language pass flagged "From Apple Health" both in the `HStack`
    /// and in the layout's first version (Mac close-outs of 22 and 23 October 2026), which this change does not explain: the
    /// section has no stamp. Its rows below (`RuledRow`, a `ViewThatFits`) are the other candidate.
    private var heading: some View {
        LabelStampLayout(alignment: .firstTextBaseline, gap: 9) {
            title
                .notebookText(.sectionCaption)
                .fixedSize(horizontal: false, vertical: true)
            if let stamp {
                stamp
                    .notebookText(.stamp)
            }
        }
        .frame(minHeight: 24, alignment: .leading)
        .accessibilityElement(children: .combine)
        .accessibilityAddTraits(.isHeader)
    }
}

#if DEBUG
/// 预览：设置首页的样子（页眉、标题、两节，each on its card）；浅色与深色各一份。
private struct IndexPagePreview: View {
    @State private var training = false

    var body: some View {
        NavigationStack {
            IndexPage(backLabel: Text(verbatim: "Home"), title: Text(verbatim: "Settings"), identifier: "preview.page") {
                IndexSection(mark: .link, title: Text(verbatim: "Connections"),
                             footnote: Text(verbatim: "Night data is where your sleep and overnight readings come from."),
                             style: .card(seed: 3)) {
                    RuledRow(title: Text(verbatim: "WHOOP"), showsChevron: true, action: {}) {
                        Text(verbatim: "Connected")
                            .notebookText(.secondary)
                    }
                }
                IndexSection(mark: .person, title: Text(verbatim: "You"), style: .card(seed: 5)) {
                    RuledRow(title: Text(verbatim: "Birth year"), note: Text(verbatim: "from Health")) {
                        Text(verbatim: "1985")
                            .notebookText(.settingValue)
                    }
                    TickBoxRow(title: Text(verbatim: "Regular training"), isOn: $training)
                }
            }
        }
    }
}

#Preview("Index page, light") {
    IndexPagePreview()
}

#Preview("Index page, dark") {
    IndexPagePreview()
        .preferredColorScheme(.dark)
}
#endif
