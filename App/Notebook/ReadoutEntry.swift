import SwiftUI

/// 读数条目（D-UI-8、D-UI-9「每个读数是一条带日期的记录，四部分固定」；样稿 `entryHTML`、`.entry`）：页边栏里的图标，
/// 小型大写的标签 + 记录时刻（+ an optional qualifier, the body age's "Early estimate"），一句白话，量值行（数值、微缩图、上下文），右边一个箭头。整行是一个按钮，点开详情页。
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
/// - Nothing leaves the card at any text size (9 November 2026): the icon grows with the text up to the left column's width
///   (`largestIcon`), and the chevron's column grows with the chevron (`chevronColumn`).
struct ReadoutEntry<Measure: View>: View {
    let mark: NotebookMark
    let label: Text
    let stamp: Text?
    let title: Text
    /// A word on the record after the stamp: "Early estimate" on the body age's early estimate (A10), set as a quiet label.
    let qualifier: Text?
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
        qualifier: Text? = nil,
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
        self.qualifier = qualifier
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
                mark: mark, label: label, stamp: stamp, title: title, qualifier: qualifier, isPending: isPending,
                layer: measureIsInteractive ? .allButMeasure : .everything, measure: measure()
            )
        }
        .buttonStyle(NotebookPieceRowButtonStyle(seed: pieceSeed, outset: NotebookMetrics.homePieceOutset))
        .modifier(EntryAccessibility(label: spokenLabel, identifier: identifier))
        .overlay {
            if measureIsInteractive {
                ReadoutEntryLayout(
                    mark: mark, label: label, stamp: stamp, title: title, qualifier: qualifier, isPending: isPending,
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
    let qualifier: Text?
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

    /// The chevron's column ends this far in from the screen's edge, so the chevron's frame (4 to 20 pt into its 34-pt column)
    /// ends 16 pt inside the entry's card, as Home's text does (`NotebookMetrics.pieceTextTrailing`). The mark is hung out of
    /// that frame by its trailing bearing (`chevron`), so its ink ends there, not about 6 pt short of it.
    private static var trailingInset: CGFloat { NotebookMetrics.pieceTextTrailing - 14 }

    /// 标签、时刻 and the qualifier（样稿 `.eb`：小型大写 12.5 + Reddit Mono 11，隔 9）。
    ///
    /// `LabelStampLayout` instead of an `HStack` (same look whenever the line fits): when it is too narrow, the stamp and the
    /// qualifier go under the label instead of squeezing it. In the `HStack` the audit's pseudo-language pass flagged "Weather" on Home
    /// (Mac close-out of 22 October 2026); with the layout it passed (23 October; see the layout for the audit lab's result).
    private var eyebrow: some View {
        LabelStampLayout(alignment: .firstTextBaseline, gap: 9) {
            label
                .notebookText(.sectionCaption)
                .fixedSize(horizontal: false, vertical: true)
            if stamp != nil || qualifier != nil {
                EyebrowStamp(stamp: stamp, qualifier: qualifier)
            }
        }
        .fixedSize(horizontal: false, vertical: true)
    }

    /// 页边图标 + 那一句（图标与句子居中对齐；句子 17.5 中等，可折行）。
    private var titleRow: some View {
        let side: CGFloat = min(iconSize, Self.largestIcon)
        return HStack(alignment: .center, spacing: 0) {
            MarkImage(mark)
                .frame(width: side, height: side)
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

    /// The largest the margin icon grows: the card's left column less 4 pt either side. The column keeps its width at every
    /// text size (it is part of the paper, `NotebookMetrics`), and an icon scaled past it reached over the card's left edge from
    /// the first accessibility size (26 pt scales to 43 at AX1 and 61 at AX3, in a 44-pt column).
    private static var largestIcon: CGFloat { NotebookMetrics.pieceColumnWidth - 8 }

    private var chevron: some View {
        MarkImage(.chevron)
            .frame(width: chevronSize, height: chevronSize)
            .foregroundStyle(NotebookColor.ink3.color)
            .offset(x: chevronSize * NotebookMetrics.chevronTrailingBearing)
            .padding(.leading, 4)
            .frame(width: chevronColumn, alignment: .leading)
    }

    /// The chevron's column: 4 pt before the chevron and 14 after it, 34 pt at the default text size
    /// (`NotebookMetrics.chevronColumn`), so the chevron ends 16 pt inside the card at every size. A fixed 34-pt column let the
    /// scaled chevron (41 pt at AX3) run past the card's trailing edge.
    private var chevronColumn: CGFloat { chevronSize + NotebookMetrics.chevronColumn - NotebookMetrics.chevron }
}

/// What follows an entry's label on its eyebrow line: the time stamp and the qualifier ("Early estimate"), 9 pt apart on the
/// label's baseline (one piece, so `LabelStampLayout` keeps them together after the label or under it). The qualifier is a
/// quiet label in the second ink, a size under the reading's name (`marginLabel`), as the stamp beside it is: a note on the
/// record, not a control. Until 20 November 2026 it was pen blue after one of three tally marks (D-UI-10 item 5, amended).
private struct EyebrowStamp: View {
    let stamp: Text?
    let qualifier: Text?

    var body: some View {
        HStack(alignment: .firstTextBaseline, spacing: 9) {
            if let stamp {
                stamp
                    .notebookText(.stamp)
            }
            if let qualifier {
                qualifier
                    .notebookText(.marginLabel)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
    }
}

/// 量值行（样稿 `.ms`：数值 82 | 微缩图 56 × 12 | 上下文，列间 12）。缺省字号下三列对齐；无障碍字号下数值与微缩图一行、上下文另起一行。
/// 数值从不截断，上下文可折行。An optional pencil note (`note`: Home's "Your usual" and "Then cloudy") follows the micro mark.
///
/// What goes where is `ReadoutMeasureLayout`'s (9 November 2026). Roger's iPhone 17 Pro squeezed "Slept 6 h 43 min" into a column
/// of letters beside the chevron and drew the pencil notes past their cards: the `HStack` gave the context whatever width the
/// value and the mark left, and the note hung from the mark at a fixed offset, so a narrower layout (Display Zoom, about 320 pt
/// wide) or a larger text size left the context a few points and pushed the note over the chevron and the card's edge. Now the
/// context stays beside the mark only when it fits there on one line, else it takes a line of its own; the note stays beside the
/// mark only when it fits before the line's end, else it goes under the mark.
struct ReadoutMeasure<MicroMark: View>: View {
    let value: ReadoutValue
    let context: Text?
    let note: Text?
    let microMark: MicroMark

    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    @ScaledMetric(relativeTo: .title3) private var valueColumn: CGFloat = 82

    init(value: ReadoutValue, context: Text? = nil, note: Text? = nil, @ViewBuilder microMark: () -> MicroMark) {
        self.value = value
        self.context = context
        self.note = note
        self.microMark = microMark()
    }

    var body: some View {
        let accessibilitySize: Bool = dynamicTypeSize.isAccessibilitySize
        ReadoutMeasureLayout(valueColumn: accessibilitySize ? 0 : valueColumn, contextBesideMark: !accessibilitySize) {
            value
                .layoutValue(key: ReadoutMeasurePart.self, value: .value)
            microMark
                .frame(width: Self.markSize.width, height: Self.markSize.height)
                .accessibilityHidden(true)
                .layoutValue(key: ReadoutMeasurePart.self, value: .mark)
            if let context {
                context
                    .notebookText(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
                    .layoutValue(key: ReadoutMeasurePart.self, value: .context)
            }
            if let note {
                ReadoutMarginNote(text: note)
                    .layoutValue(key: ReadoutMeasurePart.self, value: .note)
            }
        }
    }

    /// The micro mark's box (the mock's 56 × 12 grid, `MicroMarks.swift`).
    private static var markSize: CGSize { CGSize(width: 56, height: 12) }
}

extension ReadoutMeasure where MicroMark == EmptyView {
    /// 没有微缩图的量值行（微缩图那一栏留空，三列照样对齐）。
    init(value: ReadoutValue, context: Text? = nil) {
        self.init(value: value, context: context) { EmptyView() }
    }
}

/// A pencil note beside an entry's micro mark (D-UI-9, D-UI-14 mock D): Reenie Beanie in pen blue, tilted a little; where it
/// goes is `ReadoutMeasureLayout`'s. Decoration only: hidden from VoiceOver, never the only place a fact appears (the detail
/// page says it), and drawn only in English (D-UI-14 item 4: Chinese has no handwriting face) and below the accessibility sizes,
/// where the larger value and sentence need that space. Offered less than its width (a line narrower than the note), it wraps
/// rather than run past the line.
private struct ReadoutMarginNote: View {
    let text: Text

    @Environment(\.copyLanguage) private var language
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    var body: some View {
        if language == .en, !dynamicTypeSize.isAccessibilitySize {
            text
                .notebookText(.chartNote)
                .fixedSize(horizontal: false, vertical: true)
                .rotationEffect(.degrees(-3))
                .allowsHitTesting(false)
                .accessibilityHidden(true)
        }
    }
}

/// The part of a measure line a subview is (`ReadoutMeasureLayout`).
enum ReadoutMeasurePart: LayoutValueKey {
    case value
    case mark
    case context
    case note

    static let defaultValue: ReadoutMeasurePart = .value
}

/// The measure line's arrangement (`ReadoutMeasure`), so that no text in it is squeezed and nothing leaves the entry's card, at
/// any width and text size:
///
/// - **Value and micro mark:** the value, then the mark `spacing` after the value column (`valueColumn`, at least the value's
///   width), both centred on one line, as the mock's three columns. When the two do not fit side by side (a long value at a large
///   size on a narrow layout), the mark goes under the value, and a value wider than the line is offered the line
///   (`ReadoutValue` then puts its unit under its number).
/// - **Context** ("Slept 7 h 20 min"): beside the mark, `spacing` after it, when `contextBesideMark` and it fits there on one
///   line; otherwise on a line of its own under the value, offered the whole width, where it wraps between words if it must. It
///   never gets a sliver beside the mark to wrap in letter by letter.
/// - **Pencil note:** beside the mark (the mark on the value's line): it starts `noteGap` after the mark, raised `noteLift` above
///   the mark's middle, over the empty space before the chevron, and takes no room of its own, as the mock draws it, when it
///   fits before the line's end. Otherwise it goes on a line of its own, under the mark when it fits from the mark's leading edge,
///   else from the line's start. It never runs over the chevron or past the card.
///
/// A layout rather than a `ViewThatFits` with two copies of the line: one set of views through the accessibility audit's
/// text-size steps (`RowOrColumnLayout`). Pieces line up on their centres, as the `HStack(alignment: .center)` before it did.
struct ReadoutMeasureLayout: Layout {
    /// The value's column on the mark's line (82 pt scaled with the value's text style below the accessibility sizes, 0 at them).
    let valueColumn: CGFloat
    /// The context may sit beside the mark (false at the accessibility sizes, where it always takes its own line).
    let contextBesideMark: Bool
    /// Between the value column, the mark and the context on one line.
    var spacing: CGFloat = 12
    /// Between lines.
    var lineGap: CGFloat = 4
    /// From the mark's trailing edge to a note beside it, and how far that note sits above the mark's middle.
    var noteGap: CGFloat = 10
    var noteLift: CGFloat = 7
    /// How far the tilted note's ink reaches past its frame (the -3° tilt of a 19-pt line, rounded up), kept free before the end.
    var noteTilt: CGFloat = 2

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        arrange(subviews, width: proposal.width).size
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        let offered: CGFloat? = proposal.width.flatMap { width in width.isFinite ? width : nil }
        let arrangement: ReadoutMeasureArrangement = arrange(subviews, width: offered ?? bounds.width)
        for index in subviews.indices {
            let origin: CGPoint = arrangement.origins[index]
            let point = CGPoint(x: bounds.minX + origin.x, y: bounds.minY + origin.y)
            subviews[index].place(at: point, anchor: .topLeading, proposal: arrangement.offers[index])
        }
    }

    /// Where each piece goes for one offered width (nil: the ideal size, everything on one line).
    private func arrange(_ subviews: Subviews, width offered: CGFloat?) -> ReadoutMeasureArrangement {
        var arrangement = ReadoutMeasureArrangement(count: subviews.count)
        let width: CGFloat? = offered.flatMap { value in value.isFinite ? value : nil }
        let parts: [ReadoutMeasurePart] = subviews.map { subview in subview[ReadoutMeasurePart.self] }
        let valueIndex: Int? = parts.firstIndex(of: .value)
        let markIndex: Int? = parts.firstIndex(of: .mark)
        let contextIndex: Int? = parts.firstIndex(of: .context)
        let noteIndex: Int? = parts.firstIndex(of: .note)

        // The value and the mark, side by side when they fit.
        let valueIdeal: CGSize = valueIndex.map { subviews[$0].sizeThatFits(.unspecified) } ?? .zero
        let markSize: CGSize = markIndex.map { subviews[$0].sizeThatFits(.unspecified) } ?? .zero
        let column: CGFloat = max(valueIdeal.width, valueColumn)
        let markX: CGFloat = column + spacing
        let markBeside: Bool = width.map { line in markX + markSize.width <= line } ?? true
        let valueOffer = ProposedViewSize(width: width.map { line in min(valueIdeal.width, line) } ?? valueIdeal.width, height: nil)
        let valueSize: CGSize = valueIndex.map { subviews[$0].sizeThatFits(valueOffer) } ?? .zero

        // The context beside the mark only when it fits there on one line.
        let contextIdeal: CGSize = contextIndex.map { subviews[$0].sizeThatFits(.unspecified) } ?? .zero
        let contextX: CGFloat = markX + markSize.width + spacing
        let contextBeside: Bool = contextIndex != nil && contextBesideMark && markBeside
            && (width.map { line in contextX + contextIdeal.width <= line } ?? true)

        // The first line: centred on the tallest piece on it.
        var lineHeight: CGFloat = valueSize.height
        if markBeside { lineHeight = max(lineHeight, markSize.height) }
        if contextBeside { lineHeight = max(lineHeight, contextIdeal.height) }
        var right: CGFloat = valueSize.width
        if let valueIndex {
            arrangement.place(valueIndex, at: CGPoint(x: 0, y: (lineHeight - valueSize.height) / 2), offer: valueOffer)
        }
        var bottom: CGFloat = lineHeight
        var markFrame = CGRect.zero
        if let markIndex {
            let origin = markBeside
                ? CGPoint(x: markX, y: (lineHeight - markSize.height) / 2)
                : CGPoint(x: 0, y: bottom + lineGap)
            markFrame = CGRect(origin: origin, size: markSize)
            arrangement.place(markIndex, at: origin, offer: ProposedViewSize(markSize))
            right = max(right, markFrame.maxX)
            bottom = max(bottom, markFrame.maxY)
        }
        if let contextIndex {
            if contextBeside {
                let offer = ProposedViewSize(width: contextIdeal.width, height: nil)
                arrangement.place(contextIndex, at: CGPoint(x: contextX, y: (lineHeight - contextIdeal.height) / 2), offer: offer)
                right = max(right, contextX + contextIdeal.width)
            } else {
                let offer = ProposedViewSize(width: width ?? contextIdeal.width, height: nil)
                let size: CGSize = subviews[contextIndex].sizeThatFits(offer)
                arrangement.place(contextIndex, at: CGPoint(x: 0, y: bottom + lineGap), offer: offer)
                right = max(right, size.width)
                bottom += lineGap + size.height
            }
        }

        // The note: beside the mark when it fits before the line's end, else on a line of its own.
        if let noteIndex {
            let noteIdeal: CGSize = subviews[noteIndex].sizeThatFits(.unspecified)
            if noteIdeal.width > 0, noteIdeal.height > 0 {
                let besideX: CGFloat = markFrame.maxX + noteGap
                let fitsBeside: Bool = width.map { line in besideX + noteIdeal.width + noteTilt <= line } ?? true
                if markBeside, !contextBeside, fitsBeside {
                    let y: CGFloat = markFrame.midY - noteIdeal.height / 2 - noteLift
                    arrangement.place(noteIndex, at: CGPoint(x: besideX, y: y), offer: ProposedViewSize(noteIdeal))
                    right = max(right, besideX + noteIdeal.width)
                } else {
                    let line: CGFloat = width ?? noteIdeal.width
                    let underMark: Bool = markBeside && markFrame.minX + noteIdeal.width + noteTilt <= line
                    let x: CGFloat = underMark ? markFrame.minX : 0
                    let offer = ProposedViewSize(width: min(noteIdeal.width, max(line - x - noteTilt, 0)), height: nil)
                    let size: CGSize = subviews[noteIndex].sizeThatFits(offer)
                    // Under the mark of a line with no context, the note tucks up to the mark (the value is to its left);
                    // otherwise it follows the last line.
                    let y: CGFloat = underMark && contextIndex == nil ? markFrame.maxY + 2 : bottom + lineGap
                    arrangement.place(noteIndex, at: CGPoint(x: x, y: y), offer: offer)
                    right = max(right, x + size.width)
                    bottom = max(bottom, y + size.height)
                }
            }
        }
        let usedWidth: CGFloat = width.map { line in min(right, line) } ?? right
        arrangement.size = CGSize(width: usedWidth, height: bottom)
        return arrangement
    }
}

/// `ReadoutMeasureLayout` worked out for one width: what each piece is offered and where it goes (pieces not placed get no size).
private struct ReadoutMeasureArrangement {
    var offers: [ProposedViewSize]
    var origins: [CGPoint]
    var size: CGSize = .zero

    init(count: Int) {
        offers = Array(repeating: ProposedViewSize(width: 0, height: 0), count: count)
        origins = Array(repeating: .zero, count: count)
    }

    mutating func place(_ index: Int, at origin: CGPoint, offer: ProposedViewSize) {
        origins[index] = origin
        offers[index] = offer
    }
}

/// 数值：Reddit Mono 细 20 的数 + Mono 11 次要墨的单位（样稿 `.val` 与 `.val small`），可以几段连写（「4 h 10 m」）。
/// 数由调用方格式化好（千分位、四舍五入在纯函数里）；单位是目录里的键。
///
/// On one line whenever it fits (always below the accessibility sizes); offered less (a long value at the largest sizes on a
/// narrow layout, `ReadoutMeasureLayout`), the segments go one under the other and a segment's unit under its number, so a number
/// is never broken and nothing runs past the card (`RowOrColumnLayout`; until 9 November 2026 a `fixedSize` line ran past it).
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
        RowOrColumnLayout(rowSpacing: 5, columnSpacing: 0, rowAlignment: .firstTextBaseline) {
            ForEach(segments.indices, id: \.self) { index in
                segment(segments[index])
            }
        }
        .accessibilityElement(children: .combine)
        .accessibilityHidden(isPending)
    }

    private func segment(_ segment: Segment) -> some View {
        RowOrColumnLayout(rowSpacing: 2, columnSpacing: 0, rowAlignment: .firstTextBaseline) {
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
/// 预览：四条读数（坡度、天气、隐藏着的身体年龄带「Tap to show」、还没有的今天的路）；浅色与深色各一份。
private struct ReadoutEntryPreview: View {
    var body: some View {
        ScrollView {
            VStack(spacing: NotebookMetrics.pieceSpacing) {
                ReadoutEntry(
                    mark: .slope, label: Text(verbatim: "Slope"), stamp: Text(verbatim: "since Oct 3"),
                    title: Text(verbatim: "Gentle slope · Steady"), pieceSeed: 0, action: {}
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
