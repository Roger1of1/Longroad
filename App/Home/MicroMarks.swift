import AppPresentation
import SceneEngine
import SwiftUI

// 读数条目的微缩图（样稿 `markRange`、`markStrip`、`markRoad`，56 × 12；D-UI-9「微缩图就是详情页图表的缩影」）: since D-UI-14
// (26 October 2026) the four entries live in Home's Notes section as full entries again, so slope and weather draw their range
// mark and strip there (the compact lines of 23 October had dropped them). 只画、读屏不读：
// 条目的那一句与量值行已经说了数（`ReadoutMeasure` 把这一栏藏起来）。几何按样稿的 56 格：左右各留 3，中间 50 是值域；
// 底线在正中，带高 5，点半径 3.2。形状的 `path(in:)` 是 nonisolated 的，只读本身的 `let`（同 `App/Notebook/` 的写法）。

/// 值在微缩图里的横坐标：x = 3/56 宽 + 值域里的比例 × 50/56 宽（`ChartScale.Linear`，值域退化时落在正中）。
func microMarkX(_ value: Double, domain: ClosedRange<Double>, in rect: CGRect) -> CGFloat {
    let width: Double = Double(rect.width)
    let scale = ChartScale.Linear(domain: domain, range: (width * 3 / 56)...(width * 53 / 56))
    return rect.minX + CGFloat(scale.position(of: value))
}

/// 范围刻度（坡度的「usual 41–55」、身体年龄的「range 35–39」）：印刷的底线、平常范围的带、可选的参照竖虚线（身体年龄的实际年龄）、
/// 钢笔蓝的点（纸色描边，压在带上也看得清）。
struct RangeMicroMark: View {
    let domain: ClosedRange<Double>
    let band: ClosedRange<Double>?
    let value: Double?
    let reference: Double?

    var body: some View {
        ZStack {
            MicroBaseline()
                .stroke(NotebookColor.rule.color, lineWidth: 1)
            if let band {
                MicroBand(domain: domain, band: band)
                    .fill(NotebookColor.markBand.color)
            }
            if let reference {
                MicroTick(domain: domain, value: reference)
                    .stroke(NotebookColor.ink3.color, style: StrokeStyle(lineWidth: 1, dash: [1.5, 1.5]))
            }
            if let value {
                MicroDot(domain: domain, value: value, radius: 3.2)
                    .fill(NotebookColor.pen.color)
                MicroDot(domain: domain, value: value, radius: 3.2)
                    .stroke(NotebookColor.paper.color, lineWidth: 1.5)
            }
        }
    }
}

/// 天气色条（样稿 `markStrip`）：从此刻到右端，按天气分段的色块，此刻一道墨色竖线。
struct StripMicroMark: View {
    let segments: [StripSegment]

    var body: some View {
        ZStack {
            ForEach(segments.indices, id: \.self) { index in
                MicroStripBlock(lower: segments[index].lower, upper: segments[index].upper)
                    .fill(WeatherWash.color(segments[index].weather))
            }
            MicroTick(domain: 0...1, value: 0)
                .stroke(NotebookColor.ink.color, lineWidth: 1)
        }
    }
}

/// 天气色条的一段（首页的色条与详情页的「Rest of today」条）：在 [0, 1]（此刻到右端）里的起止比例与天气。
struct StripSegment: Equatable {
    let lower: Double
    let upper: Double
    let weather: Weather

    /// 天气读数的色条 → 比例段（右端不晚于此刻的、零长的段去掉）。
    static func make(_ readout: WeatherReadout, now: Date) -> [StripSegment] {
        let total: Double = readout.stripEnd.timeIntervalSince(now)
        guard total > 0 else { return [] }
        return readout.strip.compactMap { span in
            let end: Date = span.end ?? readout.stripEnd
            let lower: Double = max(0, span.start.timeIntervalSince(now) / total)
            let upper: Double = min(1, end.timeIntervalSince(now) / total)
            return upper > lower ? StripSegment(lower: lower, upper: upper, weather: span.weather) : nil
        }
    }
}

/// 今天的路：走过的一段是实线（墨）、余下是虚线（ink-3），钢笔蓝的点停在此刻的位置（样稿 `markRoad`：虚线是余下的路，不是投影）。
struct RoadMicroMark: View {
    let position: Double

    var body: some View {
        ZStack {
            MicroSegment(lower: 0, upper: position)
                .stroke(NotebookColor.ink.color, style: StrokeStyle(lineWidth: 2, lineCap: .round))
            MicroSegment(lower: min(1, position + 0.08), upper: 1)
                .stroke(NotebookColor.ink3.color, style: StrokeStyle(lineWidth: 1.5, dash: [2.5, 3]))
            MicroDot(domain: 0...1, value: position, radius: 3.2)
                .fill(NotebookColor.pen.color)
            MicroDot(domain: 0...1, value: position, radius: 3.2)
                .stroke(NotebookColor.paper.color, lineWidth: 1.5)
        }
    }
}

/// 数据色块的颜色（取自画面：晴 = 杏、多云 = 淡紫、雨 = 灰蓝）。
enum WeatherWash {
    static func color(_ weather: Weather) -> Color {
        switch weather {
        case .clear: NotebookColor.washClear.color
        case .cloudy: NotebookColor.washCloud.color
        case .rain: NotebookColor.washRain.color
        }
    }
}

// MARK: - 形状

/// 底线：框正中、左右各留 1。
struct MicroBaseline: Shape {
    nonisolated func path(in rect: CGRect) -> Path {
        var path = Path()
        path.move(to: CGPoint(x: rect.minX + 1, y: rect.midY))
        path.addLine(to: CGPoint(x: rect.maxX - 1, y: rect.midY))
        return path
    }
}

/// 带：值域里 `band` 那一段，高 5、居中。
struct MicroBand: Shape {
    let domain: ClosedRange<Double>
    let band: ClosedRange<Double>

    nonisolated func path(in rect: CGRect) -> Path {
        let left: CGFloat = microMarkX(band.lowerBound, domain: domain, in: rect)
        let right: CGFloat = microMarkX(band.upperBound, domain: domain, in: rect)
        let height: CGFloat = min(5, rect.height)
        return Path(CGRect(x: left, y: rect.midY - height / 2, width: max(0, right - left), height: height))
    }
}

/// 竖线：值域里 `value` 处，上下各留 0.5。
struct MicroTick: Shape {
    let domain: ClosedRange<Double>
    let value: Double

    nonisolated func path(in rect: CGRect) -> Path {
        let x: CGFloat = microMarkX(value, domain: domain, in: rect)
        var path = Path()
        path.move(to: CGPoint(x: x, y: rect.minY + 0.5))
        path.addLine(to: CGPoint(x: x, y: rect.maxY - 0.5))
        return path
    }
}

/// 点：值域里 `value` 处、框正中的圆。
struct MicroDot: Shape {
    let domain: ClosedRange<Double>
    let value: Double
    let radius: CGFloat

    nonisolated func path(in rect: CGRect) -> Path {
        let x: CGFloat = microMarkX(value, domain: domain, in: rect)
        return Path(ellipseIn: CGRect(x: x - radius, y: rect.midY - radius, width: radius * 2, height: radius * 2))
    }
}

/// 色条的一块：[0, 1] 里 `lower` 到 `upper` 那一段，高 5、居中。
struct MicroStripBlock: Shape {
    let lower: Double
    let upper: Double

    nonisolated func path(in rect: CGRect) -> Path {
        let left: CGFloat = microMarkX(lower, domain: 0...1, in: rect)
        let right: CGFloat = microMarkX(upper, domain: 0...1, in: rect)
        let height: CGFloat = min(5, rect.height)
        return Path(CGRect(x: left, y: rect.midY - height / 2, width: max(0, right - left), height: height))
    }
}

/// 横线：[0, 1] 里 `lower` 到 `upper` 那一段，框正中。
struct MicroSegment: Shape {
    let lower: Double
    let upper: Double

    nonisolated func path(in rect: CGRect) -> Path {
        var path = Path()
        guard upper > lower else { return path }
        path.move(to: CGPoint(x: microMarkX(lower, domain: 0...1, in: rect), y: rect.midY))
        path.addLine(to: CGPoint(x: microMarkX(upper, domain: 0...1, in: rect), y: rect.midY))
        return path
    }
}

#if DEBUG
/// 预览：四种微缩图（范围刻度、天气色条、身体年龄带参照、今天的路）；浅色与深色各一份。
private struct MicroMarksPreview: View {
    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            RangeMicroMark(domain: 34...62, band: 41...55, value: 46, reference: nil)
                .frame(width: 56, height: 12)
            StripMicroMark(segments: [
                StripSegment(lower: 0, upper: 0.52, weather: .clear), StripSegment(lower: 0.52, upper: 1, weather: .cloudy),
            ])
            .frame(width: 56, height: 12)
            RangeMicroMark(domain: 30...46, band: 35...39, value: 37, reference: 40)
                .frame(width: 56, height: 12)
            RoadMicroMark(position: 0.62)
                .frame(width: 56, height: 12)
        }
        .padding(24)
        .notebookPage()
    }
}

#Preview("Micro marks, light") {
    MicroMarksPreview()
}

#Preview("Micro marks, dark") {
    MicroMarksPreview()
        .preferredColorScheme(.dark)
}
#endif
