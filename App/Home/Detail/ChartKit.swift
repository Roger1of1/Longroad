import SwiftUI

// 详情页小图的画法（样稿 field-notebook 的 `.chart`：印刷的数据、钢笔蓝的标记；D-UI-9）：几个只读 `let` 的形状 + 定位轴标的小视图。
// 点一律是画图区里的比例（x 从左 0 到右 1，y 从上 0 到下 1；纵轴换算用 `ChartScale.Linear(…, flipped: true)`），形状按框扣掉边距
// （`ChartInsets`）再换成点。形状的 `path(in:)` 是 nonisolated 的，只读本身的 `let`。

/// 画图区里的一个点（比例）。
struct ChartPoint: Equatable, Sendable {
    let x: Double
    let y: Double
}

/// 画图区四边留给轴标的边距（点）。
struct ChartInsets: Equatable, Sendable {
    let leading: CGFloat
    let trailing: CGFloat
    let top: CGFloat
    let bottom: CGFloat

    static let zero = ChartInsets(leading: 0, trailing: 0, top: 0, bottom: 0)

    /// 框 → 画图区。
    func plot(in rect: CGRect) -> CGRect {
        CGRect(
            x: rect.minX + leading,
            y: rect.minY + top,
            width: max(0, rect.width - leading - trailing),
            height: max(0, rect.height - top - bottom)
        )
    }

    /// 比例点 → 框里的点。
    func point(_ point: ChartPoint, in rect: CGRect) -> CGPoint {
        let plot: CGRect = plot(in: rect)
        return CGPoint(x: plot.minX + CGFloat(point.x) * plot.width, y: plot.minY + CGFloat(point.y) * plot.height)
    }
}

/// A chart line drawn by hand (D-UI-14 item 3, "pencil-like charts"; it replaces the plotted `ChartLine`): the curve through the
/// points, as the mock draws it (Catmull-Rom as cubic Béziers through every point, or straight segments when `smooth` is false),
/// traced with a small sideways wobble so the line reads as pencil on paper rather than a plotter's curve.
///
/// - Same data, same scales: the points are the chart's proportional points mapped through its insets, and the stroke leaves the
///   curve by at most `amplitude` points (0 draws the plain curve). The wobble fades out over the first and last few points of
///   length, so the line starts and ends exactly on its first and last points (where the end dot sits).
/// - Deterministic: the wobble is a sum of three sines along the curve's length, with phases from `seed` (`HandDrawnStroke`).
///   The same points, size and seed draw the same path in every frame and every run: no random numbers, no `Hasher`.
/// - Stroke it with round caps and joins (a dash style for projections). Give two lines on one chart different seeds.
struct HandDrawnLine: Shape {
    let points: [ChartPoint]
    let insets: ChartInsets
    var smooth: Bool = true
    /// Picks the wobble; a different seed draws a different hand.
    var seed: UInt64 = 1
    /// The largest sideways wobble, in points.
    var amplitude: CGFloat = 0.7

    nonisolated func path(in rect: CGRect) -> Path {
        let mapped: [CGPoint] = points.map { insets.point($0, in: rect) }
        let samples: [CGPoint] = HandDrawnStroke.samples(along: mapped, smooth: smooth)
        let wobbled: [CGPoint] = HandDrawnStroke.wobble(samples, seed: seed, amplitude: amplitude)
        return HandDrawnStroke.path(through: wobbled)
    }
}

/// The geometry behind `HandDrawnLine`: sample the curve through the points, push each sample sideways by a seeded wobble, and
/// join the samples with quadratic curves through their midpoints. Pure functions of their arguments.
enum HandDrawnStroke {
    /// Distance between samples along the curve, in points.
    static let step: CGFloat = 2.5
    /// Length over which the wobble fades in at the start and out at the end, in points.
    static let fade: CGFloat = 6
    /// Wavelengths of the three sines (points) and their shares of the amplitude.
    static let waves: [(length: CGFloat, share: CGFloat)] = [(31, 0.55), (13, 0.3), (5.3, 0.15)]

    /// Points along the curve through `points`, about `step` apart, starting and ending on the first and last point.
    static func samples(along points: [CGPoint], smooth: Bool) -> [CGPoint] {
        guard points.count > 1 else { return points }
        var samples: [CGPoint] = [points[0]]
        for index in 0..<(points.count - 1) {
            let p1: CGPoint = points[index]
            let p2: CGPoint = points[index + 1]
            let chord: CGFloat = hypot(p2.x - p1.x, p2.y - p1.y)
            let count: Int = max(1, Int((chord / step).rounded(.up)))
            if smooth {
                // Catmull-Rom as cubic Béziers (the mock's smoothing): each segment's control points from its neighbours.
                let p0: CGPoint = index > 0 ? points[index - 1] : p1
                let p3: CGPoint = index + 2 < points.count ? points[index + 2] : p2
                let c1 = CGPoint(x: p1.x + (p2.x - p0.x) / 6, y: p1.y + (p2.y - p0.y) / 6)
                let c2 = CGPoint(x: p2.x - (p3.x - p1.x) / 6, y: p2.y - (p3.y - p1.y) / 6)
                for k in 1...count {
                    samples.append(cubic(p1, c1, c2, p2, t: CGFloat(k) / CGFloat(count)))
                }
            } else {
                for k in 1...count {
                    let t: CGFloat = CGFloat(k) / CGFloat(count)
                    samples.append(CGPoint(x: p1.x + (p2.x - p1.x) * t, y: p1.y + (p2.y - p1.y) * t))
                }
            }
        }
        return samples
    }

    /// Each sample moved along the curve's normal by the wobble at its distance along the curve.
    static func wobble(_ samples: [CGPoint], seed: UInt64, amplitude: CGFloat) -> [CGPoint] {
        guard samples.count > 2, amplitude > 0 else { return samples }
        var lengths: [CGFloat] = [0]
        for index in 1..<samples.count {
            let previous: CGPoint = samples[index - 1]
            lengths.append(lengths[index - 1] + hypot(samples[index].x - previous.x, samples[index].y - previous.y))
        }
        let total: CGFloat = lengths[lengths.count - 1]
        guard total > 0 else { return samples }
        let phases: [CGFloat] = waves.indices.map { index in CGFloat(unit(seed: seed, index: index) + 1) * .pi }
        var moved: [CGPoint] = []
        moved.reserveCapacity(samples.count)
        for index in samples.indices {
            let before: CGPoint = samples[max(index - 1, 0)]
            let after: CGPoint = samples[min(index + 1, samples.count - 1)]
            let dx: CGFloat = after.x - before.x
            let dy: CGFloat = after.y - before.y
            let norm: CGFloat = hypot(dx, dy)
            guard norm > 0 else {
                moved.append(samples[index])
                continue
            }
            let s: CGFloat = lengths[index]
            let envelope: CGFloat = min(1, s / fade, (total - s) / fade)
            var offset: CGFloat = 0
            for (wave, phase) in zip(waves, phases) {
                offset += wave.share * sin(2 * .pi * s / wave.length + phase)
            }
            offset *= amplitude * max(envelope, 0)
            moved.append(CGPoint(x: samples[index].x - dy / norm * offset, y: samples[index].y + dx / norm * offset))
        }
        return moved
    }

    /// A smooth path through `points`: quadratic curves through the midpoints, from the first point to the last.
    static func path(through points: [CGPoint]) -> Path {
        var path = Path()
        guard let first = points.first else { return path }
        path.move(to: first)
        guard points.count > 2 else {
            if points.count == 2 { path.addLine(to: points[1]) }
            return path
        }
        for index in 1..<(points.count - 1) {
            let control: CGPoint = points[index]
            let next: CGPoint = points[index + 1]
            let end: CGPoint = index == points.count - 2 ? next : CGPoint(x: (control.x + next.x) / 2, y: (control.y + next.y) / 2)
            path.addQuadCurve(to: end, control: control)
        }
        return path
    }

    /// A number in [−1, 1] from `seed` and `index` (SplitMix64): the same arguments give the same number on every run.
    static func unit(seed: UInt64, index: Int) -> Double {
        var z: UInt64 = seed &+ UInt64(truncatingIfNeeded: index + 1) &* 0x9E37_79B9_7F4A_7C15
        z = (z ^ (z >> 30)) &* 0xBF58_476D_1CE4_E5B9
        z = (z ^ (z >> 27)) &* 0x94D0_49BB_1331_11EB
        z ^= z >> 31
        return Double(z >> 11) / Double(UInt64(1) << 53) * 2 - 1
    }

    private static func cubic(_ p0: CGPoint, _ c1: CGPoint, _ c2: CGPoint, _ p3: CGPoint, t: CGFloat) -> CGPoint {
        let u: CGFloat = 1 - t
        let a: CGFloat = u * u * u
        let b: CGFloat = 3 * u * u * t
        let c: CGFloat = 3 * u * t * t
        let d: CGFloat = t * t * t
        return CGPoint(x: a * p0.x + b * c1.x + c * c2.x + d * p3.x, y: a * p0.y + b * c1.y + c * c2.y + d * p3.y)
    }
}

/// 折线下面的面积（到画图区底边）。
struct ChartArea: Shape {
    let points: [ChartPoint]
    let insets: ChartInsets

    nonisolated func path(in rect: CGRect) -> Path {
        var path = Path()
        guard let first = points.first, let last = points.last else { return path }
        path.move(to: insets.point(first, in: rect))
        for point in points.dropFirst() {
            path.addLine(to: insets.point(point, in: rect))
        }
        path.addLine(to: insets.point(ChartPoint(x: last.x, y: 1), in: rect))
        path.addLine(to: insets.point(ChartPoint(x: first.x, y: 1), in: rect))
        path.closeSubpath()
        return path
    }
}

/// 带（上沿从左到右、下沿从右到左围成一块）。
struct ChartBand: Shape {
    let upper: [ChartPoint]
    let lower: [ChartPoint]
    let insets: ChartInsets

    nonisolated func path(in rect: CGRect) -> Path {
        var path = Path()
        let outline: [CGPoint] = (upper + lower.reversed()).map { insets.point($0, in: rect) }
        guard let first = outline.first, outline.count > 2 else { return path }
        path.move(to: first)
        for point in outline.dropFirst() {
            path.addLine(to: point)
        }
        path.closeSubpath()
        return path
    }
}

/// 一组圆点。
struct ChartDots: Shape {
    let points: [ChartPoint]
    let radius: CGFloat
    let insets: ChartInsets

    nonisolated func path(in rect: CGRect) -> Path {
        var path = Path()
        for point in points {
            let center: CGPoint = insets.point(point, in: rect)
            path.addEllipse(in: CGRect(x: center.x - radius, y: center.y - radius, width: 2 * radius, height: 2 * radius))
        }
        return path
    }
}

/// 一条横线（y 是比例；横跨画图区）。
struct ChartHLine: Shape {
    let y: Double
    var insets: ChartInsets = .zero

    nonisolated func path(in rect: CGRect) -> Path {
        var path = Path()
        path.move(to: insets.point(ChartPoint(x: 0, y: y), in: rect))
        path.addLine(to: insets.point(ChartPoint(x: 1, y: y), in: rect))
        return path
    }
}

/// 一块矩形（比例）。
struct ChartBlock: Shape {
    let x0: Double
    let x1: Double
    let y0: Double
    let y1: Double
    let insets: ChartInsets

    nonisolated func path(in rect: CGRect) -> Path {
        let topLeft: CGPoint = insets.point(ChartPoint(x: x0, y: y0), in: rect)
        let bottomRight: CGPoint = insets.point(ChartPoint(x: x1, y: y1), in: rect)
        return Path(CGRect(x: topLeft.x, y: topLeft.y, width: max(0, bottomRight.x - topLeft.x), height: max(0, bottomRight.y - topLeft.y)))
    }
}

/// 图上的一个字：钉在画图区的一个比例点上，按 `anchor` 对齐（`.trailing` = 字的右边中点钉在那一点；`.bottomLeading` = 左下角）。
struct ChartLabel {
    let text: Text
    let at: ChartPoint
    let anchor: Alignment
    /// 钉点之外再挪几点（轴标离轴 7 点、标签离点 9 点）。
    var dx: CGFloat = 0
    var dy: CGFloat = 0
}

/// 一组图上的字（读屏不读：图的意思由图下的事实与图例说）。
struct ChartLabels: View {
    let labels: [ChartLabel]
    let insets: ChartInsets
    let style: NotebookTextStyle
    var color: NotebookColor? = nil

    var body: some View {
        GeometryReader { geometry in
            let rect = CGRect(origin: .zero, size: geometry.size)
            ForEach(labels.indices, id: \.self) { index in
                let label: ChartLabel = labels[index]
                let point: CGPoint = insets.point(label.at, in: rect)
                label.text
                    .notebookText(style, color: color)
                    .fixedSize()
                    .frame(width: 0, height: 0, alignment: label.anchor)
                    .position(x: point.x + label.dx, y: point.y + label.dy)
            }
        }
        .accessibilityHidden(true)
    }
}

/// 斜线阴影的带（平常范围、可能的区间）：垫 `wash-band`，上面斜线。
struct HatchedBand<S: Shape>: View {
    let shape: S

    var body: some View {
        ZStack {
            shape.fill(NotebookColor.washBand.color)
            HatchLines()
                .fill(NotebookColor.hatch.color)
                .clipShape(shape)
        }
    }
}
