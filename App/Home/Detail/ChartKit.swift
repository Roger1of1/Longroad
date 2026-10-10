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

/// 折线（`smooth` 时按样稿的 Catmull-Rom 换三次曲线，过每个点）。
struct ChartLine: Shape {
    let points: [ChartPoint]
    let insets: ChartInsets
    var smooth: Bool = true

    nonisolated func path(in rect: CGRect) -> Path {
        var path = Path()
        let mapped: [CGPoint] = points.map { insets.point($0, in: rect) }
        guard let first = mapped.first else { return path }
        path.move(to: first)
        guard mapped.count > 1 else { return path }
        for index in 0..<(mapped.count - 1) {
            let p1: CGPoint = mapped[index]
            let p2: CGPoint = mapped[index + 1]
            if smooth {
                let p0: CGPoint = index > 0 ? mapped[index - 1] : p1
                let p3: CGPoint = index + 2 < mapped.count ? mapped[index + 2] : p2
                let control1 = CGPoint(x: p1.x + (p2.x - p0.x) / 6, y: p1.y + (p2.y - p0.y) / 6)
                let control2 = CGPoint(x: p2.x - (p3.x - p1.x) / 6, y: p2.y - (p3.y - p1.y) / 6)
                path.addCurve(to: p2, control1: control1, control2: control2)
            } else {
                path.addLine(to: p2)
            }
        }
        return path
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

/// 一条竖线（x 是比例；从 `top` 到 `bottom`，比例，可以伸出画图区）。
struct ChartVLine: Shape {
    let x: Double
    let top: Double
    let bottom: Double
    let insets: ChartInsets

    nonisolated func path(in rect: CGRect) -> Path {
        var path = Path()
        path.move(to: insets.point(ChartPoint(x: x, y: top), in: rect))
        path.addLine(to: insets.point(ChartPoint(x: x, y: bottom), in: rect))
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
