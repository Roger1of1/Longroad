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
            HStack(alignment: .firstTextBaseline, spacing: 8) {
                ReadoutText.time(start)
                    .notebookText(.stamp)
                Spacer(minLength: 8)
                ReadoutText.time(end)
                    .notebookText(.stamp)
            }
        }
        .background(alignment: .topLeading) { measurers }
        .accessibilityHidden(true)
    }

    /// A weather's word in a block, at its own size.
    private func word(_ weather: Weather) -> some View {
        Text(ReadoutText.weatherWord(weather))
            .notebookText(.marginLabel)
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
struct NotebookHubRoadLine: View {
    let actual: [StepsCurve.Point]
    let projection: [StepsCurve.Point]?
    let stepCap: Double

    @ScaledMetric(relativeTo: .caption) private var height: CGFloat = 64
    @ScaledMetric(relativeTo: .title3) private var endRoom: CGFloat = 70

    var body: some View {
        if let first = actual.first, let last = actual.last {
            plot(start: first.at, now: last)
                .frame(height: height)
                .accessibilityHidden(true)
        }
    }

    private func plot(start: Date, now: StepsCurve.Point) -> some View {
        let end: Date = max(projection?.last?.at ?? now.at, start.addingTimeInterval(3_600))
        let xScale = ChartScale.Linear(domain: start.timeIntervalSinceReferenceDate...end.timeIntervalSinceReferenceDate, range: 0...1)
        let top: Double = max(stepCap, projection?.last?.steps ?? 0, now.steps) * 1.05
        let yScale = ChartScale.Linear(domain: 0...top, range: 0...1, flipped: true)
        let map: (StepsCurve.Point) -> CGPoint = { point in
            CGPoint(x: xScale.position(of: point.at.timeIntervalSinceReferenceDate), y: yScale.position(of: point.steps))
        }
        let actualPoints: [CGPoint] = actual.map(map)
        let projected: [CGPoint] = (projection ?? []).map(map)
        let nowPoint: CGPoint = actualPoints.last ?? .zero
        let endPoint: CGPoint? = projected.last
        return GeometryReader { proxy in
            let plotWidth: CGFloat = max(0, proxy.size.width - (endPoint == nil ? 12 : endRoom))
            let plotHeight: CGFloat = max(0, proxy.size.height - 22)
            ZStack(alignment: .topLeading) {
                ZStack {
                    HubPolyline(points: projected)
                        .stroke(NotebookColor.pen.color, style: StrokeStyle(lineWidth: 1.5, dash: [3, 3]))
                    HubPolyline(points: actualPoints)
                        .stroke(NotebookColor.ink.color, style: StrokeStyle(lineWidth: 1.8, lineCap: .round, lineJoin: .round))
                    HubDot(point: nowPoint, radius: 4.5)
                        .fill(NotebookColor.pen.color)
                    HubDot(point: nowPoint, radius: 4.5)
                        .stroke(NotebookColor.piece.color, lineWidth: 1.5)
                    if let endPoint {
                        HubDot(point: endPoint, radius: 3.5)
                            .fill(NotebookColor.piece.color)
                        HubDot(point: endPoint, radius: 3.5)
                            .stroke(NotebookColor.pen.color, lineWidth: 1.5)
                    }
                }
                .frame(width: plotWidth, height: plotHeight)
                .padding(.vertical, 5)
                Text("home.notebook.when.now")
                    .notebookText(.stamp)
                    .textCase(.lowercase)
                    .fixedSize()
                    .alignmentGuide(.leading) { dimensions in dimensions.width / 2 }
                    .offset(x: min(max(nowPoint.x * plotWidth, 14), plotWidth), y: plotHeight + 8)
                if let endPoint, let steps = projection?.last?.steps {
                    Text("detail.road.about \(Text(Int(steps.rounded()), format: .number))")
                        .notebookText(.factValue, color: NotebookColor.pen)
                        .fixedSize()
                        .alignmentGuide(.top) { dimensions in dimensions[VerticalAlignment.center] }
                        .offset(x: plotWidth + 10, y: endPoint.y * plotHeight + 5)
                }
            }
        }
    }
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

    /// The hand note over the bracket's middle.
    private var note: some View {
        GeometryReader { proxy in
            Text("home.note.usual")
                .notebookText(.chartNote)
                .fixedSize()
                .rotationEffect(.degrees(-2))
                .alignmentGuide(.leading) { dimensions in dimensions.width / 2 }
                .offset(x: bandMiddle(width: proxy.size.width))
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
struct NotebookHubHeads: View {
    let week: [FigureAgePage.Day]
    let family: String

    @ScaledMetric(relativeTo: .body) private var headSize: CGFloat = 32

    /// Seven heads share the card's width: they stop growing with the text before they would not fit.
    private var shownHead: CGFloat { min(headSize, 36) }

    var body: some View {
        HStack(alignment: .center, spacing: 0) {
            ForEach(week.indices, id: \.self) { index in
                cell(week[index])
                    .frame(maxWidth: .infinity)
            }
        }
        .accessibilityHidden(true)
    }

    private func cell(_ day: FigureAgePage.Day) -> some View {
        ZStack {
            if let level = day.level {
                SceneFigureHead(figureBody: DrawnFigure.headBody(level: level, family: family))
                    .frame(width: shownHead, height: shownHead)
            } else {
                Text(verbatim: "\u{2013}")
                    .notebookText(.secondary)
                    .frame(width: shownHead, height: shownHead)
            }
            if day.isToday {
                Circle()
                    .stroke(NotebookColor.pen.color, lineWidth: 1.5)
                    .frame(width: shownHead + 8, height: shownHead + 8)
            }
        }
        .frame(height: shownHead + 12)
    }
}
