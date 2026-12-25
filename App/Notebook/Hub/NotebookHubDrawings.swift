import AppPresentation
import SceneEngine
import SceneRendering
import SwiftUI

// The drawings on the Notebook hub's cards (Today tab): the day's sky, the road so far with its dashed projection, the usual
// range under the recovery, and the last seven days' heads. Each draws what its readout gives and nothing else; all are hidden
// from VoiceOver (the card's own label says the fact), take the card's width, and scale their heights with the text size.
// Shapes read only their own `let`s and their `path(in:)` is nonisolated, as the micro marks' (`MicroMarks.swift`).

// MARK: - The sky

/// The rest of the day's weather as one bar: a block per stretch of clear, cloudy or rain, a pen-ink tick and "now" at its
/// start, and the times at both ends. A stretch's word is written in its block only when the whole word fits there, `wordInset`
/// from either end, at the current text size and in the language shown: each word is measured unseen (`measurers`) and drawn at
/// its own width, never cut short. With a one-line limit in the block's width (the first version) the audit's pseudo-language
/// pass flagged "Clear Clear", "Cloudy Cloudy" and "Rain Rain" as text that may be clipped: three findings without an element,
/// the strip being hidden from VoiceOver (Mac round on 477ff45c, 17 November 2026).
struct NotebookHubSkyStrip: View {
    let segments: [StripSegment]
    let start: Date
    let end: Date

    @ScaledMetric(relativeTo: .caption) private var barHeight: CGFloat = 26
    /// Each weather's word as drawn now (`measurers`).
    @State private var wordSizes: [Weather: CGSize] = [:]

    /// The paper kept between a word and either end of its block.
    private static let wordInset: CGFloat = 8

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            Text("home.notebook.when.now")
                .notebookText(.stamp)
                .textCase(.lowercase)
            ZStack(alignment: .topLeading) {
                GeometryReader { proxy in
                    bar(width: proxy.size.width)
                }
                .frame(height: barHeight)
                Rectangle()
                    .fill(NotebookColor.ink.color)
                    .frame(width: 1.5, height: barHeight + 6)
                    .offset(y: -6)
            }
            .frame(height: barHeight)
            times
        }
        .background(alignment: .topLeading) { measurers }
        .accessibilityHidden(true)
    }

    /// The times at both ends: under the bar's ends while both fit on one line, else the end's under the start's, at the right,
    /// each time whole (30 November 2026). In an `HStack` with a `Spacer` the start was squeezed when both did not fit and broke
    /// inside itself: "10:30 A" over "M", "上午" over "10:30" at AX5 on a 440-pt Pro Max (the 8b45bab5 Mac round's pictures).
    private var times: some View {
        RowOrColumnLayout(rowSpacing: 16, columnSpacing: 2, rowAlignment: .firstTextBaseline, distribution: .spread) {
            ReadoutText.time(start)
                .notebookText(.stamp)
            ReadoutText.time(end)
                .notebookText(.stamp)
                .frame(maxWidth: .infinity, alignment: .trailing)
        }
    }

    /// A weather's word in a block, at its own size, in the ink (not the margin label's ink-2), as on the detail page's strip.
    /// On the washes ink-2 is too faint: 2.7:1 on rain by day and night, 4.1:1 on clear and cloudy at night; the ink keeps
    /// 5.0 / 4.7:1 on rain and more on the others (`tokens.json`, `wash-rain`). The audit flagged "Rain", "Clear" and "Cloudy"
    /// in the Mac round on 9b78f651 (24 November 2026).
    private func word(_ weather: Weather) -> some View {
        Text(ReadoutText.weatherWord(weather))
            .notebookText(.marginLabel, color: .ink)
            .fixedSize()
    }

    /// Every weather's word, drawn unseen for its size.
    private var measurers: some View {
        ZStack(alignment: .topLeading) {
            ForEach(Weather.allCases, id: \.self) { weather in
                word(weather)
                    .onGeometryChange(for: CGSize.self) { proxy in
                        proxy.size
                    } action: { newSize in
                        if wordSizes[weather] != newSize { wordSizes[weather] = newSize }
                    }
            }
        }
        .hidden()
        .allowsHitTesting(false)
    }

    /// Whether `weather`'s word, as measured, fits a block `blockWidth` wide with `wordInset` at either end and the bar's height.
    private func wordFits(_ weather: Weather, in blockWidth: CGFloat) -> Bool {
        guard let size = wordSizes[weather] else { return false }
        return size.width + 2 * Self.wordInset <= blockWidth && size.height <= barHeight
    }

    private func bar(width: CGFloat) -> some View {
        ZStack(alignment: .topLeading) {
            ForEach(segments.indices, id: \.self) { index in
                block(segments[index], width: width)
            }
        }
        .frame(width: width, height: barHeight, alignment: .topLeading)
        .clipShape(RoundedRectangle(cornerRadius: 6))
    }

    private func block(_ segment: StripSegment, width: CGFloat) -> some View {
        let blockWidth: CGFloat = CGFloat(segment.upper - segment.lower) * width
        let showsWord: Bool = wordFits(segment.weather, in: blockWidth)
        return ZStack(alignment: .leading) {
            Rectangle()
                .fill(WeatherWash.color(segment.weather))
            if showsWord {
                word(segment.weather)
                    .padding(.leading, Self.wordInset)
            }
        }
        .frame(width: blockWidth, height: barHeight)
        .offset(x: CGFloat(segment.lower) * width)
    }
}

// MARK: - The road

/// A polyline through points given as proportions of the frame (x from the left, y from the top).
private struct HubPolyline: Shape {
    let points: [CGPoint]

    nonisolated func path(in rect: CGRect) -> Path {
        var path = Path()
        for index in points.indices {
            let point = CGPoint(x: rect.minX + points[index].x * rect.width, y: rect.minY + points[index].y * rect.height)
            if index == 0 {
                path.move(to: point)
            } else {
                path.addLine(to: point)
            }
        }
        return path
    }
}

/// A dot at a proportional point of the frame.
private struct HubDot: Shape {
    let point: CGPoint
    let radius: CGFloat

    nonisolated func path(in rect: CGRect) -> Path {
        let center = CGPoint(x: rect.minX + point.x * rect.width, y: rect.minY + point.y * rect.height)
        return Path(ellipseIn: CGRect(x: center.x - radius, y: center.y - radius, width: radius * 2, height: radius * 2))
    }
}

/// Today's steps as a small line: the steps so far in ink, a pen dot where the day stands ("now"), and, when the day's pace
/// gives one, the dashed line to where it leads by bedtime, ending in a hollow dot and "~9,100". Without the day's detail the
/// readout's own position is drawn as the road's micro mark.
///
/// The value at the dashed line's end always lies inside the card (U-8, 20 November 2026: in Chinese "约 9,100" ran past the
/// card's edge, because the room beside the line was a guess). `ProjectedValueLayout` measures it and gives the plot what the
/// value and a 10-pt gap leave, the value centred on the end's height; when that would leave the line less than half the card
/// (the accessibility sizes in Chinese), the value goes on a line of its own over the end instead (`ProjectionLabelFit`).
struct NotebookHubRoadLine: View {
    let actual: [StepsCurve.Point]
    let projection: [StepsCurve.Point]?
    let stepCap: Double

    @ScaledMetric(relativeTo: .caption) private var height: CGFloat = 64

    /// The paper between the dashed line's end and its value.
    private static let valueGap: CGFloat = 10
    /// The room the end's ring takes past the plot when the value is over it (the ring's radius and half its stroke).
    private static let endAllowance: CGFloat = 6
    /// The room right of a line with no projection (the "now" dot's ring).
    private static let plainRoom: CGFloat = 12
    /// The plot's lines sit this far inside its frame at the top and bottom, and the "now" stamp takes the rest of
    /// `stampRoom` under it.
    private static let plotPadding: CGFloat = 5
    /// The room under the plot for the "now" stamp, scaled as the stamp's own text style is (`.stamp`, caption 2). It was a
    /// fixed 22 pt, which at the accessibility sizes left the stamp hanging under the card's foot (Mac round on 70b990f1,
    /// 24 November 2026).
    @ScaledMetric(relativeTo: .caption2) private var stampRoom: CGFloat = 22

    var body: some View {
        if let first = actual.first, let last = actual.last {
            drawing(geometry(start: first.at, now: last))
                .accessibilityHidden(true)
        }
    }

    /// The points of the drawing as proportions of the plot (x from the left, y from the top).
    private struct RoadPoints {
        let actual: [CGPoint]
        let projected: [CGPoint]
        let now: CGPoint
        let end: CGPoint?
    }

    private func geometry(start: Date, now: StepsCurve.Point) -> RoadPoints {
        let end: Date = max(projection?.last?.at ?? now.at, start.addingTimeInterval(3_600))
        let xScale = ChartScale.Linear(domain: start.timeIntervalSinceReferenceDate...end.timeIntervalSinceReferenceDate, range: 0...1)
        let top: Double = max(stepCap, projection?.last?.steps ?? 0, now.steps) * 1.05
        let yScale = ChartScale.Linear(domain: 0...top, range: 0...1, flipped: true)
        let map: (StepsCurve.Point) -> CGPoint = { point in
            CGPoint(x: xScale.position(of: point.at.timeIntervalSinceReferenceDate), y: yScale.position(of: point.steps))
        }
        let actualPoints: [CGPoint] = actual.map(map)
        let projected: [CGPoint] = (projection ?? []).map(map)
        return RoadPoints(actual: actualPoints, projected: projected, now: actualPoints.last ?? .zero, end: projected.last)
    }

    @ViewBuilder
    private func drawing(_ points: RoadPoints) -> some View {
        if let end = points.end, let steps = projection?.last?.steps {
            ProjectedValueLayout(
                gap: Self.valueGap, endAllowance: Self.endAllowance, plotHeight: height,
                valueCentreY: Self.plotPadding + end.y * max(0, height - stampRoom)
            ) {
                plot(points)
                value(StepsCurve.estimate(steps))
                value(ProjectionLabelFit.referenceSteps)
                    .hidden()
            }
        } else {
            plot(points)
                .padding(.trailing, Self.plainRoom)
                .frame(height: height)
        }
    }

    /// "~9,100" in the value face, pen blue, at its own width.
    private func value(_ steps: Int) -> some View {
        Text("detail.road.about \(Text(steps, format: .number))")
            .notebookText(.factValue, color: NotebookColor.pen)
            .fixedSize()
    }

    /// The lines and dots in the width it is given: the dashed line's end at its trailing edge.
    private func plot(_ points: RoadPoints) -> some View {
        let stampRoom: CGFloat = self.stampRoom
        return GeometryReader { proxy in
            let plotWidth: CGFloat = proxy.size.width
            let plotHeight: CGFloat = max(0, proxy.size.height - stampRoom)
            let nowX: CGFloat = points.now.x * plotWidth
            ZStack(alignment: .topLeading) {
                ZStack {
                    HubPolyline(points: points.projected)
                        .stroke(NotebookColor.pen.color, style: StrokeStyle(lineWidth: 1.5, dash: [3, 3]))
                    HubPolyline(points: points.actual)
                        .stroke(NotebookColor.ink.color, style: StrokeStyle(lineWidth: 1.8, lineCap: .round, lineJoin: .round))
                    HubDot(point: points.now, radius: 4.5)
                        .fill(NotebookColor.pen.color)
                    HubDot(point: points.now, radius: 4.5)
                        .stroke(NotebookColor.piece.color, lineWidth: 1.5)
                    if let end = points.end {
                        HubDot(point: end, radius: 3.5)
                            .fill(NotebookColor.piece.color)
                        HubDot(point: end, radius: 3.5)
                            .stroke(NotebookColor.pen.color, lineWidth: 1.5)
                    }
                }
                .frame(width: plotWidth, height: plotHeight)
                .padding(.vertical, Self.plotPadding)
                Text("home.notebook.when.now")
                    .notebookText(.stamp)
                    .textCase(.lowercase)
                    .fixedSize()
                    // Centred under the "now" dot and kept inside the plot, by its leading edge. The stamp's guide was its
                    // centre (`width / 2`), which put half of it left of the plot's origin: the ZStack grew leftwards by
                    // as much and drew the whole plot that far right, about 14 pt at the default size and about 35 pt at the
                    // largest sizes, where the dashed end ran past the card (Mac round on 70b990f1, 24 November 2026).
                    .alignmentGuide(.leading) { dimensions in
                        let leading: CGFloat = min(max(nowX - dimensions.width / 2, 0), max(0, plotWidth - dimensions.width))
                        return -leading
                    }
                    .offset(y: plotHeight + 8)
            }
        }
    }
}

/// The road line and the value at its dashed end (`NotebookHubRoadLine`): three subviews, the plot, the value, and a five-digit
/// reference value drawn hidden (so the plot keeps its width when the projection gains a digit). Each value is measured at its
/// ideal size; `ProjectionLabelFit` says whether it goes beside the end (the plot `plotHeight` tall, the value `gap` after it,
/// its centre at `valueCentreY` from the plot's top, the frame grown by whatever the value reaches past the plot's top or bottom)
/// or on a line of its own over the end (its trailing edge at the frame's, `endAllowance` past the plot's end). Nothing here is
/// clipped: the value is never offered less than its ideal width.
private struct ProjectedValueLayout: Layout {
    let gap: CGFloat
    let endAllowance: CGFloat
    let plotHeight: CGFloat
    let valueCentreY: CGFloat

    /// The space between the value's own line and the plot under it.
    private static let lineGap: CGFloat = 2

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        let pieces: ProjectedValuePieces = measure(subviews)
        let width: CGFloat = proposal.width.flatMap { value in value.isFinite ? value : nil }
            ?? (pieces.room + gap + pieces.room)
        let fit: ProjectionLabelFit.Fit = fit(width: width, pieces: pieces)
        switch fit.placement {
        case .beside:
            let overhang: (top: CGFloat, bottom: CGFloat) = besideOverhang(pieces)
            return CGSize(width: width, height: overhang.top + plotHeight + overhang.bottom)
        case .above:
            return CGSize(width: width, height: pieces.value.height + Self.lineGap + plotHeight)
        }
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        guard subviews.count >= 2 else { return }
        let pieces: ProjectedValuePieces = measure(subviews)
        let fit: ProjectionLabelFit.Fit = fit(width: bounds.width, pieces: pieces)
        let plotWidth = CGFloat(fit.plotWidth)
        let leading = CGFloat(fit.labelLeading(width: Double(pieces.value.width), frameWidth: Double(bounds.width), gap: Double(gap)))
        let plotTop: CGFloat
        let valueTop: CGFloat
        switch fit.placement {
        case .beside:
            plotTop = bounds.minY + besideOverhang(pieces).top
            valueTop = plotTop + valueCentreY - pieces.value.height / 2
        case .above:
            plotTop = bounds.minY + pieces.value.height + Self.lineGap
            valueTop = bounds.minY
        }
        subviews[0].place(
            at: CGPoint(x: bounds.minX, y: plotTop), anchor: .topLeading, proposal: ProposedViewSize(width: plotWidth, height: plotHeight)
        )
        subviews[1].place(at: CGPoint(x: bounds.minX + leading, y: valueTop), anchor: .topLeading, proposal: ProposedViewSize(pieces.value))
        if subviews.count > 2 {
            subviews[2].place(at: CGPoint(x: bounds.minX, y: bounds.minY), anchor: .topLeading, proposal: ProposedViewSize(pieces.reference))
        }
    }

    /// How far the value beside the end reaches over the plot's top and under its bottom (`ProjectionLabelFit.overhang`): the
    /// frame grows by as much, so the value never rises into the card's sub line.
    private func besideOverhang(_ pieces: ProjectedValuePieces) -> (top: CGFloat, bottom: CGFloat) {
        let overhang: (top: Double, bottom: Double) = ProjectionLabelFit.overhang(
            valueHeight: Double(pieces.value.height), centreY: Double(valueCentreY), plotHeight: Double(plotHeight)
        )
        return (CGFloat(overhang.top), CGFloat(overhang.bottom))
    }

    private func measure(_ subviews: Subviews) -> ProjectedValuePieces {
        let value: CGSize = subviews.count > 1 ? subviews[1].sizeThatFits(.unspecified) : .zero
        let reference: CGSize = subviews.count > 2 ? subviews[2].sizeThatFits(.unspecified) : .zero
        return ProjectedValuePieces(value: value, reference: reference)
    }

    private func fit(width: CGFloat, pieces: ProjectedValuePieces) -> ProjectionLabelFit.Fit {
        ProjectionLabelFit.fit(
            width: Double(width), labelWidth: Double(pieces.value.width), referenceWidth: Double(pieces.reference.width),
            gap: Double(gap), endAllowance: Double(endAllowance)
        )
    }
}

/// `ProjectedValueLayout`'s values measured at their ideal sizes.
private struct ProjectedValuePieces {
    let value: CGSize
    let reference: CGSize

    var room: CGFloat { max(value.width, reference.width) }
}

// MARK: - The usual

/// The recovery's number among the person's own usual: a line, the usual range as a wash band with a pen bracket over it (and
/// the hand note "your usual", English only and not at the accessibility sizes, as the entries' notes), and the 7-night value
/// as a pen dot. `domain` is the micro mark's scale (`MicroMarkDomain.range`).
struct NotebookHubUsualLine: View {
    let domain: ClosedRange<Double>
    let band: ClosedRange<Double>?
    let value: Double?

    @Environment(\.copyLanguage) private var language
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    @ScaledMetric(relativeTo: .caption) private var bandHeight: CGFloat = 20

    private var showsNote: Bool {
        language == .en && !dynamicTypeSize.isAccessibilitySize && band != nil
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 2) {
            if showsNote {
                note
            }
            GeometryReader { proxy in
                drawing(in: proxy.size)
            }
            .frame(height: bandHeight + 8)
        }
        .accessibilityHidden(true)
    }

    /// The hand note over the bracket's middle, kept inside the drawing's width. A GeometryReader places its content by its
    /// top-leading corner, not by alignment guides, so the note's guide (its centre) was ignored and its leading edge stood on
    /// the bracket's middle (Mac round on 70b990f1, 24 November 2026); the frame below does align by the guide.
    private var note: some View {
        GeometryReader { proxy in
            let width: CGFloat = proxy.size.width
            let middle: CGFloat = bandMiddle(width: width)
            Text("home.note.usual")
                .notebookText(.chartNote)
                .fixedSize()
                .rotationEffect(.degrees(-2))
                .alignmentGuide(.leading) { dimensions in
                    let leading: CGFloat = min(max(middle - dimensions.width / 2, 0), max(0, width - dimensions.width))
                    return -leading
                }
                .frame(width: width, alignment: .leading)
        }
        .frame(height: 22)
    }

    private func bandMiddle(width: CGFloat) -> CGFloat {
        guard let band else { return width / 2 }
        let rect = CGRect(x: 0, y: 0, width: width, height: 1)
        let left: CGFloat = microMarkX(band.lowerBound, domain: domain, in: rect)
        let right: CGFloat = microMarkX(band.upperBound, domain: domain, in: rect)
        return (left + right) / 2
    }

    private func drawing(in size: CGSize) -> some View {
        let rect = CGRect(origin: .zero, size: size)
        let middle: CGFloat = size.height / 2
        return ZStack(alignment: .topLeading) {
            Path { path in
                path.move(to: CGPoint(x: 0, y: middle))
                path.addLine(to: CGPoint(x: size.width, y: middle))
            }
            .stroke(NotebookColor.ink3.color, lineWidth: 1)
            if let band {
                let left: CGFloat = microMarkX(band.lowerBound, domain: domain, in: rect)
                let right: CGFloat = microMarkX(band.upperBound, domain: domain, in: rect)
                Rectangle()
                    .fill(NotebookColor.washBand.color)
                    .frame(width: max(0, right - left), height: bandHeight)
                    .offset(x: left, y: middle - bandHeight / 2)
                Path { path in
                    path.move(to: CGPoint(x: left, y: middle - bandHeight / 2 - 3))
                    path.addLine(to: CGPoint(x: left, y: middle - bandHeight / 2 - 8))
                    path.addLine(to: CGPoint(x: right, y: middle - bandHeight / 2 - 8))
                    path.addLine(to: CGPoint(x: right, y: middle - bandHeight / 2 - 3))
                }
                .stroke(NotebookColor.pen.color, lineWidth: 1.2)
            }
            if let value {
                let x: CGFloat = microMarkX(value, domain: domain, in: rect)
                Circle()
                    .fill(NotebookColor.pen.color)
                    .frame(width: 11, height: 11)
                    .overlay { Circle().stroke(NotebookColor.piece.color, lineWidth: 1.5) }
                    .offset(x: x - 5.5, y: middle - 5.5)
            }
        }
        .frame(width: size.width, height: size.height, alignment: .topLeading)
    }
}

// MARK: - The figure

/// The last seven days as heads, today last and ringed in pen: each day's body at the age recorded for it (the person's figure
/// family), a dash for a day with none.
///
/// The seven share the card's width in equal columns (`DayStripLayout`), each head as large as the text size asks (32 pt at the
/// default size, scaled as body, at most 36), or the column less the ring's room when that is smaller (`DayStripFit.headSide`
/// states the rule; the head's square frame follows it). Until
/// 30 November 2026 each head kept its size whatever the column: at xLarge and up the seven and today's ring took 258-260 pt of
/// a 256-pt card on a 320-pt layout (Roger, Beta 2233.2: the Notebook ran off the right edge).
struct NotebookHubHeads: View {
    let week: [FigureAgePage.Day]
    let family: String

    @ScaledMetric(relativeTo: .body) private var headSize: CGFloat = 32

    /// Seven heads share the card's width: they stop growing with the text at 36 pt.
    private var shownHead: CGFloat { min(headSize, 36) }

    /// Today's ring is the head and this much (4 pt a side); the column keeps room for it.
    private static let ringRoom: CGFloat = 8
    /// The smallest head drawn before the days would take two rows (never on a phone: a 320-pt layout leaves 28.6 pt).
    private static let smallestHead: CGFloat = 18

    var body: some View {
        DayStripLayout(minimumColumn: Self.smallestHead + Self.ringRoom) {
            ForEach(week.indices, id: \.self) { index in
                cell(week[index])
            }
        }
        .accessibilityHidden(true)
    }

    /// A square that takes the column's width less the ring's room, up to `shownHead`, with the head (or a dash) on it.
    private func cell(_ day: FigureAgePage.Day) -> some View {
        Color.clear
            .aspectRatio(1, contentMode: .fit)
            .frame(maxWidth: shownHead)
            .overlay {
                if let level = day.level {
                    SceneFigureHead(figureBody: DrawnFigure.headBody(level: level, family: family))
                } else {
                    Text(verbatim: "\u{2013}")
                        .notebookText(.secondary)
                        .fixedSize()
                }
            }
            .overlay {
                if day.isToday {
                    Circle()
                        .stroke(NotebookColor.pen.color, lineWidth: 1.5)
                        .padding(-Self.ringRoom / 2)
                }
            }
            .padding(.horizontal, Self.ringRoom / 2)
            .padding(.vertical, 6)
    }
}
