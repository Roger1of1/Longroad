import AppPresentation
import Insights
import SceneEngine
import SwiftUI
import VitalsCore

/// The Recovery page (the slope; D-UI-8, A9; product v3, "A metric's page"). Top to bottom: the plain name with its gloss; the
/// hero card (the state in words, the picture's word and where the number stands against the person's own usual, the 7-night
/// average with its confidence, the usual range drawn as a band with the bracket, "your usual" and today's dot, then the four
/// tiers with the ring on today's); "What it means today"; the last 28 nights (a chart a finger can read); the usual range and the
/// sleeping heart rate as rows; and "How it's figured" and the data source, folded. While there is no reading it says what it
/// waits for (never yesterday's number as today's), and the chart still draws the latest nights.
struct SlopeDetailPage: View {
    let readouts: HomeReadouts
    let model: HomeReadoutsModel
    let drawn: SceneSnapshot?
    /// Home's verdict line, the action for today, where the scene has one.
    let verdict: String?
    let close: NotebookCloseAction

    var body: some View {
        switch readouts.slope {
        case .reading(let readout):
            DetailSheetFrame(
                mark: .slope, label: Text(HomeLayout.Entry.slope.labelKey), stamp: sinceStamp, close: close,
                identifier: AccessibilityID.Detail.sheet
            ) {
                SlopeReadingBody(readout: readout, model: model, drawn: drawn, verdict: verdict)
                    .modifier(NotebookContainerIdentifier(identifier: AccessibilityID.Detail.page(HomeLayout.Entry.slope.rawValue)))
            }
        case .waiting(let wait):
            DetailSheetFrame(
                mark: .slope, label: Text(HomeLayout.Entry.slope.labelKey), stamp: Text("detail.stamp.onHold"), close: close,
                identifier: AccessibilityID.Detail.sheet
            ) {
                SlopeWaitingBody(wait: wait, model: model)
                    .modifier(NotebookContainerIdentifier(identifier: AccessibilityID.Detail.page(HomeLayout.Entry.slope.rawValue)))
            }
        }
    }

    /// 「Since Fri, Oct 3」。
    private var sinceStamp: Text? {
        readouts.slopeSince.map { date in
            Text("home.slope.since \(date, format: .dateTime.weekday(.abbreviated).month(.abbreviated).day())")
        }
    }
}

/// 有读数时的正文。
///
/// Drawn as a page of a field notebook (D-UI-14, mocks E and F): the pen ring on today's tier, a double pencil underline under
/// the value, the usual range as a short number line with a brace, the 28-night chart in pencil over a wash with a margin note
/// and an arrow to today's point, and under "How it's figured" a small drawing of the nights compared, a one-line conclusion in
/// plain words generated from the readout (`SlopeReadout.Conclusion`), and the paragraph. Three margin notes at most.
private struct SlopeReadingBody: View {
    let readout: SlopeReadout
    let model: HomeReadoutsModel
    let drawn: SceneSnapshot?
    let verdict: String?

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            DetailPageHeader(title: Text(HomeLayout.Entry.slope.labelKey), gloss: Text("detail.gloss.slope"))
            DetailHeroCard(state: Text(Self.stateKey(readout.tier)), sub: sub) {
                DetailFigure(value: hero, caption: caption, confidence: confidence, emphasis: .doubleUnderline)
                    .settles(at: "detail.slope.hero", value: readout.milliseconds.map { value in Int(value.rounded()) } ?? 0)
                if let figures = SlopeFigures(readout) {
                    HeroDrawing {
                        UsualRangeLine(figures: figures)
                    }
                }
                TierScale(current: readout.slope)
                    .padding(.top, 18)
            }
            .inkWritesOnce(at: "detail.slope.headline", data: MotionFingerprint.of(readout.slope, readout.confidenceMarks ?? 0))
            DetailMeansCard(sentence: Text(Self.meansKey(readout.tier)), action: action)
            if SlopeChartSection.hasNights(model) {
                DetailPiece(seed: SlopePieces.chart) {
                    SlopeChartSection(model: model, note: readout.bandWord.map(ReadoutText.bandNote))
                }
            }
            DetailPiece(seed: SlopePieces.facts) {
                DetailRows(rows: [DetailRowItem(usualRangeFact), DetailRowItem(sleepingHeartRateFact)])
            }
            DetailFoldedCard(sources: model.dataSources(for: .slope), showsDataByWhoop: model.showsDataByWhoop(for: .slope)) {
                SlopeHowSection(readout: readout)
            }
        }
    }

    // MARK: - Words

    /// The state in words (the hero's first line), by the status tier.
    private static func stateKey(_ tier: StatusTier) -> LocalizedStringKey {
        ReadoutText.recoveryWord(tier)
    }

    /// The picture's word for the slope ("Gentle slope").
    private static func pictureKey(_ slope: SlopeTier) -> LocalizedStringKey {
        switch slope {
        case .flat: "detail.slope.picture.flat"
        case .gentle: "detail.slope.picture.gentle"
        case .uphill: "detail.slope.picture.uphill"
        case .steep: "detail.slope.picture.steep"
        }
    }

    /// One sentence for the state, by the status tier.
    private static func meansKey(_ tier: StatusTier) -> LocalizedStringKey {
        switch tier {
        case .go: "detail.slope.means.go"
        case .steady: "detail.slope.means.steady"
        case .care: "detail.slope.means.care"
        case .recover: "detail.slope.means.recover"
        }
    }

    /// What to do today, by the tier (the page's "What it means today" action).
    private static func actionKey(_ tier: StatusTier) -> LocalizedStringKey {
        switch tier {
        case .go: "detail.slope.action.go"
        case .steady: "detail.slope.action.steady"
        case .care: "detail.slope.action.care"
        case .recover: "detail.slope.action.recover"
        }
    }

    /// "Gentle slope. Inside your own usual range." (the picture's word, then where the average stands against the band).
    private var sub: Text {
        let picture: Text = Text(Self.pictureKey(readout.slope))
        switch readout.bandWord {
        case .within?: return Text("detail.slope.sub.within \(picture)")
        case .above?: return Text("detail.slope.sub.above \(picture)")
        case .below?: return Text("detail.slope.sub.below \(picture)")
        case nil: return picture
        }
    }

    /// The tier's own line for today (outside review A-11, 20 November 2026): Home's verdict line, which this page showed before,
    /// is the day's whole answer and Day so far's page shows it too, so the two pages said the same thing under "What it means
    /// today". Recovery's page says what recovery means for the day.
    private var action: Text {
        Text(Self.actionKey(readout.tier))
    }

    private var hero: HeroValue? {
        readout.milliseconds.map { value in
            HeroValue(settling: Int(value.rounded()), unit: Text("home.unit.ms"))
        }
    }

    /// 「Heart rate variability, 7-night average」（只有 SDNN 的表写 SDNN）。
    private var caption: Text {
        readout.isSDNN
            ? Text("detail.slope.caption.sdnn \(ReadoutConstants.rollingNights)")
            : Text("detail.slope.caption \(ReadoutConstants.rollingNights)")
    }

    private var confidence: ConfidenceMarks? {
        readout.confidenceMarks.map { marks in
            ConfidenceMarks(marks: marks, words: Text(ReadoutText.confidenceWords(marks: marks)))
        }
    }

    private var usualRangeFact: DetailFact {
        let range: ClosedRange<Int>? = readout.usualRange.map { Int($0.lowerBound.rounded())...Int($0.upperBound.rounded()) }
        return DetailFact(
            label: Text("detail.slope.fact.usual"),
            value: range.map(ReadoutText.range),
            unit: range == nil ? nil : Text("home.unit.ms"),
            note: readout.bandWord.map { Text(ReadoutText.bandWord($0)) }
        )
    }

    private var sleepingHeartRateFact: DetailFact {
        let rate: Double? = model.sleepingHeartRate(drawn: drawn)
        return DetailFact(
            label: Text("detail.slope.fact.sleepingHR"),
            value: rate.map { Text(Int($0.rounded()), format: .number) },
            unit: rate == nil ? nil : Text("detail.unit.bpm"),
            note: Text(rate == nil ? notInYet : lastNight)
        )
    }

    private var notInYet: LocalizedStringKey { "detail.notInYet" }
    private var lastNight: LocalizedStringKey { "detail.lastNight" }
}

/// 还没有读数时的正文：等什么、图、为什么要等（只戴 Apple Watch、等昨晚的数据时）、数据来源。The hero card carries what it waits for
/// as its state and the lead as its sub line; no number, no drawing.
private struct SlopeWaitingBody: View {
    let wait: SlopeReadout.Wait
    let model: HomeReadoutsModel

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            DetailPageHeader(title: Text(HomeLayout.Entry.slope.labelKey), gloss: Text("detail.gloss.slope"))
            DetailHeroCard(state: Text(ReadoutText.slopeWaitTitle(wait)), sub: Text(lead)) {
                if case .notAssessed(let reason) = wait {
                    Text(ReadoutText.hazeReason(reason))
                        .notebookText(.sectionCaption)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
            if SlopeChartSection.hasNights(model) || showsWhyItWaits {
                DetailPiece(seed: SlopePieces.chart, startsWithSection: !SlopeChartSection.hasNights(model)) {
                    SlopeChartSection(model: model, note: nil)
                    if showsWhyItWaits {
                        if SlopeChartSection.hasNights(model) {
                            DetailPartRule()
                        }
                        DetailSection(Text("detail.slope.why")) {
                            DetailParagraph(Text("detail.slope.why.body"))
                        }
                    }
                }
            }
            DetailSourceCard(sources: model.dataSources(for: .slope), showsDataByWhoop: model.showsDataByWhoop(for: .slope))
        }
    }

    /// 「Why it waits」只讲只戴 Apple Watch 时那种等——醒来后手表才把昨晚的睡眠交给健康 app（样稿 night-and-home-states 的
    /// `slopeWaitSheet`）。WHOOP 的夜（等打分）与其余不评估的原因不是这回事，只留各自的引导句（D-UI-10 第 9 条，照实写）。
    private var showsWhyItWaits: Bool {
        guard case .lastNight = wait else { return false }
        return model.nightSource == .appleWatch
    }

    private var lead: LocalizedStringKey {
        switch wait {
        case .firstData: "detail.slope.wait.lead.firstData"
        case .lastNight: "detail.slope.wait.lead.lastNight"
        case .notAssessed: "detail.slope.wait.lead.notAssessed"
        }
    }
}

/// The slope page's cards (D-UI-15 v3): one seed per place.
private enum SlopePieces {
    static let headline: Int = 3
    static let facts: Int = 6
    static let chart: Int = 8
}

/// 「Last 28 nights」一节：图与图例；序列还没读到时不画这一节。Since product v3 the caption has a range choice at its end (7, 28 or
/// 90 nights; 28 opens, as before). The nights come from the 28-night series the page read when it opened, or, for 90, from the
/// longer series read the first time 90 is chosen (`HomeReadoutsModel.loadLongHRVSeries`); until it arrives the 28 nights stay on
/// the chart and the stamp says "Reading 90 nights…". The series has a point for every day, empty ones included; the stamp counts
/// only nights with a value ("12 of 90 nights"), and the chart starts at the first night with data (outside review A-4).
private struct SlopeChartSection: View {
    let model: HomeReadoutsModel
    let note: LocalizedStringKey?

    @State private var range: ChartRange = ChartRange.standard
    @Environment(\.calendar) private var calendar

    /// The nights the chart draws for a range: the last of those the model has for it, from the first with data
    /// (`ChartRange.drawn(hasData:)`).
    static func nights(_ model: HomeReadoutsModel, range: ChartRange = ChartRange.standard) -> [SlopeReadout.ChartNight] {
        let all: [SlopeReadout.ChartNight] = model.hrvSeries(nights: range.nights).map(SlopeReadout.chart) ?? []
        let hasData: [Bool] = all.map { night in night.milliseconds != nil || night.rolling7 != nil }
        return Array(all[range.drawn(hasData: hasData)])
    }

    /// Whether the section is drawn: the page's own 28 nights hold data. A range with none keeps the section and its choice.
    static func hasNights(_ model: HomeReadoutsModel) -> Bool {
        !nights(model).isEmpty
    }

    var body: some View {
        if Self.hasNights(model) {
            let nights: [SlopeReadout.ChartNight] = Self.nights(model, range: range)
            VStack(alignment: .leading, spacing: 10) {
                // The caption, and at its end the range choice; under a large text size the choice goes under the caption.
                LabelStampLayout(alignment: .center, gap: 16, placement: .lineEnd) {
                    Text("detail.slope.chart.title \(range.nights)")
                        .notebookText(.sectionCaption)
                        .fixedSize(horizontal: false, vertical: true)
                        .accessibilityAddTraits(.isHeader)
                    SlopeRangeChoice(range: $range)
                }
                stamp(nights)
                    .notebookText(.stamp)
                    .fixedSize(horizontal: false, vertical: true)
                if !nights.isEmpty {
                    NightsChart(nights: nights, note: note)
                    ChartLegend(items: [
                        ChartLegend.Item(swatch: .wash, label: Text("detail.legend.usualRange")),
                        ChartLegend.Item(swatch: .line, label: Text("detail.legend.average \(ReadoutConstants.rollingNights)")),
                        ChartLegend.Item(swatch: .dot, label: Text("detail.legend.eachNight")),
                    ])
                }
            }
            .choiceFeedback(range)
            .task(id: range) {
                if range.needsLongerSeries(loaded: HomeReadoutsModel.hrvChartNights) {
                    await model.loadLongHRVSeries()
                }
            }
        }
    }

    /// 「Sep 12 – Oct 9」; "12 of 90 nights" when fewer nights have a value than the range asks for; "Reading 90 nights…" while
    /// the longer series is on its way; and when it could not be read, how many nights the chart shows instead.
    private func stamp(_ nights: [SlopeReadout.ChartNight]) -> Text {
        let valued: Int = nights.filter { night in night.milliseconds != nil }.count
        switch range.stamp(valued: valued, longSeries: model.longHRVSeriesState(for: range)) {
        case .reading:
            return Text("detail.slope.chart.reading \(range.nights)")
        case .unavailable(let shown):
            return Text("detail.slope.chart.unavailable \(range.nights) \(shown)")
        case .partial(let valued):
            return Text("detail.slope.chart.partial \(valued) \(range.nights)")
        case .span:
            guard let first = nights.first?.day.startDate(in: calendar), let last = nights.last?.day.startDate(in: calendar) else {
                return Text(verbatim: "")
            }
            return Text("detail.span \(ReadoutText.shortDay(first)) \(ReadoutText.shortDay(last))")
        }
    }
}

/// The range choice (the mock's "7 / 28 / 90"): three small choices, the chosen one outlined in pen. Each is a button with a
/// target of at least 44 pt; VoiceOver hears a group of choices, each named as the caption ("Last 7 nights") and the chosen one
/// selected.
private struct SlopeRangeChoice: View {
    @Binding var range: ChartRange

    var body: some View {
        HStack(spacing: 0) {
            ForEach(ChartRange.allCases, id: \.self) { option in
                choice(option)
            }
        }
        .accessibilityElement(children: .contain)
        .accessibilityLabel(Text("detail.slope.range.group"))
        .accessibilityIdentifier(AccessibilityID.Detail.slopeRangeGroup)
    }

    private func choice(_ option: ChartRange) -> some View {
        let isChosen: Bool = option == range
        return Button {
            range = option
        } label: {
            Text(option.nights, format: .number)
                .notebookText(.link, color: isChosen ? NotebookColor.pen : NotebookColor.ink2)
                .padding(.horizontal, 10)
                .padding(.vertical, 4)
                .overlay {
                    if isChosen {
                        RoundedRectangle(cornerRadius: 6)
                            .stroke(NotebookColor.pen.color, lineWidth: 1)
                    }
                }
                .frame(minWidth: NotebookMetrics.minimumHitTarget, minHeight: NotebookMetrics.minimumHitTarget)
                .contentShape(.rect)
        }
        .buttonStyle(.plain)
        .accessibilityLabel(Text("detail.slope.chart.title \(option.nights)"))
        .accessibilityAddTraits(isChosen ? .isSelected : [])
        .accessibilityIdentifier(AccessibilityID.Detail.slopeRange(option.nights))
    }
}

/// The slope's numbers as the page prints them: the 7-night average and the usual range in whole milliseconds, with the exact
/// values for placing marks. Nil without a finite value or range (the page then keeps the plain facts).
private struct SlopeFigures {
    let value: Double
    let range: ClosedRange<Double>

    init?(_ readout: SlopeReadout) {
        guard let value = readout.milliseconds, let range = readout.usualRange, value.isFinite, range.lowerBound.isFinite,
              range.upperBound.isFinite else { return nil }
        self.value = value
        self.range = range
    }

    var printedValue: Int { Int(value.rounded()) }
    var printedRange: ClosedRange<Int> { Int(range.lowerBound.rounded())...Int(range.upperBound.rounded()) }

    /// The value and the range as the conclusion sentence prints them: whole numbers, as everywhere on the page, unless
    /// rounding would put the value on an edge it is outside of ("55 is above your usual 41–55", for 55.3 against 41.2–55.1).
    /// Then one decimal, or two if one still ties, so the sentence stays true as printed.
    func sentenceFigures(bandWord: SlopeReadout.BandWord?) -> (value: Text, range: Text) {
        let digits: Int = [0, 1, 2].first { digits in !ties(bandWord: bandWord, digits: digits) } ?? 2
        guard digits > 0 else { return (Text(verbatim: "\(printedValue)"), ReadoutText.range(printedRange)) }
        let style = FloatingPointFormatStyle<Double>.number.precision(.fractionLength(digits))
        let lower: String = range.lowerBound.formatted(style)
        let upper: String = range.upperBound.formatted(style)
        return (Text(verbatim: value.formatted(style)), Text(verbatim: "\(lower)\u{2013}\(upper)"))
    }

    /// Whether, rounded to `digits`, the value no longer shows the side of the range `bandWord` puts it on.
    private func ties(bandWord: SlopeReadout.BandWord?, digits: Int) -> Bool {
        let scale: Double = pow(10, Double(digits))
        let shown: Double = (value * scale).rounded()
        switch bandWord {
        case .above?: return shown <= (range.upperBound * scale).rounded()
        case .below?: return shown >= (range.lowerBound * scale).rounded()
        case .within?, nil: return false
        }
    }
}

/// The usual range as a short number line (mock E): a pencil axis with ticks, the range as a light wash under a brace, today's
/// 7-night average as a pen dot, and the range's ends and the average printed under it. The margin note "Your usual" sits over
/// the brace's tip, in the layout's flow. Marks are placed on the exact values, numbers printed rounded; the average's number is
/// left out when it would run into an end's (the hero above prints it).
private struct UsualRangeLine: View {
    let figures: SlopeFigures

    @ScaledMetric(relativeTo: .caption2) private var labelClearance: CGFloat = 24
    /// Room under the axis for the printed numbers; it grows with the text size so they stay inside the drawing.
    @ScaledMetric(relativeTo: .caption2) private var labelRoom: CGFloat = 16

    private static let insets = ChartInsets(leading: 12, trailing: 12, top: 0, bottom: 0)
    /// From the drawing's top (points): the brace's height, the axis and the numbers' top.
    private static let braceHeight: CGFloat = 12
    private static let axisY: CGFloat = 25
    private static let labelTop: CGFloat = 38

    /// The drawing's height.
    private var height: CGFloat { Self.labelTop + labelRoom }

    var body: some View {
        let scale = ChartScale.Linear(domain: domain, range: 0...1)
        let lower: Double = scale.position(of: figures.range.lowerBound)
        let upper: Double = scale.position(of: figures.range.upperBound)
        VStack(alignment: .leading, spacing: 0) {
            FractionAnchorLayout(fraction: (lower + upper) / 2, insets: Self.insets) {
                // In Chinese the note's words are the label's just above ("你的平常范围"): not drawn there.
                HandNote(text: Text("detail.slope.range.note"), tilt: -2, repeatsLabelInChinese: true)
            }
            drawing(scale: scale, lower: lower, upper: upper)
                .frame(height: height)
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text(
            "detail.slope.range.a11y \(figures.printedRange.lowerBound) \(figures.printedRange.upperBound) \(figures.printedValue)"
        ))
    }

    private var domain: ClosedRange<Double> {
        let values: [Double] = [figures.range.lowerBound, figures.range.upperBound, figures.value]
        return ChartScale.paddedDomain(values, padding: 0.25, minimumSpan: 10) ?? (figures.value - 5)...(figures.value + 5)
    }

    /// A height from the drawing's top as a proportion of the drawing.
    private func y(_ points: CGFloat) -> Double {
        Double(points / height)
    }

    private func drawing(scale: ChartScale.Linear, lower: Double, upper: Double) -> some View {
        let axis: Double = y(Self.axisY)
        let ticks: [Double] = ChartScale.ticks(in: domain, count: 5).map { scale.position(of: $0) }
        let tickStrokes: [[ChartPoint]] = ticks.map { x in
            [ChartPoint(x: x, y: y(Self.axisY - 4)), ChartPoint(x: x, y: y(Self.axisY + 4))]
        }
        let wash: (top: Double, bottom: Double) = (y(Self.axisY - 9), y(Self.axisY + 9))
        let valueX: Double = scale.position(of: figures.value)
        return GeometryReader { geometry in
            let rect = CGRect(origin: .zero, size: geometry.size)
            let left: CGPoint = Self.insets.point(ChartPoint(x: lower, y: 0), in: rect)
            let right: CGPoint = Self.insets.point(ChartPoint(x: upper, y: 0), in: rect)
            let plotWidth: CGFloat = Self.insets.plot(in: rect).width
            ZStack(alignment: .topLeading) {
                ChartBlock(x0: lower, x1: upper, y0: wash.top, y1: wash.bottom, insets: Self.insets)
                    .fill(NotebookColor.washBand.color)
                HandDrawnLine(points: [ChartPoint(x: -0.03, y: axis), ChartPoint(x: 1.03, y: axis)], insets: Self.insets, smooth: false,
                              seed: 42, amplitude: 0.5)
                    .stroke(NotebookColor.dashline.color, style: StrokeStyle(lineWidth: 1.2, lineCap: .round))
                HandDrawnStrokes(strokes: tickStrokes, insets: Self.insets, seed: 43)
                    .stroke(NotebookColor.dashline.color, style: StrokeStyle(lineWidth: 1, lineCap: .round))
                MarkImage(.brace, stretches: true)
                    .frame(width: max(right.x - left.x, 8), height: Self.braceHeight)
                    .foregroundStyle(NotebookColor.ink2.color)
                    .offset(x: left.x)
                ChartDots(points: [ChartPoint(x: valueX, y: axis)], radius: 4.5, insets: Self.insets)
                    .fill(NotebookColor.pen.color)
                ChartLabels(labels: rangeLabels(lower: lower, upper: upper), insets: Self.insets, style: .stamp)
                ChartLabels(labels: valueLabel(at: valueX, lower: lower, upper: upper, plotWidth: plotWidth), insets: Self.insets,
                            style: .stamp, color: NotebookColor.pen)
            }
        }
        .accessibilityHidden(true)
    }

    private func rangeLabels(lower: Double, upper: Double) -> [ChartLabel] {
        let top: Double = y(Self.labelTop)
        return [
            ChartLabel(text: Text(figures.printedRange.lowerBound, format: .number), at: ChartPoint(x: lower, y: top), anchor: .top),
            ChartLabel(text: Text(figures.printedRange.upperBound, format: .number), at: ChartPoint(x: upper, y: top), anchor: .top),
        ]
    }

    private func valueLabel(at x: Double, lower: Double, upper: Double, plotWidth: CGFloat) -> [ChartLabel] {
        let clearance: CGFloat = plotWidth > 0 ? labelClearance / plotWidth : 1
        guard abs(x - lower) >= Double(clearance), abs(x - upper) >= Double(clearance) else { return [] }
        return [ChartLabel(text: Text(figures.printedValue, format: .number), at: ChartPoint(x: x, y: y(Self.labelTop)), anchor: .top)]
    }
}

/// Places its one subview centred on `fraction` of the plot's width (between the insets), kept inside its own edges; as tall as
/// the subview, which is offered the whole width (a margin note over a mark in a drawing).
private struct FractionAnchorLayout: Layout {
    let fraction: Double
    let insets: ChartInsets

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        guard let subview = subviews.first else { return .zero }
        let width: CGFloat? = proposal.width.flatMap { value in value.isFinite ? value : nil }
        let size: CGSize = subview.sizeThatFits(ProposedViewSize(width: width, height: nil))
        return CGSize(width: width ?? size.width, height: size.height)
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        guard let subview = subviews.first else { return }
        let offer = ProposedViewSize(width: bounds.width, height: nil)
        let size: CGSize = subview.sizeThatFits(offer)
        let plotWidth: CGFloat = max(bounds.width - insets.leading - insets.trailing, 0)
        let center: CGFloat = bounds.minX + insets.leading + CGFloat(fraction) * plotWidth
        let x: CGFloat = max(min(center - size.width / 2, bounds.maxX - size.width), bounds.minX)
        subview.place(at: CGPoint(x: x, y: bounds.minY), anchor: .topLeading, proposal: offer)
    }
}

/// Several short hand-drawn strokes in one shape (the ticks of a drawing): each through its proportional points, each with its
/// own seed (`seed` + its index), so no two are alike.
private struct HandDrawnStrokes: Shape {
    let strokes: [[ChartPoint]]
    let insets: ChartInsets
    let seed: UInt64
    var amplitude: CGFloat = 0.3

    nonisolated func path(in rect: CGRect) -> Path {
        var path = Path()
        for (index, stroke) in strokes.enumerated() {
            let mapped: [CGPoint] = stroke.map { insets.point($0, in: rect) }
            let samples: [CGPoint] = HandDrawnStroke.samples(along: mapped, smooth: false)
            let wobbled: [CGPoint] = HandDrawnStroke.wobble(samples, seed: seed &+ UInt64(index), amplitude: amplitude)
            path.addPath(HandDrawnStroke.path(through: wobbled))
        }
        return path
    }
}

/// The content of "How it's figured" (mock E): a small drawing of the nights compared, the conclusion in plain words, then the paragraph.
private struct SlopeHowSection: View {
    let readout: SlopeReadout

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            NightsComparedDrawing(figures: SlopeFigures(readout))
            SlopeConclusionLine(readout: readout)
            DetailParagraph(Text("detail.slope.how \(ReadoutConstants.rollingNights) \(ReadoutConstants.usualWeeks)"))
        }
    }
}

/// The comparison as a small drawing (mock E). The engine compares the mean of the last 7 nights (`rows[t−6...t]`) with the
/// band from the 28 nights before last night (`rows[t−28..<t]`, `SWCBand`). So: those 28 nights as pencil ticks in brackets
/// ("Your past 4 weeks", with the usual range), last night as one more tick after the bracket, and below, joined by dotted
/// guides, the last 7 nights (the newest 6 of the weeks and last night) bracketed in pen, with their average. Words and numbers
/// sit in the layout's flow above and below the ticks. One element for VoiceOver: the drawing's label.
private struct NightsComparedDrawing: View {
    let figures: SlopeFigures?

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            LabelStampLayout(alignment: .firstTextBaseline, gap: 12, placement: .lineEnd) {
                Text("detail.slope.drawing.weeks \(ReadoutConstants.usualWeeks)")
                    .notebookText(.link, color: NotebookColor.ink)
                    .fixedSize(horizontal: false, vertical: true)
                if let figures {
                    Text("detail.slope.drawing.usual \(ReadoutText.range(figures.printedRange))")
                        .notebookText(.secondary)
                }
            }
            NightTicks(windowNights: ReadoutConstants.usualWeeks * 7, rollingNights: ReadoutConstants.rollingNights)
                .frame(height: NightTicks.height)
            LabelStampLayout(alignment: .top, gap: 12, placement: .lineEnd) {
                HandNote(text: Text("detail.slope.drawing.note"))
                VStack(alignment: .trailing, spacing: 0) {
                    Text("detail.slope.chart.title \(ReadoutConstants.rollingNights)")
                        .notebookText(.link)
                    if let figures {
                        Text("detail.slope.drawing.average \(figures.printedValue)")
                            .notebookText(.secondary)
                    }
                }
                .multilineTextAlignment(.trailing)
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text("detail.slope.drawing.a11y \(ReadoutConstants.rollingNights) \(ReadoutConstants.usualWeeks)"))
    }
}

/// The ticks of `NightsComparedDrawing`: `windowNights` pencil ticks in a pair of brackets, the newest of them in ink, last night
/// one tick further on, then dotted guides down to the last `rollingNights` ticks in pen brackets at the right. Each tick leans
/// and starts a little differently (`HandDrawnStroke.unit`), the same on every run.
private struct NightTicks: View {
    let windowNights: Int
    let rollingNights: Int

    static let height: CGFloat = 66
    /// Rows (points from the top): the weeks' ticks and the pen ticks.
    private static let upper: ClosedRange<CGFloat> = 6...22
    private static let lower: ClosedRange<CGFloat> = 44...60
    /// The bracket mark's width for a row's height (`bracket`, 8 × 26).
    private static let bracketWidth: CGFloat = 7

    var body: some View {
        GeometryReader { geometry in
            let layout = TickLayout(width: geometry.size.width, windowNights: windowNights, bracketWidth: Self.bracketWidth)
            let newest: Int = max(windowNights - (rollingNights - 1), 0)
            ZStack(alignment: .topLeading) {
                HandDrawnStrokes(strokes: ticks(layout, indices: 0..<newest, row: Self.upper), insets: .zero, seed: 300)
                    .stroke(NotebookColor.ink3.color, style: StrokeStyle(lineWidth: 1.4, lineCap: .round))
                HandDrawnStrokes(strokes: ticks(layout, indices: newest..<(windowNights + 1), row: Self.upper), insets: .zero, seed: 330)
                    .stroke(NotebookColor.ink.color, style: StrokeStyle(lineWidth: 1.5, lineCap: .round))
                guides(layout, from: newest)
                    .stroke(NotebookColor.ink3.color, style: StrokeStyle(lineWidth: 0.9, lineCap: .round, dash: [1.2, 2.6]))
                HandDrawnStrokes(strokes: ticks(layout, indices: newest..<(windowNights + 1), row: Self.lower), insets: .zero, seed: 360)
                    .stroke(NotebookColor.pen.color, style: StrokeStyle(lineWidth: 1.6, lineCap: .round))
                bracket(at: layout.x(0) - 5 - Self.bracketWidth, row: Self.upper, mirrored: false, color: NotebookColor.ink2)
                bracket(at: layout.x(windowNights - 1) + 4, row: Self.upper, mirrored: true, color: NotebookColor.ink2)
                bracket(at: layout.x(newest) - 5 - Self.bracketWidth, row: Self.lower, mirrored: false, color: NotebookColor.pen)
                bracket(at: layout.x(windowNights) + 4, row: Self.lower, mirrored: true, color: NotebookColor.pen)
            }
        }
        .accessibilityHidden(true)
    }

    /// Tick strokes for `indices` in one row, in points (the shape's insets are zero, so a point's proportions are of the frame).
    private func ticks(_ layout: TickLayout, indices: Range<Int>, row: ClosedRange<CGFloat>) -> [[ChartPoint]] {
        indices.map { index in
            let lean: Double = HandDrawnStroke.unit(seed: 5, index: index * 3) * 0.5
            let top: Double = Double(row.lowerBound) + HandDrawnStroke.unit(seed: 5, index: index * 3 + 1) * 1.1
            let bottom: Double = Double(row.upperBound) + HandDrawnStroke.unit(seed: 5, index: index * 3 + 2) * 0.9
            let x: Double = Double(layout.x(index))
            return [
                ChartPoint(x: (x + lean) / Double(layout.width), y: top / Double(Self.height)),
                ChartPoint(x: (x - lean + 0.4) / Double(layout.width), y: bottom / Double(Self.height)),
            ]
        }
    }

    /// Dotted guides from each of the newest ticks down to its pen tick.
    private func guides(_ layout: TickLayout, from newest: Int) -> Path {
        var path = Path()
        for index in newest...windowNights {
            let x: CGFloat = layout.x(index) + 0.2
            path.move(to: CGPoint(x: x, y: Self.upper.upperBound + 4))
            path.addLine(to: CGPoint(x: x, y: Self.lower.lowerBound - 3))
        }
        return path
    }

    private func bracket(at x: CGFloat, row: ClosedRange<CGFloat>, mirrored: Bool, color: NotebookColor) -> some View {
        MarkImage(.bracket, stretches: true)
            .frame(width: Self.bracketWidth, height: row.upperBound - row.lowerBound + 8)
            .scaleEffect(x: mirrored ? -1 : 1, y: 1)
            .foregroundStyle(color.color)
            .offset(x: x, y: row.lowerBound - 4)
    }
}

/// Where `NightTicks` puts each night across its width: the weeks' ticks evenly from just inside the left bracket, last night
/// (index `windowNights`) one step and a bracket's room further on, the right pen bracket ending at the edge.
private struct TickLayout {
    let width: CGFloat
    let first: CGFloat
    let step: CGFloat
    let windowNights: Int
    /// From the last weeks' tick to last night's: the weeks' closing bracket (4 + its width) and a gap.
    let lastNightOffset: CGFloat

    init(width: CGFloat, windowNights: Int, bracketWidth: CGFloat) {
        self.width = max(width, 1)
        self.windowNights = windowNights
        first = bracketWidth + 6
        lastNightOffset = 4 + bracketWidth + 6
        // Right of the last weeks' tick: its bracket and a gap, last night's tick, then the pen bracket (4 + its width).
        let tail: CGFloat = lastNightOffset + 4 + bracketWidth
        step = max((self.width - first - tail) / CGFloat(max(windowNights - 1, 1)), 1)
    }

    func x(_ index: Int) -> CGFloat {
        let weeks: CGFloat = first + CGFloat(min(index, windowNights - 1)) * step
        return index >= windowNights ? weeks + lastNightOffset : weeks
    }
}

/// The conclusion in one plain sentence (mock E), from `SlopeReadout.conclusion`: true of the engine's rules in every case the
/// readout can carry; nothing when the readout cannot support a sentence. A pen check in front when the slope did not move for
/// the average (inside the range, or within the margin at an edge).
private struct SlopeConclusionLine: View {
    let readout: SlopeReadout

    @ScaledMetric(relativeTo: .body) private var checkSize: CGFloat = 16

    var body: some View {
        if let conclusion = readout.conclusion,
           let sentence = Self.sentence(conclusion, figures: SlopeFigures(readout), bandWord: readout.bandWord) {
            let marked: Bool = Self.isSteady(conclusion)
            sentence
                .notebookText(.entrySentence)
                .fixedSize(horizontal: false, vertical: true)
                .padding(.leading, marked ? checkSize + 8 : 0)
                .overlay(alignment: Alignment(horizontal: .leading, vertical: .firstTextBaseline)) {
                    if marked {
                        MarkImage(.check)
                            .frame(width: checkSize, height: checkSize)
                            .offset(y: checkSize * 0.2)
                            .foregroundStyle(NotebookColor.pen.color)
                            .accessibilityHidden(true)
                    }
                }
        }
    }

    private static func isSteady(_ conclusion: SlopeReadout.Conclusion) -> Bool {
        switch conclusion {
        case .inside, .nearEdge: true
        case .outside, .sleepingHeartRate, .lowConfidence, .possiblyOff, .offThisWeek: false
        }
    }

    /// The sentence for a conclusion. The ones about the average need the printed value and range.
    private static func sentence(_ conclusion: SlopeReadout.Conclusion, figures: SlopeFigures?, bandWord: SlopeReadout.BandWord?) -> Text? {
        switch conclusion {
        case .sleepingHeartRate: return Text("detail.slope.conclusion.heartRate")
        case .lowConfidence: return Text("detail.slope.conclusion.lowConfidence")
        case .possiblyOff: return Text("detail.slope.conclusion.possiblyOff")
        case .offThisWeek: return Text("detail.slope.conclusion.offThisWeek")
        case .inside, .outside, .nearEdge: break
        }
        guard let figures else { return nil }
        let printed: (value: Text, range: Text) = figures.sentenceFigures(bandWord: bandWord)
        let value: Text = printed.value
        let range: Text = printed.range
        switch conclusion {
        case .inside(changedToday: false): return Text("detail.slope.conclusion.inside \(value) \(range)")
        case .inside(changedToday: true): return Text("detail.slope.conclusion.inside.changed \(value) \(range)")
        case .outside(.above, changedToday: false): return Text("detail.slope.conclusion.above \(value) \(range)")
        case .outside(.above, changedToday: true): return Text("detail.slope.conclusion.above.changed \(value) \(range)")
        case .outside(.below, changedToday: false): return Text("detail.slope.conclusion.below \(value) \(range)")
        case .outside(.below, changedToday: true): return Text("detail.slope.conclusion.below.changed \(value) \(range)")
        case .nearEdge(slope: .gentle): return Text("detail.slope.conclusion.edge.gentle \(value) \(range)")
        case .nearEdge(slope: .flat): return Text("detail.slope.conclusion.edge.flat \(value) \(range)")
        case .nearEdge(slope: .uphill): return Text("detail.slope.conclusion.edge.uphill \(value) \(range)")
        case .outside(.within, _), .nearEdge(slope: .steep), .sleepingHeartRate, .lowConfidence, .possiblyOff, .offThisWeek: return nil
        }
    }
}

/// 坡度四档（样稿 `.tiers`）：四个坡的小图、坡名与档名，今天那一档铅笔圈上（读屏在那一格读「Today」）。放不下时两行两列。
///
/// One set of four cells in `RowOrColumnLayout` (a row, or two columns of two) instead of a `ViewThatFits` that also held a
/// `Grid` copy of the cells: the slope page's "Hit area is too small" finding without an element (Mac close-outs of 22 and 23
/// October 2026, light and dark) is the only one on a page whose `ViewThatFits` holds hidden copies of elements that carry a
/// value ("Today"). The weather page, which shares the sheet frame, hero figure, facts, sections and data sources but has no
/// tier scale, confidence marks or nights chart and legend, passes (`testHomeDetailWeather`). A candidate, not a verified fix.
struct TierScale: View {
    let current: SlopeTier

    private static let tiers: [SlopeTier] = [.flat, .gentle, .uphill, .steep]

    var body: some View {
        RowOrColumnLayout(rowSpacing: 6, columnSpacing: 10, rowAlignment: .top, wrappedColumns: 2) {
            ForEach(Self.tiers, id: \.self) { tier in
                TierCell(tier: tier, isCurrent: tier == current)
            }
        }
        .accessibilityElement(children: .contain)
    }
}

/// 四档里的一格。
///
/// The current cell's value is "Today"; it carries no selected trait, as onboarding's `TourCell` (the cells cannot be tapped).
/// The trait went in the 22 October round as a candidate for the page's "Hit area is too small" finding without an element; the
/// finding stayed (23 October), and the weather page's audit narrowed it to the slope-only blocks (see `TierScale`).
///
/// The pen ring clears the cell's text (10 November 2026). The cell is about 64 × 72 pt and its words fill it, so the mock's
/// ring, 3 / 2 pt beyond the cell, drew its ink inside the cell and through the tier word's lower corners ("Steady", "稳着来":
/// `detail-slope_*` of the 9 November Mac round). The cell takes the tall ring `ringOutset` beyond itself on every side: the
/// ink is then about 76 × 82 pt, 5 pt outside the cell, and its inner edge passes the widest word's corners with room to
/// spare, 7 pt under the title and 13 pt above the value. The outset grows with the text, as the cell does.
private struct TierCell: View {
    let tier: SlopeTier
    let isCurrent: Bool

    @ScaledMetric(relativeTo: .footnote) private var glyphWidth: CGFloat = 40
    @ScaledMetric(relativeTo: .footnote) private var ringOutset: CGFloat = 8

    var body: some View {
        TierColumn {
            MarkImage(.tier(tier))
                .frame(width: glyphWidth, height: glyphWidth * 0.6)
                .foregroundStyle(isCurrent ? NotebookColor.ink.color : NotebookColor.ink3.color)
            Text(ReadoutText.tierSlopeWord(tier))
                .notebookText(.sectionCaption, color: isCurrent ? NotebookColor.ink : NotebookColor.ink2)
                .fixedSize(horizontal: false, vertical: true)
                .frame(maxWidth: .infinity)
            Text(ReadoutText.tierWord(tier))
                .notebookText(.fine)
                .fixedSize(horizontal: false, vertical: true)
                .frame(maxWidth: .infinity)
        }
        .multilineTextAlignment(.center)
        .fixedSize(horizontal: false, vertical: true)
        .padding(.horizontal, 6 - TierColumn.slack / 2)
        .padding(.vertical, 6)
        .frame(minWidth: 64)
        .pencilCircled(isCurrent, tall: true, outset: CGSize(width: ringOutset, height: ringOutset))
        .accessibilityElement(children: .combine)
        .accessibilityValue(isCurrent ? Text("home.today.label.today") : Text(verbatim: ""))
    }
}

/// The column inside a tier cell: the glyph, the slope word and the tier word, centred and 2 pt apart, as the
/// `VStack(spacing: 2)` it replaces. It is `slack` wider than its widest piece, and the cell's side padding is `slack / 2`
/// smaller, so the cell keeps its size and the words their places. Each word has a flexible frame and is placed at the column's
/// whole width, so every word's own frame spans the column, centred on it. The audit's pseudo-language pass had flagged "Uphill
/// Uphill" and "Steep Steep" (Mac close-out of 22 October 2026); with this column they passed (23 October). The audit lab
/// found that a text's own flexible frame makes no difference to the check, so what counts here is probably that the column
/// never offers a word less than it measured it at; the frames stay because the words pass with them.
///
/// The words' flexible frames would take any width they are offered, so the column measures each piece by its ideal width,
/// at most the offer less `slack` (a longer word wraps), and never less than the piece can get (the glyph's fixed width); the
/// heights it reports are measured at the width it reports, which is the width the pieces are placed at.
private struct TierColumn: Layout {
    /// Extra width the column keeps beside its widest piece.
    static let slack: CGFloat = 4
    /// Space between the pieces.
    private static let spacing: CGFloat = 2

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        let width: CGFloat = columnWidth(proposal, subviews: subviews)
        let offer = ProposedViewSize(width: width, height: nil)
        var height: CGFloat = 0
        for subview in subviews {
            let size: CGSize = subview.sizeThatFits(offer)
            height += size.height
        }
        height += Self.spacing * CGFloat(max(subviews.count - 1, 0))
        return CGSize(width: width, height: height)
    }

    /// The widest piece plus `slack`: each piece counts with its ideal width, at most the offer less `slack`, at least its
    /// narrowest width.
    private func columnWidth(_ proposal: ProposedViewSize, subviews: Subviews) -> CGFloat {
        let limit: CGFloat? = proposal.width.flatMap { width in width.isFinite ? max(width - Self.slack, 0) : nil }
        var widest: CGFloat = 0
        for subview in subviews {
            let ideal: CGFloat = subview.sizeThatFits(.unspecified).width
            let narrowest: CGFloat = subview.sizeThatFits(ProposedViewSize(width: 0, height: nil)).width
            let limited: CGFloat = limit.map { value in min(ideal, value) } ?? ideal
            widest = max(widest, max(limited, narrowest))
        }
        return widest + Self.slack
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        let offer = ProposedViewSize(width: bounds.width, height: nil)
        var y: CGFloat = bounds.minY
        for subview in subviews {
            let size: CGSize = subview.sizeThatFits(offer)
            subview.place(at: CGPoint(x: bounds.midX, y: y), anchor: .top, proposal: offer)
            y += size.height + Self.spacing
        }
    }
}
