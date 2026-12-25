import AppCore
import AppPresentation
import SwiftUI

// 详情页共用的几块（样稿 field-notebook 的 `.fig`、`.facts`、`.sec`、`.src`、`.legend`；D-UI-8 详情页）：大读数与说明、一条事实（`DetailFact`，给 `DetailRows` 的行）、
// 带小标题的一节、数据来源行、图例。只排版：字、数、标识都由各页给；一律可折行、不缩字（D-UI-10 第 21 条）。

/// 大读数（样稿 `.fig`）：Reddit Mono 细 54 的数 + 单位（可以几段连写「4 h 10 m」），下面一行说明（可以没有）；数的右边可选一个限定词
///（body age's "Early", a quiet small-caps label in the second ink, as the entry's eyebrow sets it）。
/// 放不下时限定词另起一行。没有数时只有说明。
///
/// One `LabelStampLayout` (the qualifier right after the figure; until 25 December 2026 at the line's far end) instead of a
/// `ViewThatFits` with two copies of the figure: one set of views through the audit's text-size steps (see `RowOrColumnLayout`).
/// Until 20 November 2026 the slot held the confidence tally and its words (D-UI-10 item 5, amended).
struct DetailFigure: View {
    let value: HeroValue?
    /// The line under the value; nil: the page says it elsewhere (body age, whose sentence stands under the number).
    let caption: Text?
    /// "Early"; nil for none.
    var qualifier: Text? = nil
    /// A pencil mark under the value (D-UI-14 item 3); nil draws none.
    var emphasis: HeroEmphasis? = nil

    @ScaledMetric(relativeTo: .largeTitle) private var markScale: CGFloat = 1

    var body: some View {
        LabelStampLayout(alignment: .lastTextBaseline, gap: 14, lineGap: 8) {
            figure
            if let qualifier {
                qualifier
                    .notebookText(.marginLabel)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .padding(.bottom, 14)
    }

    private var figure: some View {
        VStack(alignment: .leading, spacing: 2) {
            if let value {
                value
                    .overlay(alignment: .bottom) { emphasisMark }
            }
            if let caption {
                caption
                    .notebookText(.fine)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
    }

    /// The mark sits in the value's descent, under the digits, as wide as the value; it takes no layout space.
    @ViewBuilder
    private var emphasisMark: some View {
        if let emphasis {
            MarkImage(emphasis.mark, stretches: true)
                .frame(height: emphasis.height * markScale)
                .foregroundStyle(NotebookColor.ink2.color)
                .inkRevealed(beat: .underline)
                .offset(y: 2 * markScale)
                .accessibilityHidden(true)
        }
    }
}

/// A pencil mark under a detail page's hero value (D-UI-14 item 3: inked underlines in the notebook layer). The slope page
/// carries two lines (mock E); the weather, road and body-age pages one.
enum HeroEmphasis {
    case underline
    case doubleUnderline

    var mark: NotebookMark {
        switch self {
        case .underline: .underline
        case .doubleUnderline: .underlineDouble
        }
    }

    /// The mark's height at the default text size: its grid's height (84 × 8 and 84 × 12), so the pen keeps its width.
    var height: CGFloat {
        switch self {
        case .underline: 8
        case .doubleUnderline: 12
        }
    }
}

/// 大读数的数（样稿 `.big` 与 `.big small`）：数由调用方格式化好，单位是目录里的键。读屏把几段连起来读。
///
/// On one line whenever it fits; on a narrower card (a large text size, Display Zoom) the segments go one under the other and a
/// segment's unit under its number (`RowOrColumnLayout`), instead of the `fixedSize` line that ran past the card ("12,345 steps"
/// on the road page is 224 pt at the default size and 381 at AX3, in a 298-pt card on a 402-pt screen, 9 November 2026). A
/// number alone wider than the card (six digits at the largest accessibility sizes) shrinks just enough to stay on it, never
/// below `smallestNumberScale`, rather than break between its digits.
struct HeroValue: View {
    let segments: [ReadoutValue.Segment]
    /// For each segment, its number on the way to rest (`SettlingNumber`); nil: that number stays as it is. Empty: none settles.
    /// Only used inside a readout that settles (`settles(at:value:)`); anywhere else the numbers are the plain text.
    let onTheWay: [((Double) -> Text)?]

    init(_ number: Text, unit: Text? = nil, onTheWay: ((Double) -> Text)? = nil) {
        self.segments = [ReadoutValue.Segment(number: number, unit: unit)]
        self.onTheWay = [onTheWay]
    }

    init(segments: [ReadoutValue.Segment], onTheWay: [((Double) -> Text)?] = []) {
        self.segments = segments
        self.onTheWay = onTheWay
    }

    /// A whole number that settles on its value (6,240 steps; 46 ms) when its card is read (`settles(at:value:)`).
    init(settling value: Int, unit: Text? = nil) {
        let onTheWay: (Double) -> Text = { (progress: Double) -> Text in
            Text(SettlingAmount.shown(value, progress: progress), format: .number)
        }
        self.init(Text(value, format: .number), unit: unit, onTheWay: onTheWay)
    }

    var body: some View {
        RowOrColumnLayout(rowSpacing: 6, columnSpacing: 0, rowAlignment: .firstTextBaseline) {
            ForEach(segments.indices, id: \.self) { index in
                RowOrColumnLayout(rowSpacing: 3, columnSpacing: 0, rowAlignment: .firstTextBaseline) {
                    SettlingNumber(number: segments[index].number, onTheWay: index < onTheWay.count ? onTheWay[index] : nil)
                        .notebookText(.heroValue)
                        .lineLimit(1)
                        .minimumScaleFactor(Self.smallestNumberScale)
                    if let unit = segments[index].unit {
                        unit
                            .notebookText(.heroUnit)
                    }
                }
            }
        }
        .accessibilityElement(children: .combine)
    }

    /// The least a number is scaled to stay on its card (`DynamicTypeSourceGuardTests` lists this file's reason).
    private static let smallestNumberScale: CGFloat = 0.5
}

/// 一条事实（样稿 `.facts div`）：小型大写的名、数（Mono 19）+ 单位、下面一行小字。数缺时写「—」。
///
/// A value of several numbers, each with its own unit (a duration, "7 h 20 m"), is given as `segments`: each number in the
/// value face and its unit in the small unit style, as every other value on the pages and Home's weather value are set
/// (decided by the lead, 10 November 2026, design QA finding 14: as one string in the value face, "7 h 20 min" drew its units
/// as large as its digits). `value` is then what VoiceOver reads ("7 h 20 min").
struct DetailFact {
    let label: Text
    let value: Text?
    let unit: Text?
    let note: Text?
    var segments: [ReadoutValue.Segment]? = nil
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
            // Name left, note at the line's end at least 16 pt after it (the 8 + 8 a `Spacer` had), or the note 2 pt under the
            // name when both do not fit: one `LabelStampLayout` instead of a `ViewThatFits` with two copies of the name, which
            // the audit flagged ("Last 28 nights") only where the pseudo-language had pushed it to the second copy (see
            // `RowOrColumnLayout`).
            LabelStampLayout(alignment: .firstTextBaseline, gap: 16, placement: .lineEnd) {
                heading
                noteText
            }
            content
        }
        .padding(.top, NotebookMetrics.detailSectionSpacing)
    }

    private var heading: some View {
        title
            .notebookText(.sectionCaption)
            .fixedSize(horizontal: false, vertical: true)
            .accessibilityAddTraits(.isHeader)
    }

    @ViewBuilder
    private var noteText: some View {
        if let note {
            note
                .notebookText(.stamp)
        }
    }
}

/// A card on a detail page (D-UI-15 v3: three per page, not one per section): the sheet shows around it, the card runs from
/// 56 pt (just covering the margin rule) to 16 pt from the sheet's edge (56-386 pt on a 402-pt screen), its text on the 72-pt
/// column with 16 pt of card either side (`NotebookMetrics.detailPieceOutset`, `detailPieceTextTrailing`). The sections on it
/// keep their headings and printed rules. `startsWithSection` drops the first section's space above its heading, so every card
/// starts 16 pt above its first line. `seed` is a constant per place (see `NotebookMetrics` in NotebookPiece.swift).
struct DetailPiece<Content: View>: View {
    let seed: Int
    let startsWithSection: Bool
    let content: Content

    init(seed: Int, startsWithSection: Bool = false, @ViewBuilder content: () -> Content) {
        self.seed = seed
        self.startsWithSection = startsWithSection
        self.content = content()
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            content
        }
        .padding(.top, startsWithSection ? -NotebookMetrics.detailSectionSpacing : 0)
        .padding(.trailing, NotebookMetrics.detailPieceTextTrailing)
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.top, 16)
        .padding(.bottom, 15)
        .notebookPiece(seed: seed, outset: NotebookMetrics.detailPieceOutset)
        .padding(.bottom, NotebookMetrics.pieceSpacing)
    }
}

extension NotebookMetrics {
    /// The space above a detail section's heading.
    static let detailSectionSpacing: CGFloat = 26
}

/// The detail pages' cards by place (D-UI-15 v3): the first three are the slope page's (`SlopePieces`), so every page's
/// headline, facts and chart-and-method cards keep the same edges. Only one page is open at a time, and no two cards on a page
/// share a seed.
enum DetailPieces {
    /// The title and the headline reading.
    static let headline: Int = 3
    /// The facts (the first group after the headline).
    static let facts: Int = 6
    /// The chart, or the method when a page has no chart, with "How it's figured".
    static let chart: Int = 8
    /// The folded card at a page's foot ("How it's figured" and the data source).
    static let method: Int = 5
}

/// The printed rule between two parts of one detail card (README v3: "a `NotebookRule` between the parts inside a block"),
/// 20 pt under the part above; the section below keeps its own space above its heading.
struct DetailPartRule: View {
    var body: some View {
        DetailRuleLine()
            .padding(.top, 20)
    }
}

/// A detail section that sits on the sheet after the cards (the data source, D-UI-15 v3): it starts the usual section space
/// below the last card, not that space plus the gap the card keeps below it.
struct DetailSheetSection<Content: View>: View {
    let content: Content

    init(@ViewBuilder content: () -> Content) {
        self.content = content()
    }

    var body: some View {
        content
            .padding(.top, -NotebookMetrics.pieceSpacing)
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

/// 数据来源一节（D-UI-10 第 9 条，A7）：每个来源一行（名 + 用到的输入，右边「Open WHOOP ›」或「Open Health ›」），
/// 用到 WHOOP 的页底下另写一行「Data by WHOOP」。只戴 Apple Watch 的人这里不出现 WHOOP（`DataSourceRows` 照实给行）。
struct DataSourceSection: View {
    let rows: [DataSourceRows.Row]
    let showsDataByWhoop: Bool

    var body: some View {
        DetailSection(Text("detail.section.source")) {
            DataSourceList(rows: rows, showsDataByWhoop: showsDataByWhoop)
        }
    }
}

/// The source rows and the "Data by WHOOP" line without the section's heading: what the data-source section holds, and what the
/// folded "Data source" of a metric page opens onto.
struct DataSourceList: View {
    let rows: [DataSourceRows.Row]
    let showsDataByWhoop: Bool

    var body: some View {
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
                .notebookFont(NotebookFont.emphasis)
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

/// 图例（样稿 `.legend`）：几样小记号 + 词，一行放不下就折行。One set of items in `RowOrColumnLayout`, not a `ViewThatFits`
/// with two copies (see `RowOrColumnLayout`).
struct ChartLegend: View {
    struct Item {
        let swatch: ChartSwatch
        let label: Text
    }

    let items: [Item]

    var body: some View {
        RowOrColumnLayout(rowSpacing: 14, columnSpacing: 4) {
            ForEach(items.indices, id: \.self) { index in
                item(items[index])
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

/// 图例的小记号：淡彩的带、线、点、面积、虚线。The lines are drawn by hand, as the charts' lines are (`HandDrawnLine`).
enum ChartSwatch: View {
    /// The usual range as a light wash (the slope chart, mock E).
    case wash
    case line
    case dot
    case area
    case dashed
    /// The body-age chart's dashed line at the real age, straight as the chart rules it.
    case reference

    var body: some View {
        switch self {
        case .wash:
            RoundedRectangle(cornerRadius: 2)
                .fill(NotebookColor.washBand.color)
                .padding(.vertical, 1)
        case .line:
            HandDrawnLine(points: Self.stroke, insets: .zero, seed: 92, amplitude: 0.5)
                .stroke(NotebookColor.ink.color, style: StrokeStyle(lineWidth: 1.8, lineCap: .round))
        case .dot:
            Circle()
                .fill(NotebookColor.ink2.color)
                .frame(width: 4, height: 4)
        case .area:
            Rectangle().fill(NotebookColor.penWash.color)
        case .dashed:
            HandDrawnLine(points: Self.stroke, insets: .zero, seed: 93, amplitude: 0.5)
                .stroke(NotebookColor.pen.color, style: StrokeStyle(lineWidth: 1.5, dash: [3, 3]))
        case .reference:
            ChartHLine(y: 0.5)
                .stroke(NotebookColor.ink3.color, style: WeeklyAgeChart.referenceStroke)
        }
    }

    /// A short stroke across the swatch, a little uneven (mock E's legend line).
    private static let stroke: [ChartPoint] = [
        ChartPoint(x: 0.05, y: 0.55), ChartPoint(x: 0.35, y: 0.45), ChartPoint(x: 0.65, y: 0.6), ChartPoint(x: 0.95, y: 0.5),
    ]
}
