import AppPresentation
import Foundation
import Insights
import SceneEngine
import SwiftUI
import VitalsCore

// 四个详情页的图（样稿 field-notebook 的 `slopeChart`、`weatherChart`、`bodyChart`、`roadChart`）。数据换成比例点在这里，
// 坐标换算是纯函数 `ChartScale`（AppPresentation，云端测）；画法在 `ChartKit`。图本身读屏不读（`accessibilityHidden` 的标签与形状）。
// VoiceOver reads each chart as one element: its label says what it is, and since 3 November 2026 its value says what it shows,
// in the chart's own numbers (the 7-night line's course, the weekly body age's course, today's steps and where today's pace
// leads, the sky's stretches), so the chart is no longer only a name with its figures left to the sighted.

// MARK: - 坡度：最近 28 夜

/// 坡度的 28 夜图：逐夜的平常范围（淡彩的带）、每夜的点（离群或不进基线的画空心）、7 夜均值的线与末端的钢笔点和数、横格与日子、
/// 一句铅笔注（在平常范围里 / 之下 / 之上）。
///
/// Drawn in pencil over a light wash (D-UI-14, mock E): the 7-night line is a `HandDrawnLine` (one seed per run), the usual range a
/// wash without hatching, and the margin note sits above the plot with a pen arrow down to the line's last point
/// (`ChartNoteRow`), in the layout's flow so a larger text size moves the plot down instead of running into it.
struct NightsChart: View {
    let nights: [SlopeReadout.ChartNight]
    let note: LocalizedStringKey?

    @Environment(\.calendar) private var calendar
    /// The line's last value as drawn now (`ChartEndValue`): the plot leaves it room.
    @State private var endWidth: CGFloat = 0

    /// The plot's margins: the ticks' numbers on the left, the days below, and on the right the line's last value, 9 pt after its
    /// pen dot (`ChartEndValue.room`).
    private var insets: ChartInsets {
        ChartInsets(leading: 28, trailing: ChartEndValue.room(for: endWidth), top: 16, bottom: 24)
    }

    var body: some View {
        if let domain {
            VStack(alignment: .leading, spacing: 0) {
                if let note {
                    ChartNoteRow(note: Text(note), trailingInset: insets.trailing, pointsToEnd: reachesLastNight)
                }
                plot(domain: domain)
                    .frame(height: 172)
                    .accessibilityElement(children: .ignore)
                    .accessibilityLabel(Text("detail.slope.chart.a11y \(nights.count)"))
                    .chartScrubbing(points: scrubPoints(domain: domain), insets: insets, summary: spokenValue)
            }
            .inkWritesOnce(at: "detail.slope.chart", data: inkData)
            .background(alignment: .topLeading) {
                ChartEndValue.Measurer(value: nights.last?.rolling7, width: $endWidth)
            }
        }
    }

    /// What the ink shows: the nights' span and the line's last value. A new night writes it anew; scrolling back does not.
    private var inkData: Int {
        MotionFingerprint.of(nights.count, nights.last?.day, nights.last?.rolling7 ?? 0)
    }

    /// The 7-night line's course: its first and last values with their nights ("7-night average: 44 ms on Oct 5, 46 ms on
    /// Nov 1"), as the line and its pen value draw them. Empty with fewer than two such nights.
    private var spokenValue: Text {
        let averaged: [SlopeReadout.ChartNight] = nights.filter { night in night.rolling7 != nil }
        guard averaged.count > 1, let first = averaged.first, let last = averaged.last,
              let firstValue = first.rolling7, let lastValue = last.rolling7,
              let firstDate = first.day.startDate(in: calendar), let lastDate = last.day.startDate(in: calendar) else {
            return Text(verbatim: "")
        }
        let from: Int = Int(firstValue.rounded())
        let to: Int = Int(lastValue.rounded())
        let fromDay: Text = ReadoutText.shortDay(firstDate)
        let toDay: Text = ReadoutText.shortDay(lastDate)
        return Text("detail.slope.chart.a11yValue \(ReadoutConstants.rollingNights) \(from) \(fromDay) \(to) \(toDay)")
    }

    /// The points a finger can read: each night with a value, on the 7-night line where it has one, else on its own dot. The readout
    /// says which it is (outside review A-10: the line's value was printed as if it were the night's): "52 ms, 7-night avg 46 · Oct 5"
    /// on the line, "52 ms · Oct 5" on a dot alone, "7-night avg 46 ms · Oct 5" on the line where the night has no value of its own.
    /// VoiceOver hears the same with the unit spelled out.
    private func scrubPoints(domain: ClosedRange<Double>) -> [ChartScrubPoint] {
        let scale = ChartScale.Linear(domain: domain, range: 0...1, flipped: true)
        var points: [ChartScrubPoint] = []
        for index in nights.indices {
            guard let value = nights[index].rolling7 ?? nights[index].milliseconds,
                  let date = nights[index].day.startDate(in: calendar) else { continue }
            let marker = ChartPoint(x: x(index), y: scale.position(of: value))
            let words: (shown: Text, spoken: Text) = Self.scrubWords(night: nights[index].milliseconds, average: nights[index].rolling7)
            let day: Text = ReadoutText.shortDay(date)
            points.append(ChartScrubPoint(
                marker: marker, readout: Text("detail.scrub.line \(words.shown) \(day)"),
                spoken: Text("detail.scrub.line \(words.spoken) \(day)")
            ))
        }
        return points
    }

    /// A night's readout: its own value, the 7-night average, or both, as shown and as spoken.
    private static func scrubWords(night: Double?, average: Double?) -> (shown: Text, spoken: Text) {
        let rolling: Int = ReadoutConstants.rollingNights
        let own: Int? = night.map { (milliseconds: Double) -> Int in Int(milliseconds.rounded()) }
        let line: Int? = average.map { (milliseconds: Double) -> Int in Int(milliseconds.rounded()) }
        switch (own, line) {
        case (let value?, let mean?):
            return (Text("detail.scrub.nightAndAverage \(value) \(rolling) \(mean)"), Text("detail.scrub.nightAndAverage.a11y \(value) \(rolling) \(mean)"))
        case (nil, let mean?):
            return (Text("detail.scrub.average \(rolling) \(mean)"), Text("detail.scrub.average.a11y \(rolling) \(mean)"))
        case (let value?, nil):
            return (Text("detail.scrub.ms \(value)"), Text("detail.scrub.ms.a11y \(value)"))
        case (nil, nil):
            return (Text(verbatim: ""), Text(verbatim: ""))
        }
    }

    /// The 7-night line reaches the last night (where the arrow points).
    private var reachesLastNight: Bool {
        nights.last?.rolling7 != nil
    }

    private var domain: ClosedRange<Double>? {
        var values: [Double] = []
        for night in nights {
            values += [night.milliseconds, night.rolling7, night.usualRange?.lowerBound, night.usualRange?.upperBound].compactMap { $0 }
        }
        return ChartScale.paddedDomain(values, padding: 0.1, minimumSpan: 10)
    }

    private func x(_ index: Int) -> Double {
        nights.count > 1 ? Double(index) / Double(nights.count - 1) : 0.5
    }

    private func plot(domain: ClosedRange<Double>) -> some View {
        let scale = ChartScale.Linear(domain: domain, range: 0...1, flipped: true)
        let ticks: [Double] = ChartScale.ticks(in: domain, count: 2)
        let banded = nights.indices.filter { nights[$0].usualRange != nil }
        let upper: [ChartPoint] = banded.compactMap { index in
            nights[index].usualRange.map { ChartPoint(x: x(index), y: scale.position(of: $0.upperBound)) }
        }
        let lower: [ChartPoint] = banded.compactMap { index in
            nights[index].usualRange.map { ChartPoint(x: x(index), y: scale.position(of: $0.lowerBound)) }
        }
        // A long range thins its dots (`ChartRange.dotIndices`; 28 nights keep every one); the 7-night line is never thinned.
        let kept: Set<Int> = Set(ChartRange.dotIndices(count: nights.count))
        let dots: [ChartPoint] = nights.indices.compactMap { index in
            guard kept.contains(index), !nights[index].isFlagged else { return nil }
            return nights[index].milliseconds.map { ChartPoint(x: x(index), y: scale.position(of: $0)) }
        }
        let flagged: [ChartPoint] = nights.indices.compactMap { index in
            guard kept.contains(index), nights[index].isFlagged else { return nil }
            return nights[index].milliseconds.map { ChartPoint(x: x(index), y: scale.position(of: $0)) }
        }
        // One line per run of nights with a 7-night value: a nil night (data gap, device or HRV-measure switch) breaks the line
        // instead of bridging it (LP5 audit G7). The pen dot and value mark the latest night only when the line reaches it.
        let runs: [[ChartPoint]] = lineRuns(scale: scale)
        let end: ChartPoint? = nights.last?.rolling7 == nil ? nil : runs.last?.last
        return ZStack {
            ChartBand(upper: upper, lower: lower, insets: insets)
                .fill(NotebookColor.washBand.color)
                .inkSetDown(.wash)
            ChartGrid(ticks: ticks.map { scale.position(of: $0) }, insets: insets)
            ChartDots(points: dots, radius: 2, insets: insets)
                .fill(NotebookColor.ink2.color)
                .inkSetDown(.marks)
            ChartDots(points: flagged, radius: 2, insets: insets)
                .stroke(NotebookColor.ink3.color, lineWidth: 1)
                .inkSetDown(.marks)
            ForEach(runs.indices, id: \.self) { run in
                HandDrawnLine(points: runs[run], insets: insets, seed: UInt64(run) + 99)
                    .inkStroke(NotebookColor.ink.color, style: StrokeStyle(lineWidth: 1.8, lineCap: .round, lineJoin: .round))
            }
            ChartEndDot(point: end, insets: insets)
            ChartLabels(labels: tickLabels(ticks, scale: scale) + dayLabels, insets: insets, style: .stamp)
            ChartLabels(labels: endLabel(end), insets: insets, style: .factValue, color: NotebookColor.pen)
                .inkSetDown(.marks)
        }
    }

    private func tickLabels(_ ticks: [Double], scale: ChartScale.Linear) -> [ChartLabel] {
        ticks.map { tick in
            ChartLabel(text: Text(Int(tick.rounded()), format: .number), at: ChartPoint(x: 0, y: scale.position(of: tick)),
                       anchor: .trailing, dx: -7)
        }
    }

    /// 横轴：第一夜、中间一夜、最后一夜的日子。
    private var dayLabels: [ChartLabel] {
        ChartRange.axisPicks(count: nights.count).compactMap { pick in
            let anchor: Alignment = Self.anchor(pick.place)
            return nights[pick.index].day.startDate(in: calendar).map { date in
                ChartLabel(text: ReadoutText.shortDay(date), at: ChartPoint(x: x(pick.index), y: 1), anchor: anchor, dy: 8)
            }
        }
    }

    private static func anchor(_ place: ChartRange.Place) -> Alignment {
        switch place {
        case .leading: .topLeading
        case .center: .top
        case .trailing: .topTrailing
        }
    }

    /// The 7-night line's runs as chart points (`SlopeReadout.lineRuns`).
    private func lineRuns(scale: ChartScale.Linear) -> [[ChartPoint]] {
        SlopeReadout.lineRuns(nights).map { run in
            run.compactMap { index in
                nights[index].rolling7.map { ChartPoint(x: x(index), y: scale.position(of: $0)) }
            }
        }
    }

    private func endLabel(_ point: ChartPoint?) -> [ChartLabel] {
        guard let point, let value = nights.last?.rolling7 else { return [] }
        return [ChartLabel(text: Text(Int(value.rounded()), format: .number), at: point, anchor: .leading, dx: ChartEndValue.gap)]
    }
}

/// 横格线（比例 y）与底边的轴线。The grid lines are printed; the base line is ruled by hand (`HandDrawnLine`, D-UI-14).
struct ChartGrid: View {
    let ticks: [Double]
    let insets: ChartInsets

    var body: some View {
        ZStack {
            ForEach(ticks.indices, id: \.self) { index in
                ChartHLine(y: ticks[index], insets: insets)
                    .stroke(NotebookColor.grid.color, lineWidth: 1)
            }
            HandDrawnLine(points: [ChartPoint(x: 0, y: 1), ChartPoint(x: 1, y: 1)], insets: insets, smooth: false, seed: 62, amplitude: 0.5)
                .stroke(NotebookColor.rule.color, style: StrokeStyle(lineWidth: 1.1, lineCap: .round))
        }
        .accessibilityHidden(true)
    }
}

/// 线末端的钢笔点（纸色描边）。The ring is the card's colour (`piece`): every detail chart sits on a card (D-UI-15 v3).
struct ChartEndDot: View {
    let point: ChartPoint?
    let insets: ChartInsets

    var body: some View {
        if let point {
            ZStack {
                ChartDots(points: [point], radius: 4.5, insets: insets)
                    .fill(NotebookColor.pen.color)
                ChartDots(points: [point], radius: 4.5, insets: insets)
                    .stroke(NotebookColor.piece.color, lineWidth: 1.5)
            }
            .inkSetDown(.marks)
        }
    }
}

/// The value printed after a line's last point (the Recovery chart's 7-night average, the Body age chart's last week): in the
/// value face, pen blue, `gap` after the pen dot. The plot keeps room for it on its right, the mock's 34 pt or the value's
/// measured width and the gap, whichever is more (30 November 2026). With a fixed 34 pt the value outgrew the room as the text
/// grew: past the card (16 pt beyond the chart) from AX3 with two digits and from xxxLarge with three, and on a 320-pt layout
/// (Display Zoom) past the screen's edge at AX5 with two digits and from AX2 with three. The value is hidden from VoiceOver (the
/// chart's value says it), but the UI tests' frame check still sees it: their snapshots keep the texts and images VoiceOver skips
/// (the forecast's "Rain" and the cards' shadows, `NotebookFitTests` in the 8b45bab5 Mac round).
enum ChartEndValue {
    /// The paper between the pen dot and the value (the labels' `dx`).
    static let gap: CGFloat = 9
    /// The mock's room right of the plot.
    static let least: CGFloat = 34

    /// The room right of the plot for a value `width` wide (0 until measured: the mock's).
    static func room(for width: CGFloat) -> CGFloat {
        max(least, width + gap + 2)
    }

    /// The value drawn unseen at its own width, as the chart prints it (`ChartLabels` with `.factValue`); its width goes to
    /// `width`.
    struct Measurer: View {
        let value: Double?
        @Binding var width: CGFloat

        var body: some View {
            if let value {
                Text(Int(value.rounded()), format: .number)
                    .notebookText(.factValue)
                    .fixedSize()
                    .hidden()
                    .allowsHitTesting(false)
                    .accessibilityHidden(true)
                    .onGeometryChange(for: CGFloat.self) { proxy in
                        proxy.size.width
                    } action: { measured in
                        if width != measured { width = measured }
                    }
            }
        }
    }
}

// MARK: - 天气：今天剩下的时段

/// 天气的时段条：从此刻到右端，每段一种天气的色块（字印在块里，块太窄就不印）、此刻的竖线与「Now」、下一次换天气的钢笔竖线与时刻、
/// 两端的时刻。
struct ForecastChart: View {
    let readout: WeatherReadout
    let now: Date

    /// Each weather word as the strip prints it, at its own width (`measurers`; none until measured).
    @State private var wordWidths: [Weather: CGFloat] = [:]
    /// The times under the strip's two ends as drawn now (`measurers`), and the chart's width: whether they fit side by side.
    @State private var startTimeSize: CGSize = .zero
    @State private var endTimeWidth: CGFloat = 0
    @State private var chartWidth: CGFloat = 0

    /// The mock's chart: 96 pt high, the strip 28 pt high, 30 pt from its top ("Now" and the next change's time over it) and 38
    /// from its foot (the times' line under it).
    private static let stripHeight: CGFloat = 28
    private static let stripTop: CGFloat = 30
    private static let stripFoot: CGFloat = 38
    /// "Now" and the next change's time end this far over the strip; the times' line starts this far under it.
    private static let labelsRise: CGFloat = 10
    private static let timesDrop: CGFloat = 22
    /// The least paper between the two times on one line.
    private static let timesGap: CGFloat = 16
    /// The paper before a stretch's word in its block, and after it at least.
    private static let wordInset: CGFloat = 8
    /// The mock's least block for a word.
    private static let leastWordBlock: CGFloat = 64

    /// The stamps' line ("Now", the times) as drawn now; 0 until measured.
    private var stampLine: CGFloat { startTimeSize.height }

    /// The end's time goes a line lower when the two times do not fit the strip's width side by side (30 November 2026), and the
    /// chart grows by that line. Placed at the strip's two ends at their own widths, they overlapped at the largest sizes: about
    /// 350 pt of times at AX5 on a 296-pt strip (a 402-pt phone), where the Notebook's own strip broke "10:30 AM" in two (the
    /// 8b45bab5 Mac round's pictures).
    private var timesLine: CGFloat {
        guard chartWidth > 0, startTimeSize.width > 0, endTimeWidth > 0 else { return 0 }
        let strip: CGFloat = chartWidth - 2
        return startTimeSize.width + Self.timesGap + endTimeWidth > strip ? stampLine + 2 : 0
    }

    /// The mock's 30 and 38 pt around the strip, or the stamps' lines when they need more (30 November 2026): the labels over and
    /// under the strip are placed at fixed points and drawn at their own sizes, so with a fixed 30 and 38 they reach past the
    /// chart at the larger sizes, onto the words around it.
    private var insets: ChartInsets {
        let top: CGFloat = max(Self.stripTop, Self.labelsRise + stampLine)
        let foot: CGFloat = max(Self.stripFoot, Self.timesDrop + stampLine) + timesLine
        return ChartInsets(leading: 1, trailing: 1, top: top, bottom: foot)
    }

    var body: some View {
        let segments: [StripSegment] = StripSegment.make(readout, now: now)
        let plotInsets: ChartInsets = insets
        let height: CGFloat = plotInsets.top + Self.stripHeight + plotInsets.bottom
        GeometryReader { geometry in
            let plotWidth: CGFloat = plotInsets.plot(in: CGRect(origin: .zero, size: geometry.size)).width
            ZStack {
                ForEach(segments.indices, id: \.self) { index in
                    ChartBlock(x0: segments[index].lower, x1: segments[index].upper, y0: 0, y1: 1, insets: plotInsets)
                        .fill(WeatherWash.color(segments[index].weather))
                        .inkSetDown(.wash)
                }
                HandDrawnLine(points: Self.vertical(at: 0), insets: plotInsets, smooth: false, seed: 13, amplitude: 0.4)
                    .inkStroke(NotebookColor.ink.color, style: StrokeStyle(lineWidth: 1.5, lineCap: .round))
                if let mark = transition {
                    HandDrawnLine(points: Self.vertical(at: mark), insets: plotInsets, smooth: false, seed: 14, amplitude: 0.4)
                        .inkStroke(NotebookColor.pen.color, style: StrokeStyle(lineWidth: 1.2, lineCap: .round), beat: .projection)
                }
                ChartLabels(labels: segmentLabels(segments, plotWidth: plotWidth), insets: plotInsets, style: .sectionCaption,
                            color: NotebookColor.ink)
                    .inkSetDown(.wash)
                ChartLabels(labels: edgeLabels, insets: plotInsets, style: .stamp)
                ChartLabels(labels: markLabels, insets: plotInsets, style: .stamp, color: NotebookColor.pen)
                    .inkSetDown(.projectionMarks)
            }
        }
        .frame(height: height)
        .onGeometryChange(for: CGFloat.self) { proxy in
            proxy.size.width
        } action: { width in
            if chartWidth != width { chartWidth = width }
        }
        .inkWritesOnce(at: "detail.weather.chart", data: MotionFingerprint.of(segments.map { String(describing: $0.weather) }))
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text("detail.weather.chart.a11y"))
        .accessibilityValue(spokenValue)
        .background(alignment: .topLeading) { measurers }
    }

    /// The three words and the two times drawn unseen at their own sizes, as the strip prints them (`ChartLabels`, the words
    /// with `.sectionCaption`, the times with `.stamp`).
    private var measurers: some View {
        ZStack(alignment: .topLeading) {
            ReadoutText.time(now)
                .notebookText(.stamp)
                .fixedSize()
                .hidden()
                .allowsHitTesting(false)
                .accessibilityHidden(true)
                .onGeometryChange(for: CGSize.self) { proxy in
                    proxy.size
                } action: { size in
                    if startTimeSize != size { startTimeSize = size }
                }
            ReadoutText.time(readout.stripEnd)
                .notebookText(.stamp)
                .fixedSize()
                .hidden()
                .allowsHitTesting(false)
                .accessibilityHidden(true)
                .onGeometryChange(for: CGFloat.self) { proxy in
                    proxy.size.width
                } action: { width in
                    if endTimeWidth != width { endTimeWidth = width }
                }
            ForEach(Weather.allCases, id: \.self) { weather in
                Text(ReadoutText.weatherWord(weather))
                    .notebookText(.sectionCaption)
                    .fixedSize()
                    .hidden()
                    .allowsHitTesting(false)
                    .accessibilityHidden(true)
                    .onGeometryChange(for: CGFloat.self) { proxy in
                        proxy.size.width
                    } action: { width in
                        if wordWidths[weather] != width { wordWidths[weather] = width }
                    }
            }
        }
    }

    /// The stretches from now to the strip's end, in order, each as Home says it ("Clear until 8:11 PM, cloudy until 2:01 AM,
    /// rain until 5:01 AM"), joined as Home's spoken summary joins its parts (`scene.summary.join.spoken`).
    private var spokenValue: Text {
        let stretches: [Text] = readout.strip.compactMap { span in
            let end: Date = span.end ?? readout.stripEnd
            return end > now ? ReadoutText.weatherUntil(span.weather, date: end) : nil
        }
        guard let first = stretches.first else { return Text(verbatim: "") }
        return stretches.dropFirst().reduce(first) { line, next in Text("scene.summary.join.spoken \(line) \(next)") }
    }

    /// A vertical pen stroke at `x` through the strip, a little past its top and bottom (the "Now" and next-change lines).
    private static func vertical(at x: Double) -> [ChartPoint] {
        [ChartPoint(x: x, y: -8 / 28), ChartPoint(x: x, y: 1 + 6 / 28)]
    }

    /// 下一次换天气在色条里的比例位置（在色条里才画）。
    private var transition: Double? {
        guard let next = readout.next.first?.start else { return nil }
        let total: Double = readout.stripEnd.timeIntervalSince(now)
        guard total > 0 else { return nil }
        let fraction: Double = next.timeIntervalSince(now) / total
        return fraction > 0 && fraction < 1 ? fraction : nil
    }

    /// A stretch's word, `wordInset` into its block, when the block holds it with as much paper after it: the mock's 64 pt or the
    /// word's measured width and both insets, whichever is more (30 November 2026). With 64 pt alone the word outgrew its block
    /// as the text grew: at AX5 on a 402-pt screen "Rain" in the strip's last block ran 4.6 pt past the screen's right edge
    /// (`NotebookFitTests`, the 8b45bab5 Mac round).
    private func segmentLabels(_ segments: [StripSegment], plotWidth: CGFloat) -> [ChartLabel] {
        segments.compactMap { segment in
            let room: CGFloat = max(Self.leastWordBlock, (wordWidths[segment.weather] ?? 0) + 2 * Self.wordInset)
            guard CGFloat(segment.upper - segment.lower) * plotWidth >= room else { return nil }
            return ChartLabel(text: Text(ReadoutText.weatherWord(segment.weather)), at: ChartPoint(x: segment.lower, y: 0.5),
                              anchor: .leading, dx: Self.wordInset)
        }
    }

    /// 「Now」在此刻竖线的上头，两端的时刻在底下。
    private var edgeLabels: [ChartLabel] {
        [
            ChartLabel(text: Text("detail.chart.now"), at: ChartPoint(x: 0, y: 0), anchor: .bottomLeading, dx: 5, dy: -Self.labelsRise),
            ChartLabel(text: ReadoutText.time(now), at: ChartPoint(x: 0, y: 1), anchor: .topLeading, dy: Self.timesDrop),
            ChartLabel(text: ReadoutText.time(readout.stripEnd), at: ChartPoint(x: 1, y: 1), anchor: .topTrailing,
                       dy: Self.timesDrop + timesLine),
        ]
    }

    /// 下一次换天气的时刻，印在钢笔竖线上头。
    private var markLabels: [ChartLabel] {
        guard let mark = transition, let next = readout.next.first?.start else { return [] }
        return [ChartLabel(text: ReadoutText.time(next), at: ChartPoint(x: mark, y: 0), anchor: .bottom, dy: -Self.labelsRise)]
    }
}

// MARK: - 身体年龄：最近 12 周

/// 身体年龄的一周一个点（周更的 Δ 加上实际年龄画成岁；不知道生日时画 Δ、参照是 0）。
struct AgeWeek: Equatable {
    let day: LocalDay
    let value: Double
    let interval: ClosedRange<Double>?

    /// 序列 → 周（只取有值的；区间同样平移）。
    static func weeks(_ series: MetricSeries?, actualAge: Int?) -> [AgeWeek] {
        let base: Double = Double(actualAge ?? 0)
        return (series?.points ?? []).compactMap { point in
            point.value.map { delta in
                AgeWeek(day: point.day, value: base + delta,
                        interval: point.uncertainty.map { (base + $0.lowerBound)...(base + $0.upperBound) })
            }
        }
    }
}

/// 身体年龄的 12 周图：可能的区间（斜线带）、周更的线与末端的钢笔点和数、实际年龄的参照虚线（「Your age」）、横格与日子。
struct WeeklyAgeChart: View {
    let weeks: [AgeWeek]
    let reference: Double

    @Environment(\.calendar) private var calendar
    /// The line's last value as drawn now (`ChartEndValue`): the plot leaves it room.
    @State private var endWidth: CGFloat = 0

    /// The plot's margins, the right one room for the line's last value (`ChartEndValue.room`).
    private var insets: ChartInsets {
        ChartInsets(leading: 28, trailing: ChartEndValue.room(for: endWidth), top: 14, bottom: 24)
    }

    var body: some View {
        if let domain {
            plot(domain: domain)
                .frame(height: 150)
                .accessibilityElement(children: .ignore)
                .accessibilityLabel(Text("detail.bodyAge.chart.a11y \(ReadoutConstants.bodyAgeChartWeeks)"))
                .chartScrubbing(points: scrubPoints(domain: domain), insets: insets, summary: spokenValue)
                .inkWritesOnce(at: "detail.bodyAge.chart", data: MotionFingerprint.of(weeks.count, weeks.last?.day, weeks.last?.value ?? 0))
                .background(alignment: .topLeading) {
                    ChartEndValue.Measurer(value: weeks.last?.value, width: $endWidth)
                }
        }
    }

    /// The weekly line's course: its first and last weeks with their values ("38 on Aug 11, 37 on Nov 2"), then the age the
    /// dashed line marks ("your age 40") when there is one (without a birth year the line is the difference and the reference
    /// 0). Empty with fewer than two weeks.
    private var spokenValue: Text {
        guard weeks.count > 1, let first = weeks.first, let last = weeks.last,
              let firstDate = first.day.startDate(in: calendar), let lastDate = last.day.startDate(in: calendar) else {
            return Text(verbatim: "")
        }
        let from: Int = Int(first.value.rounded())
        let to: Int = Int(last.value.rounded())
        let fromDay: Text = ReadoutText.shortDay(firstDate)
        let toDay: Text = ReadoutText.shortDay(lastDate)
        let age: Int = Int(reference.rounded())
        guard age > 0 else {
            return Text("detail.bodyAge.chart.a11yValue \(from) \(fromDay) \(to) \(toDay)")
        }
        return Text("detail.bodyAge.chart.a11yValue.age \(from) \(fromDay) \(to) \(toDay) \(age)")
    }

    private var domain: ClosedRange<Double>? {
        var values: [Double] = [reference]
        for week in weeks {
            values += [week.value, week.interval?.lowerBound, week.interval?.upperBound].compactMap { $0 }
        }
        return ChartScale.paddedDomain(values, padding: 0.1, minimumSpan: 6)
    }

    private func x(_ index: Int) -> Double {
        weeks.count > 1 ? Double(index) / Double(weeks.count - 1) : 0.5
    }

    private func plot(domain: ClosedRange<Double>) -> some View {
        let scale = ChartScale.Linear(domain: domain, range: 0...1, flipped: true)
        let banded = weeks.indices.filter { weeks[$0].interval != nil }
        let upper: [ChartPoint] = banded.compactMap { index in
            weeks[index].interval.map { ChartPoint(x: x(index), y: scale.position(of: $0.upperBound)) }
        }
        let lower: [ChartPoint] = banded.compactMap { index in
            weeks[index].interval.map { ChartPoint(x: x(index), y: scale.position(of: $0.lowerBound)) }
        }
        let line: [ChartPoint] = weeks.indices.map { ChartPoint(x: x($0), y: scale.position(of: weeks[$0].value)) }
        let referenceY: Double = scale.position(of: reference)
        return ZStack {
            HatchedBand(shape: ChartBand(upper: upper, lower: lower, insets: insets))
                .inkSetDown(.wash)
            ChartGrid(ticks: [], insets: insets)
            ChartHLine(y: referenceY, insets: insets)
                .stroke(NotebookColor.ink3.color, style: StrokeStyle(lineWidth: 1, dash: [3, 3]))
            HandDrawnLine(points: line, insets: insets, seed: 51)
                .inkStroke(NotebookColor.ink.color, style: StrokeStyle(lineWidth: 1.8, lineCap: .round, lineJoin: .round))
            ChartEndDot(point: line.last, insets: insets)
            ChartLabels(labels: referenceLabels(referenceY) + dayLabels, insets: insets, style: .stamp)
            ChartLabels(labels: endLabel(line.last), insets: insets, style: .factValue, color: NotebookColor.pen)
                .inkSetDown(.marks)
        }
    }

    /// The points a finger can read: each week on the line, its age in years and the week's day.
    private func scrubPoints(domain: ClosedRange<Double>) -> [ChartScrubPoint] {
        let scale = ChartScale.Linear(domain: domain, range: 0...1, flipped: true)
        var points: [ChartScrubPoint] = []
        for index in weeks.indices {
            guard let date = weeks[index].day.startDate(in: calendar) else { continue }
            let marker = ChartPoint(x: x(index), y: scale.position(of: weeks[index].value))
            let amount: Text = Text("detail.scrub.years \(Int(weeks[index].value.rounded()))")
            points.append(ChartScrubPoint(marker: marker, readout: Text("detail.scrub.line \(amount) \(ReadoutText.shortDay(date))")))
        }
        return points
    }

    private func referenceLabels(_ y: Double) -> [ChartLabel] {
        [
            ChartLabel(text: Text(Int(reference.rounded()), format: .number), at: ChartPoint(x: 0, y: y), anchor: .trailing, dx: -7),
            ChartLabel(text: Text("detail.bodyAge.chart.yourAge"), at: ChartPoint(x: 1, y: y), anchor: .bottomTrailing, dy: -4),
        ]
    }

    private var dayLabels: [ChartLabel] {
        guard !weeks.isEmpty else { return [] }
        let picks: [(Int, Alignment)] = [(0, .topLeading), (weeks.count / 2, .top), (weeks.count - 1, .topTrailing)]
        return picks.compactMap { index, anchor in
            weeks[index].day.startDate(in: calendar).map { date in
                ChartLabel(text: ReadoutText.shortDay(date), at: ChartPoint(x: x(index), y: 1), anchor: anchor, dy: 8)
            }
        }
    }

    private func endLabel(_ point: ChartPoint?) -> [ChartLabel] {
        guard let point, let value = weeks.last?.value else { return [] }
        return [ChartLabel(text: Text(Int(value.rounded()), format: .number), at: point, anchor: .leading, dx: ChartEndValue.gap)]
    }
}

/// 校准中（D-UI-10 第 4 条）：还没有年龄线——一个虚线框写「No age line yet」；有早期估计时右端画它的点与区间（竖着的一段）和
/// 实际年龄的参照虚线。虚线 = 还没有（样稿 `.chart-wait`）。
struct EarlyAgeChart: View {
    let point: Double?
    let range: ClosedRange<Double>?
    let reference: Double?

    private static let insets = ChartInsets(leading: 28, trailing: 34, top: 14, bottom: 14)

    var body: some View {
        ZStack {
            RoundedRectangle(cornerRadius: 2)
                .strokeBorder(NotebookColor.dashline.color, style: StrokeStyle(lineWidth: NotebookMetrics.hairline, dash: [3, 3]))
            if let point, let domain {
                estimate(point: point, domain: domain)
            }
            Text("detail.bodyAge.chart.none")
                .notebookText(.sectionCaption)
                .padding(.horizontal, 8)
                .padding(.vertical, 4)
                .background(NotebookColor.piece.color)
        }
        .frame(height: 110)
        .accessibilityElement(children: .combine)
    }

    private var domain: ClosedRange<Double>? {
        let values: [Double] = [point, range?.lowerBound, range?.upperBound, reference].compactMap { $0 }
        return ChartScale.paddedDomain(values, padding: 0.15, minimumSpan: 6)
    }

    private func estimate(point: Double, domain: ClosedRange<Double>) -> some View {
        let scale = ChartScale.Linear(domain: domain, range: 0...1, flipped: true)
        let x: Double = 0.92
        let rangeTop: Double = scale.position(of: range?.upperBound ?? point)
        let rangeBottom: Double = scale.position(of: range?.lowerBound ?? point)
        return ZStack {
            if let reference {
                ChartHLine(y: scale.position(of: reference), insets: Self.insets)
                    .stroke(NotebookColor.ink3.color, style: StrokeStyle(lineWidth: 1, dash: [3, 3]))
            }
            ChartBlock(x0: x - 0.02, x1: x + 0.02, y0: rangeTop, y1: rangeBottom, insets: Self.insets)
                .fill(NotebookColor.markBand.color)
            ChartEndDot(point: ChartPoint(x: x, y: scale.position(of: point)), insets: Self.insets)
        }
        .accessibilityHidden(true)
    }
}

// MARK: - 今天的路：今天的步数

/// 今天的步数：从今晨起累计的面积与线、按此刻步速推到习惯入睡的虚线、此刻的钢笔点与数、虚线末端的空心点与「~9,100」、
/// 步数横格（5k、10k）与几个时刻。
///
/// The dashed line's value always lies inside the chart (U-8, 21 November 2026; before, the room right of the plot was 80 pt
/// scaled with the text, which "约 25,000" outgrew from the larger text sizes). The value and a five-digit reference are measured
/// unseen (`measurer`), and `ProjectionLabelFit` gives the plot what they and the 7-pt gap leave; when that would leave the line
/// less than half the chart, the value goes on a line of its own over the dashed line's end, in place of the pencil note (which
/// only repeats the legend's "At today's pace", and whose arrow would point into the value).
struct StepsChart: View {
    let actual: [StepsCurve.Point]
    let projection: [StepsCurve.Point]?
    let stepCap: Double

    /// The room right of the plot until the value is measured (the first layout pass): the earlier estimate.
    @ScaledMetric(relativeTo: .title3) private var projectionRoom: CGFloat = 80
    /// The value at the dashed line's end and the reference value, the wider and taller of the two, as drawn now (`measurer`).
    @State private var valueRoom: CGSize?
    /// The chart's width as laid out.
    @State private var chartWidth: CGFloat?

    /// The steps axis's room left of the plot.
    private static let leadingInset: CGFloat = 34
    /// The paper between the dashed line's end ring and its value beside it.
    private static let valueGap: CGFloat = 7
    /// The room the end's ring takes past the plot when the value is over it.
    private static let endAllowance: CGFloat = 6

    /// Where the dashed line's value goes; nil without a projection, and until the value and the chart are measured.
    private var fit: ProjectionLabelFit.Fit? {
        guard projection?.last != nil, let valueRoom, let chartWidth else { return nil }
        // The measured room is already the wider of the value and the reference.
        return ProjectionLabelFit.fit(
            width: Double(chartWidth - Self.leadingInset), labelWidth: Double(valueRoom.width), referenceWidth: 0,
            gap: Double(Self.valueGap), endAllowance: Double(Self.endAllowance)
        )
    }

    /// The plot's margins: the steps axis on the left, the times below, the dashed line's value on the right (beside the end),
    /// or only the end's ring there (the value over the end).
    private var insets: ChartInsets {
        let trailing: CGFloat
        if projection == nil {
            trailing = 50
        } else if let fit {
            trailing = fit.placement == .beside ? Self.valueGap + CGFloat(fit.labelRoom) : Self.endAllowance
        } else {
            trailing = projectionRoom
        }
        return ChartInsets(leading: Self.leadingInset, trailing: trailing, top: 18, bottom: 24)
    }

    /// The value is on a line of its own over the dashed line's end.
    private var valueIsAbove: Bool {
        fit?.placement == .above
    }

    var body: some View {
        if let first = actual.first, let last = actual.last {
            VStack(alignment: .leading, spacing: 0) {
                if let steps = projection?.last?.steps, valueIsAbove {
                    value(Int(steps.rounded()))
                        .frame(maxWidth: .infinity, alignment: .trailing)
                        .padding(.bottom, 2)
                        .inkSetDown(.projectionMarks)
                        .accessibilityHidden(true)
                } else if projection?.last != nil {
                    // The margin note repeats the legend's "At today's pace" by the dashed line's end (D-UI-14; hidden from
                    // VoiceOver). Printed, as Chinese is, the note would be the legend's words a second time: not drawn in Chinese.
                    ChartNoteRow(note: Text("detail.legend.atPace"), trailingInset: insets.trailing, repeatsLabelInChinese: true)
                }
                plot(start: first.at, now: last)
                    .frame(height: 160)
                    .accessibilityElement(children: .ignore)
                    .accessibilityLabel(Text("detail.road.chart.a11y"))
                    .chartScrubbing(points: scrubPoints(start: first.at, now: last), insets: insets, summary: spokenValue(now: last))
            }
            .background(alignment: .topLeading) { measurer }
            .onGeometryChange(for: CGFloat.self) { proxy in
                proxy.size.width
            } action: { width in
                if chartWidth != width { chartWidth = width }
            }
            .inkWritesOnce(at: "detail.road.chart", data: MotionFingerprint.of(first.at, projection != nil))
        }
    }

    /// "~9,100" in the value face, pen blue, at its own width.
    private func value(_ steps: Int) -> some View {
        Text("detail.road.about \(Text(steps, format: .number))")
            .notebookText(.factValue, color: NotebookColor.pen)
            .fixedSize()
    }

    /// The dashed line's value and the five-digit reference, drawn unseen for their size (the wider and taller of the two).
    @ViewBuilder
    private var measurer: some View {
        if let steps = projection?.last?.steps {
            ZStack(alignment: .topLeading) {
                value(Int(steps.rounded()))
                value(ProjectionLabelFit.referenceSteps)
            }
            .fixedSize()
            .hidden()
            .allowsHitTesting(false)
            .accessibilityHidden(true)
            .onGeometryChange(for: CGSize.self) { proxy in
                proxy.size
            } action: { size in
                if valueRoom != size { valueRoom = size }
            }
        }
    }

    /// The steps the line reaches now and, with a projection, where the dashed line ends ("5,935 steps by 12:24 PM; about 9,100
    /// by 4:54 AM at today's pace"): the chart's two pen values with their times.
    private func spokenValue(now: StepsCurve.Point) -> Text {
        let time: Text = ReadoutText.time(now.at)
        let stepsSoFar: Text = ReadoutText.steps(Int(now.steps.rounded()))
        guard let end = projection?.last else {
            return Text("detail.road.chart.a11yValue \(stepsSoFar) \(time)")
        }
        let projected: Text = Text(Int(end.steps.rounded()), format: .number)
        let endTime: Text = ReadoutText.time(end.at)
        return Text("detail.road.chart.a11yValue.pace \(stepsSoFar) \(time) \(projected) \(endTime)")
    }

    /// The chart's two scales (time across, steps up), and where its time axis ends.
    private func scales(start: Date, now: StepsCurve.Point) -> (end: Date, x: ChartScale.Linear, y: ChartScale.Linear) {
        let end: Date = max(projection?.last?.at ?? now.at, start.addingTimeInterval(3_600))
        let xScale = ChartScale.Linear(domain: start.timeIntervalSinceReferenceDate...end.timeIntervalSinceReferenceDate, range: 0...1)
        let top: Double = max(stepCap, projection?.last?.steps ?? 0, now.steps) * 1.05
        let yScale = ChartScale.Linear(domain: 0...top, range: 0...1, flipped: true)
        return (end, xScale, yScale)
    }

    /// The points a finger can read: the day's steps so far, each at its time ("5,935 steps · 12:24 PM").
    private func scrubPoints(start: Date, now: StepsCurve.Point) -> [ChartScrubPoint] {
        let scale = scales(start: start, now: now)
        return actual.map { point in
            let marker = ChartPoint(x: scale.x.position(of: point.at.timeIntervalSinceReferenceDate), y: scale.y.position(of: point.steps))
            let amount: Text = ReadoutText.steps(Int(point.steps.rounded()))
            return ChartScrubPoint(marker: marker, readout: Text("detail.scrub.line \(amount) \(ReadoutText.time(point.at))"))
        }
    }

    private func plot(start: Date, now: StepsCurve.Point) -> some View {
        let scale = scales(start: start, now: now)
        let end: Date = scale.end
        let xScale: ChartScale.Linear = scale.x
        let top: Double = scale.y.domain.upperBound
        let yScale: ChartScale.Linear = scale.y
        let map: (StepsCurve.Point) -> ChartPoint = { point in
            ChartPoint(x: xScale.position(of: point.at.timeIntervalSinceReferenceDate), y: yScale.position(of: point.steps))
        }
        let actualPoints: [ChartPoint] = actual.map(map)
        let projected: [ChartPoint] = (projection ?? []).map(map)
        let ticks: [Double] = ChartScale.ticks(in: 0...top, count: 2)
        return ZStack {
            ChartArea(points: actualPoints, insets: insets)
                .fill(NotebookColor.penWash.color)
                .inkSetDown(.wash)
            ChartGrid(ticks: ticks.map { yScale.position(of: $0) }, insets: insets)
            HandDrawnLine(points: projected, insets: insets, smooth: false, seed: 22)
                .inkStroke(NotebookColor.pen.color, style: StrokeStyle(lineWidth: 1.5, dash: [3, 3]), beat: .projection)
            HandDrawnLine(points: actualPoints, insets: insets, smooth: false, seed: 21)
                .inkStroke(NotebookColor.ink.color, style: StrokeStyle(lineWidth: 1.8, lineCap: .round, lineJoin: .round))
            ChartEndDot(point: actualPoints.last, insets: insets)
            if let projectedEnd = projected.last {
                ChartDots(points: [projectedEnd], radius: 3, insets: insets)
                    .fill(NotebookColor.piece.color)
                    .inkSetDown(.projectionMarks)
                ChartDots(points: [projectedEnd], radius: 3, insets: insets)
                    .stroke(NotebookColor.pen.color, lineWidth: 1.5)
                    .inkSetDown(.projectionMarks)
            }
            ChartLabels(labels: tickLabels(ticks, scale: yScale) + timeLabels(start: start, now: now.at, end: end, xScale: xScale),
                        insets: insets, style: .stamp)
            ChartLabels(labels: valueLabels(actualPoints.last, projectedEnd: projected.last), insets: insets, style: .factValue,
                        color: NotebookColor.pen)
                .inkSetDown(.projectionMarks)
        }
    }

    private func tickLabels(_ ticks: [Double], scale: ChartScale.Linear) -> [ChartLabel] {
        ticks.map { tick in
            ChartLabel(text: Text(Int(tick.rounded()), format: .number.notation(.compactName)),
                       at: ChartPoint(x: 0, y: scale.position(of: tick)), anchor: .trailing, dx: -7)
        }
    }

    private func timeLabels(start: Date, now: Date, end: Date, xScale: ChartScale.Linear) -> [ChartLabel] {
        var labels: [ChartLabel] = [ChartLabel(text: ReadoutText.time(start), at: ChartPoint(x: 0, y: 1), anchor: .topLeading, dy: 8)]
        let nowX: Double = xScale.position(of: now.timeIntervalSinceReferenceDate)
        // A time label is about a quarter of the plot wide: "now" is labelled only where it clears the start and end labels
        // (at 0.2 it ran into the start label, Mac close-out of 26 October 2026, `detail-road_en_light_default.png`).
        if nowX > 0.4 && nowX < 0.6 {
            labels.append(ChartLabel(text: ReadoutText.time(now), at: ChartPoint(x: nowX, y: 1), anchor: .top, dy: 8))
        }
        if projection != nil || nowX >= 0.6 {
            labels.append(ChartLabel(text: ReadoutText.time(end), at: ChartPoint(x: 1, y: 1), anchor: .topTrailing, dy: 8))
        }
        return labels
    }

    private func valueLabels(_ nowPoint: ChartPoint?, projectedEnd: ChartPoint?) -> [ChartLabel] {
        var labels: [ChartLabel] = []
        if let nowPoint, let steps = actual.last?.steps {
            labels.append(ChartLabel(text: Text(Int(steps.rounded()), format: .number), at: nowPoint,
                                     anchor: nowPoint.x < 0.2 ? .bottomLeading : .bottomTrailing, dx: nowPoint.x < 0.2 ? 8 : -8, dy: -6))
        }
        if let projectedEnd, let steps = projection?.last?.steps, !valueIsAbove {
            labels.append(ChartLabel(
                text: Text("detail.road.about \(Text(Int(steps.rounded()), format: .number))"), at: projectedEnd, anchor: .leading,
                dx: Self.valueGap
            ))
        }
        return labels
    }
}

// MARK: - 预报记分卡

/// 记分卡的横条（样稿 `.bars`）：这份预报的命中率与两个基线（总说「cloudy」、照搬上一段），每行一个词、一条墨条、一个百分数。
struct AccuracyBars: View {
    struct Row {
        let label: Text
        let rate: Double
        let isForecast: Bool
    }

    let rows: [Row]

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            ForEach(rows.indices, id: \.self) { index in
                AccuracyBarRow(row: rows[index])
            }
        }
    }
}

private struct AccuracyBarRow: View {
    let row: AccuracyBars.Row

    @ScaledMetric(relativeTo: .footnote) private var labelWidth: CGFloat = 112

    var body: some View {
        ViewThatFits(in: .horizontal) {
            HStack(alignment: .center, spacing: 10) {
                label
                    .frame(width: labelWidth, alignment: .leading)
                bar
                percent
            }
            VStack(alignment: .leading, spacing: 4) {
                label
                HStack(spacing: 10) {
                    bar
                    percent
                }
            }
        }
        .accessibilityElement(children: .combine)
    }

    private var label: some View {
        row.label
            .notebookText(.fine, color: row.isForecast ? NotebookColor.ink : NotebookColor.ink2)
            .fixedSize(horizontal: false, vertical: true)
    }

    private var bar: some View {
        GeometryReader { geometry in
            ZStack(alignment: .leading) {
                Rectangle()
                    .fill(NotebookColor.grid.color)
                Rectangle()
                    .fill(row.isForecast ? NotebookColor.ink.color : NotebookColor.ink3.color)
                    .frame(width: geometry.size.width * CGFloat(min(max(row.rate, 0), 1)))
            }
        }
        .frame(height: 6)
        .accessibilityHidden(true)
    }

    private var percent: some View {
        Text(row.rate, format: .percent.precision(.fractionLength(0)))
            .notebookText(.factValue)
            .fixedSize()
    }
}
