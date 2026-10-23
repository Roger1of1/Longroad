import AppCore
import AppPresentation
import SwiftUI

// 详情页共用的几块（样稿 field-notebook 的 `.fig`、`.facts`、`.sec`、`.src`、`.legend`；D-UI-8 详情页）：大读数与说明、两列事实、
// 带小标题的一节、数据来源行、图例。只排版：字、数、标识都由各页给；一律可折行、不缩字（D-UI-10 第 21 条）。

/// 大读数（样稿 `.fig`）：Reddit Mono 细 54 的数 + 单位（可以几段连写「4 h 10 m」），下面一行说明；右边可选置信刻痕（带词）。
/// 放不下时刻痕另起一行。没有数时只有说明（校准中、还没有）。
struct DetailFigure: View {
    let value: HeroValue?
    let caption: Text
    let confidence: ConfidenceMarks?

    var body: some View {
        ViewThatFits(in: .horizontal) {
            HStack(alignment: .lastTextBaseline, spacing: 12) {
                figure
                Spacer(minLength: 0)
                confidence
            }
            VStack(alignment: .leading, spacing: 8) {
                figure
                confidence
            }
        }
        .padding(.bottom, 14)
    }

    private var figure: some View {
        VStack(alignment: .leading, spacing: 2) {
            value
            caption
                .notebookText(.fine)
                .fixedSize(horizontal: false, vertical: true)
        }
    }
}

/// 大读数的数（样稿 `.big` 与 `.big small`）：数由调用方格式化好，单位是目录里的键。读屏把几段连起来读。
struct HeroValue: View {
    let segments: [ReadoutValue.Segment]

    init(_ number: Text, unit: Text? = nil) {
        self.segments = [ReadoutValue.Segment(number: number, unit: unit)]
    }

    init(segments: [ReadoutValue.Segment]) {
        self.segments = segments
    }

    var body: some View {
        HStack(alignment: .firstTextBaseline, spacing: 6) {
            ForEach(segments.indices, id: \.self) { index in
                HStack(alignment: .firstTextBaseline, spacing: 3) {
                    segments[index].number
                        .notebookText(.heroValue)
                    if let unit = segments[index].unit {
                        unit
                            .notebookText(.heroUnit)
                    }
                }
            }
        }
        .fixedSize()
        .accessibilityElement(children: .combine)
    }
}

/// 一条事实（样稿 `.facts div`）：小型大写的名、数（Mono 19）+ 单位、下面一行小字。数缺时写「—」。
struct DetailFact {
    let label: Text
    let value: Text?
    let unit: Text?
    let note: Text?
}

/// 两列事实（样稿 `dl.facts`：上下各一条横线，列间一条竖线）；放不下就上下排。
struct DetailFacts: View {
    let facts: [DetailFact]

    var body: some View {
        ViewThatFits(in: .horizontal) {
            HStack(alignment: .top, spacing: 0) {
                ForEach(facts.indices, id: \.self) { index in
                    DetailFactCell(fact: facts[index])
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .padding(.leading, index == 0 ? 0 : 14)
                        .overlay(alignment: .leading) {
                            if index > 0 {
                                Rectangle()
                                    .fill(NotebookColor.rule.color)
                                    .frame(width: NotebookMetrics.hairline)
                                    .accessibilityHidden(true)
                            }
                        }
                }
            }
            VStack(alignment: .leading, spacing: 10) {
                ForEach(facts.indices, id: \.self) { index in
                    DetailFactCell(fact: facts[index])
                }
            }
        }
        .padding(.vertical, 10)
        .overlay(alignment: .top) { DetailRuleLine() }
        .overlay(alignment: .bottom) { DetailRuleLine() }
        .padding(.bottom, 6)
    }
}

/// 一格事实。读屏把名、数、单位、小字连起来读。
///
/// The name gets a flexible frame, so it is offered the whole cell rather than just its own width (in the side-by-side layout
/// the cell already fills its column, and stacked nothing is drawn beside it, so nothing moves): the audit's pseudo-language
/// pass flagged both names on the slope page as possibly clipped (Mac close-out of 22 October 2026).
private struct DetailFactCell: View {
    let fact: DetailFact

    var body: some View {
        VStack(alignment: .leading, spacing: 3) {
            fact.label
                .notebookText(.factLabel)
                .fixedSize(horizontal: false, vertical: true)
                .frame(maxWidth: .infinity, alignment: .leading)
            HStack(alignment: .firstTextBaseline, spacing: 3) {
                if let value = fact.value {
                    value
                        .notebookText(.factValue)
                } else {
                    Text(verbatim: "\u{2014}")
                        .notebookText(.factValue, color: NotebookColor.ink3)
                        .accessibilityHidden(true)
                }
                if let unit = fact.unit {
                    unit
                        .notebookText(.unit)
                }
            }
            if let note = fact.note {
                note
                    .notebookText(.fine)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .padding(.trailing, 6)
        .accessibilityElement(children: .combine)
    }
}

/// 正文列里的一道印刷横线（铺满这一列）。
struct DetailRuleLine: View {
    var body: some View {
        Rectangle()
            .fill(NotebookColor.rule.color)
            .frame(height: NotebookMetrics.hairline)
            .accessibilityHidden(true)
    }
}

/// 一节（样稿 `.sec`：上面空 26，小型大写的节名 + 右边一个 Mono 小注，下面是内容）。
struct DetailSection<Content: View>: View {
    let title: Text
    let note: Text?
    let content: Content

    init(_ title: Text, note: Text? = nil, @ViewBuilder content: () -> Content) {
        self.title = title
        self.note = note
        self.content = content()
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            ViewThatFits(in: .horizontal) {
                HStack(alignment: .firstTextBaseline, spacing: 16) {
                    heading
                    noteText
                }
                VStack(alignment: .leading, spacing: 2) {
                    heading
                    noteText
                }
            }
            content
        }
        .padding(.top, 26)
    }

    /// The name takes the line up to the note through its own flexible frame, in place of the `Spacer` that used to sit
    /// between them, so in both arrangements it is offered the whole line rather than its own width (the audit's
    /// pseudo-language pass flagged "Last 28 nights" on the slope page as possibly clipped, Mac close-out of 22 October 2026).
    /// Same look: name on the left, note on the right edge; the row's 16 pt spacing is the 8 + 8 the `Spacer` had on its two
    /// sides, so the row is chosen for the same widths as before.
    private var heading: some View {
        title
            .notebookText(.sectionCaption)
            .fixedSize(horizontal: false, vertical: true)
            .frame(maxWidth: .infinity, alignment: .leading)
            .accessibilityAddTraits(.isHeader)
    }

    /// The note on the right. Its layout priority keeps it on one line beside the flexible name (the row is only used when
    /// both fit on one line), as it was beside the `Spacer`.
    @ViewBuilder
    private var noteText: some View {
        if let note {
            note
                .notebookText(.stamp)
                .layoutPriority(1)
        }
    }
}

/// 一段说明（样稿 `.sec p`）。
struct DetailParagraph: View {
    let text: Text

    init(_ text: Text) {
        self.text = text
    }

    var body: some View {
        text
            .notebookText(.body)
            .fixedSize(horizontal: false, vertical: true)
    }
}

/// 标题下面的一段导语（样稿 `.lead`）。
struct DetailLead: View {
    let text: Text

    init(_ text: Text) {
        self.text = text
    }

    var body: some View {
        text
            .notebookText(.lead)
            .fixedSize(horizontal: false, vertical: true)
            .padding(.bottom, 14)
    }
}

/// 「How it's figured」一节。
struct HowItsFigured: View {
    let text: Text

    init(_ text: Text) {
        self.text = text
    }

    var body: some View {
        DetailSection(Text("detail.section.how")) {
            DetailParagraph(text)
        }
    }
}

/// 数据来源一节（D-UI-10 第 9 条，A7）：每个来源一行（名 + 用到的输入，右边「Open WHOOP ›」或「Open Health ›」），
/// 用到 WHOOP 的页底下另写一行「Data by WHOOP」。只戴 Apple Watch 的人这里不出现 WHOOP（`DataSourceRows` 照实给行）。
struct DataSourceSection: View {
    let rows: [DataSourceRows.Row]
    let showsDataByWhoop: Bool

    var body: some View {
        DetailSection(Text("detail.section.source")) {
            VStack(alignment: .leading, spacing: 0) {
                ForEach(rows.indices, id: \.self) { index in
                    DataSourceRowView(row: rows[index])
                }
                if showsDataByWhoop {
                    SourceTagLine(Text("detail.source.dataByWhoop"))
                        .padding(.top, 10)
                }
            }
        }
    }
}

/// 一行来源（样稿 `.src`）。
private struct DataSourceRowView: View {
    let row: DataSourceRows.Row

    @Environment(\.openURL) private var openURL

    var body: some View {
        ViewThatFits(in: .horizontal) {
            HStack(alignment: .center, spacing: 8) {
                words
                Spacer(minLength: 0)
                link
            }
            VStack(alignment: .leading, spacing: 0) {
                words
                link
                    .padding(.leading, -6)
            }
        }
        .padding(.vertical, 6)
        .overlay(alignment: .bottom) { DetailRuleLine() }
    }

    private var words: some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(ReadoutText.source(row.source))
                .font(NotebookFont.emphasis)
                .foregroundStyle(NotebookColor.ink.color)
            ReadoutText.inputs(row.inputs)
                .notebookText(.fine)
                .fixedSize(horizontal: false, vertical: true)
        }
        .accessibilityElement(children: .combine)
    }

    @ViewBuilder
    private var link: some View {
        if let url = URL(string: row.source == .whoop ? AppCoreConstants.Links.whoop : AppCoreConstants.Links.health) {
            Button {
                openURL(url)
            } label: {
                Text(row.source == .whoop ? linkWhoop : linkHealth)
            }
            .buttonStyle(.notebookLink(.small, showsChevron: true))
        }
    }

    private var linkWhoop: LocalizedStringKey { "scene.link.whoop" }
    private var linkHealth: LocalizedStringKey { "scene.link.health" }
}

/// 图例（样稿 `.legend`）：几样小记号 + 词，一行放不下就折行。
struct ChartLegend: View {
    struct Item {
        let swatch: ChartSwatch
        let label: Text
    }

    let items: [Item]

    var body: some View {
        ViewThatFits(in: .horizontal) {
            HStack(spacing: 14) {
                ForEach(items.indices, id: \.self) { index in
                    item(items[index])
                }
            }
            VStack(alignment: .leading, spacing: 4) {
                ForEach(items.indices, id: \.self) { index in
                    item(items[index])
                }
            }
        }
        .padding(.top, 6)
        .accessibilityElement(children: .combine)
    }

    private func item(_ item: Item) -> some View {
        HStack(spacing: 6) {
            item.swatch
                .frame(width: 16, height: 10)
                .accessibilityHidden(true)
            item.label
                .notebookText(.fine)
                .fixedSize(horizontal: false, vertical: true)
        }
    }
}

/// 图例的小记号：带（斜线）、线、点、面积、虚线。
enum ChartSwatch: View {
    case band
    case line
    case dot
    case area
    case dashed

    var body: some View {
        switch self {
        case .band:
            ZStack {
                Rectangle().fill(NotebookColor.washBand.color)
                HatchLines().fill(NotebookColor.hatch.color)
            }
            .clipShape(Rectangle())
        case .line:
            ChartHLine(y: 0.5)
                .stroke(NotebookColor.ink.color, lineWidth: 1.8)
        case .dot:
            Circle()
                .fill(NotebookColor.ink2.color)
                .frame(width: 4, height: 4)
        case .area:
            Rectangle().fill(NotebookColor.penWash.color)
        case .dashed:
            ChartHLine(y: 0.5)
                .stroke(NotebookColor.pen.color, style: StrokeStyle(lineWidth: 1.5, dash: [3, 3]))
        }
    }
}
