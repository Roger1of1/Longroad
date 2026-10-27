import SwiftUI

/// 读数条目（D-UI-8、D-UI-9「每个读数是一条带日期的记录，四部分固定」；样稿 `entryHTML`、`.entry`）：页边栏里的图标，
/// 小型大写的标签 + 记录时刻（+ 可选的置信刻痕），一句白话，量值行（数值、微缩图、上下文），右边一个箭头。整行是一个按钮，点开详情页。
///
/// - **一律可折行，不单行截断**（D-UI-10 第 21 条）：句子与上下文按需折行；无障碍字号下量值行改竖排（`ReadoutMeasure`）。
///   样稿 83 pt 的固定行高只是缺省字号下的样子，这里按内容长高。
/// - 「还没有」（`isPending`，样稿 `.is-pending`）：同样四部分、同样三列，页边图标降到 ink-3、句子降到 ink-2；数值写「—」、微缩图是一条虚线
///  （调用方用 `ReadoutValue.pending` 与 `PendingMicroMark`），上下文说它在等什么。绝不拿昨天的数冒充今天的。
/// - 组件不读端口：字、数、标识都由调用方给（键、数字格式化与「scene.entry.<key>」的标识在第 2 步的首页里）。读屏缺省把各部分连起来读；
///   调用方可以给 `spokenLabel`（样稿「<Label>, <title>. Open details」）。标识经 `identifier` 只挂在整行按钮上
///  （不挂在外面：外面一挂，叠层里的「Tap to show」也会被盖成同一个标识）。
/// - 量值行里要放一个能单独点的按钮时（首页身体年龄的「Tap to show」），给 `measureIsInteractive: true`：整行按钮里那一块留空，
///   同样的版面在上面再叠一层、只露出量值行，按钮就既能单独点、又能被读屏单独读到（SwiftUI 的按钮不能套按钮）。
/// - Each entry is a card of its own (D-UI-15 v3; seed `pieceSeed`), 16 pt inside the screen's edges
///   (`NotebookMetrics.homePieceOutset`): the icon sits in the card's left column (16-60 pt, centred at 38) with the rest, and
///   no printed rule under it. The chevron sits 16 pt inside the card (`trailingInset`). Pressed, the card takes the pen wash.
struct ReadoutEntry<Measure: View>: View {
    let mark: NotebookMark
    let label: Text
    let stamp: Text?
    let title: Text
    let confidence: ConfidenceMarks?
    let isPending: Bool
    let spokenLabel: Text?
    let identifier: String?
    /// The entry's paper piece.
    let pieceSeed: Int
    let measureIsInteractive: Bool
    let action: () -> Void
    let measure: () -> Measure

    init(
        mark: NotebookMark,
        label: Text,
        stamp: Text? = nil,
        title: Text,
        confidence: ConfidenceMarks? = nil,
        isPending: Bool = false,
        spokenLabel: Text? = nil,
        identifier: String? = nil,
        pieceSeed: Int,
        measureIsInteractive: Bool = false,
        action: @escaping () -> Void,
        @ViewBuilder measure: @escaping () -> Measure
    ) {
        self.mark = mark
        self.label = label
        self.stamp = stamp
        self.title = title
        self.confidence = confidence
        self.isPending = isPending
        self.spokenLabel = spokenLabel
        self.identifier = identifier
        self.pieceSeed = pieceSeed
        self.measureIsInteractive = measureIsInteractive
        self.action = action
        self.measure = measure
    }

    var body: some View {
        Button(action: action) {
            ReadoutEntryLayout(
                mark: mark, label: label, stamp: stamp, title: title, confidence: confidence, isPending: isPending,
                layer: measureIsInteractive ? .allButMeasure : .everything, measure: measure()
            )
        }
        .buttonStyle(NotebookPieceRowButtonStyle(seed: pieceSeed, outset: NotebookMetrics.homePieceOutset))
        .modifier(EntryAccessibility(label: spokenLabel, identifier: identifier))
        .overlay {
            if measureIsInteractive {
                ReadoutEntryLayout(
                    mark: mark, label: label, stamp: stamp, title: title, confidence: confidence, isPending: isPending,
                    layer: .measureOnly, measure: measure()
                )
            }
        }
    }
}

extension ReadoutEntry where Measure == ReadoutMeasure<PendingMicroMark> {
    /// 「还没有」的条目：数值「—」、虚线微缩图、上下文说在等什么（样稿 first run 与 Apple Watch 等数据的那几条）。
    init(pendingMark mark: NotebookMark, label: Text, stamp: Text? = nil, title: Text, context: Text, spokenLabel: Text? = nil,
         identifier: String? = nil, pieceSeed: Int, action: @escaping () -> Void) {
        self.init(mark: mark, label: label, stamp: stamp, title: title, isPending: true, spokenLabel: spokenLabel, identifier: identifier,
                  pieceSeed: pieceSeed, action: action) {
            ReadoutMeasure(value: ReadoutValue.pending, context: context) { PendingMicroMark() }
        }
    }
}

/// 条目的版面（按钮的标签、以及 `measureIsInteractive` 时叠在上面的那一层共用同一份，保证两层逐点对齐）。
private struct ReadoutEntryLayout<Measure: View>: View {
    enum Layer {
        case everything
        case allButMeasure
        case measureOnly
    }

    let mark: NotebookMark
    let label: Text
    let stamp: Text?
    let title: Text
    let confidence: ConfidenceMarks?
    let isPending: Bool
    let layer: Layer
    let measure: Measure

    @ScaledMetric(relativeTo: .body) private var iconSize: CGFloat = NotebookMetrics.entryIcon
    @ScaledMetric(relativeTo: .footnote) private var chevronSize: CGFloat = NotebookMetrics.chevron

    private var showsFrame: Bool { layer != .measureOnly }

    var body: some View {
        HStack(alignment: .center, spacing: 0) {
            VStack(alignment: .leading, spacing: 4) {
                eyebrow
                    .padding(.leading, NotebookMetrics.textLeading)
                    .entryLayer(visible: showsFrame)
                titleRow
                    .entryLayer(visible: showsFrame)
                measure
                    .padding(.leading, NotebookMetrics.textLeading)
                    .entryLayer(visible: layer != .allButMeasure)
            }
            .padding(.top, 13)
            .padding(.bottom, 11)
            chevron
                .entryLayer(visible: showsFrame)
        }
        .padding(.trailing, Self.trailingInset)
    }

    /// The chevron's column ends this far in from the screen's edge, so the chevron (4 to 20 pt into its 34-pt column) ends 16 pt
    /// inside the entry's card, as Home's text does (`NotebookMetrics.pieceTextTrailing`).
    private static var trailingInset: CGFloat { NotebookMetrics.pieceTextTrailing - 14 }

    /// 标签、时刻、置信刻痕（样稿 `.eb`：小型大写 12.5 + Reddit Mono 10.5，隔 9）。
    ///
    /// `LabelStampLayout` instead of an `HStack` (same look whenever the line fits): when it is too narrow, the stamp and marks
    /// go under the label instead of squeezing it. In the `HStack` the audit's pseudo-language pass flagged "Weather" on Home
    /// (Mac close-out of 22 October 2026); with the layout it passed (23 October; see the layout for the audit lab's result).
    private var eyebrow: some View {
        LabelStampLayout(alignment: .firstTextBaseline, gap: 9) {
            label
                .notebookText(.sectionCaption)
                .fixedSize(horizontal: false, vertical: true)
            if stamp != nil || confidence != nil {
                EyebrowStamp(stamp: stamp, confidence: confidence)
            }
        }
        .fixedSize(horizontal: false, vertical: true)
    }

    /// 页边图标 + 那一句（图标与句子居中对齐；句子 17.5 中等，可折行）。
    private var titleRow: some View {
        HStack(alignment: .center, spacing: 0) {
            MarkImage(mark)
                .frame(width: iconSize, height: iconSize)
                .foregroundStyle(isPending ? NotebookColor.ink3.color : NotebookColor.ink.color)
                .frame(width: NotebookMetrics.pieceColumnWidth)
                .padding(.leading, NotebookMetrics.pieceInset)
            title
                .notebookText(.entrySentence, color: isPending ? NotebookColor.ink2 : NotebookColor.ink)
                .fixedSize(horizontal: false, vertical: true)
                .padding(.leading, NotebookMetrics.textGap)
                .frame(maxWidth: .infinity, alignment: .leading)
        }
    }

    private var chevron: some View {
        MarkImage(.chevron)
            .frame(width: chevronSize, height: chevronSize)
            .foregroundStyle(NotebookColor.ink3.color)
            .padding(.leading, 4)
            .frame(width: NotebookMetrics.chevronColumn, alignment: .leading)
    }
}

/// What follows an entry's label on its eyebrow line: the time stamp and the confidence marks, 9 pt apart on the label's
/// baseline (one piece, so `LabelStampLayout` keeps them together after the label or under it).
private struct EyebrowStamp: View {
    let stamp: Text?
    let confidence: ConfidenceMarks?

    var body: some View {
        HStack(alignment: .firstTextBaseline, spacing: 9) {
            if let stamp {
                stamp
                    .notebookText(.stamp)
            }
            if let confidence {
                // 只画刻痕：刻痕底边落在标签的基线上；写出词（早期估计）：词的基线对齐标签的基线。
                let showsWords: Bool = confidence.showsWords
                confidence
                    .alignmentGuide(.firstTextBaseline) { dimensions in
                        showsWords ? dimensions[.firstTextBaseline] : dimensions[.bottom]
                    }
            }
        }
    }
}

/// 量值行（样稿 `.ms`：数值 82 | 微缩图 56 × 12 | 上下文，列间 12）。缺省字号下三列对齐；无障碍字号下数值与微缩图一行、上下文另起一行。
/// 数值从不截断（必要时把这一列撑宽），上下文可折行。
struct ReadoutMeasure<MicroMark: View>: View {
    let value: ReadoutValue
    let context: Text?
    let microMark: MicroMark

    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    @ScaledMetric(relativeTo: .title3) private var valueColumn: CGFloat = 82

    init(value: ReadoutValue, context: Text? = nil, @ViewBuilder microMark: () -> MicroMark) {
        self.value = value
        self.context = context
        self.microMark = microMark()
    }

    var body: some View {
        if dynamicTypeSize.isAccessibilitySize {
            VStack(alignment: .leading, spacing: 4) {
                HStack(alignment: .center, spacing: 12) {
                    value
                    markView
                }
                contextView
            }
        } else {
            HStack(alignment: .center, spacing: 12) {
                value
                    .frame(minWidth: valueColumn, alignment: .leading)
                markView
                contextView
                    .frame(maxWidth: .infinity, alignment: .leading)
            }
        }
    }

    private var markView: some View {
        microMark
            .frame(width: 56, height: 12)
            .accessibilityHidden(true)
    }

    @ViewBuilder
    private var contextView: some View {
        if let context {
            context
                .notebookText(.secondary)
                .fixedSize(horizontal: false, vertical: true)
        }
    }
}

extension ReadoutMeasure where MicroMark == EmptyView {
    /// 没有微缩图的量值行（微缩图那一栏留空，三列照样对齐）。
    init(value: ReadoutValue, context: Text? = nil) {
        self.init(value: value, context: context) { EmptyView() }
    }
}

/// 数值：Reddit Mono 细 20 的数 + Mono 11 次要墨的单位（样稿 `.val` 与 `.val small`），可以几段连写（「4 h 10 m」）。
/// 数由调用方格式化好（千分位、四舍五入在纯函数里）；单位是目录里的键。
struct ReadoutValue: View {
    struct Segment {
        let number: Text
        let unit: Text?
    }

    let segments: [Segment]
    let isPending: Bool

    init(_ number: Text, unit: Text? = nil) {
        self.segments = [Segment(number: number, unit: unit)]
        self.isPending = false
    }

    init(segments: [Segment]) {
        self.segments = segments
        self.isPending = false
    }

    private init(pendingDash: Text) {
        self.segments = [Segment(number: pendingDash, unit: nil)]
        self.isPending = true
    }

    /// 「还没有」：一个 em dash，最淡的墨（样稿 `.val.none`）。读屏不读它（句子已经说了在等什么）。
    static var pending: ReadoutValue { ReadoutValue(pendingDash: Text(verbatim: "\u{2014}")) }

    var body: some View {
        HStack(alignment: .firstTextBaseline, spacing: 5) {
            ForEach(segments.indices, id: \.self) { index in
                segment(segments[index])
            }
        }
        .fixedSize()
        .accessibilityElement(children: .combine)
        .accessibilityHidden(isPending)
    }

    private func segment(_ segment: Segment) -> some View {
        HStack(alignment: .firstTextBaseline, spacing: 2) {
            segment.number
                .notebookText(.value, color: isPending ? NotebookColor.ink3 : NotebookColor.ink)
            if let unit = segment.unit {
                unit
                    .notebookText(.unit)
            }
        }
    }
}

/// 「还没有」的微缩图：一条 ink-3 的虚线基线（样稿 `markPending()`：1.5 pt、虚线 2.5 / 3）。
struct PendingMicroMark: View {
    var body: some View {
        DashedBaseline()
            .stroke(NotebookColor.ink3.color, style: StrokeStyle(lineWidth: 1.5, dash: [2.5, 3]))
    }
}

/// 框正中一条横线（从左 1 到右 1）。
struct DashedBaseline: Shape {
    nonisolated func path(in rect: CGRect) -> Path {
        var path = Path()
        path.move(to: CGPoint(x: rect.minX + 1, y: rect.midY))
        path.addLine(to: CGPoint(x: rect.maxX - 1, y: rect.midY))
        return path
    }
}

/// 整行按钮的读屏标签与标识：有就挂、没有就不挂（标签为 `nil` 时读屏按子视图连读）。
private struct EntryAccessibility: ViewModifier {
    let label: Text?
    let identifier: String?

    @ViewBuilder
    func body(content: Content) -> some View {
        switch (label, identifier) {
        case let (label?, identifier?):
            content.accessibilityLabel(label).accessibilityIdentifier(identifier)
        case let (label?, nil):
            content.accessibilityLabel(label)
        case let (nil, identifier?):
            content.accessibilityIdentifier(identifier)
        case (nil, nil):
            content
        }
    }
}

private extension View {
    /// 叠层的一层只露出自己那一部分：其余部分照样占位（两层逐点对齐），但不画、不接点击、读屏不读。
    func entryLayer(visible: Bool) -> some View {
        opacity(visible ? 1 : 0)
            .allowsHitTesting(visible)
            .accessibilityHidden(!visible)
    }
}

#if DEBUG
/// 预览：四条读数（坡度带置信刻痕、天气、隐藏着的身体年龄带「Tap to show」、还没有的今天的路）；浅色与深色各一份。
private struct ReadoutEntryPreview: View {
    var body: some View {
        ScrollView {
            VStack(spacing: NotebookMetrics.pieceSpacing) {
                ReadoutEntry(
                    mark: .slope, label: Text(verbatim: "Slope"), stamp: Text(verbatim: "since Oct 3"),
                    title: Text(verbatim: "Gentle slope · Steady"),
                    confidence: ConfidenceMarks(marks: 3, words: Text(verbatim: "High confidence"), showsWords: false),
                    pieceSeed: 0, action: {}
                ) {
                    ReadoutMeasure(value: ReadoutValue(Text(verbatim: "46"), unit: Text(verbatim: "ms")),
                                   context: Text(verbatim: "usual 41–55")) {
                        PendingMicroMark()
                    }
                }
                ReadoutEntry(
                    mark: .weatherClear, label: Text(verbatim: "Weather"), stamp: Text(verbatim: "10:00 AM"),
                    title: Text(verbatim: "Clear until 2:10 PM, then a long cloudy stretch into the evening"), pieceSeed: 0, action: {}
                ) {
                    ReadoutMeasure(
                        value: ReadoutValue(segments: [
                            .init(number: Text(verbatim: "4"), unit: Text(verbatim: "h")),
                            .init(number: Text(verbatim: "10"), unit: Text(verbatim: "m")),
                        ]),
                        context: Text(verbatim: "hit rate 72%")
                    )
                }
                ReadoutEntry(
                    mark: .bodyAge, label: Text(verbatim: "Body age"), stamp: Text(verbatim: "Mon, Oct 6"),
                    title: Text(verbatim: "Hidden for privacy"), pieceSeed: 2, measureIsInteractive: true, action: {}
                ) {
                    HStack(spacing: 12) {
                        HatchedVeilRevealButton(title: Text(verbatim: "Tap to show"), spokenLabel: Text(verbatim: "Show body age"),
                                                action: {})
                        Text(verbatim: "updates Mondays")
                            .notebookText(.secondary)
                    }
                }
                ReadoutEntry(
                    pendingMark: .todaysRoad, label: Text(verbatim: "Today’s road"), stamp: Text(verbatim: "not yet"),
                    title: Text(verbatim: "Starts with last night's sleep"), context: Text(verbatim: "after the sync"), pieceSeed: 0, action: {}
                )
            }
            .padding(.top, 24)
        }
        .notebookPage(pattern: .grid(offset: NotebookMetrics.homeGridOffset))
    }
}

#Preview("Readout entries, light") {
    ReadoutEntryPreview()
}

#Preview("Readout entries, dark") {
    ReadoutEntryPreview()
        .preferredColorScheme(.dark)
}
#endif
