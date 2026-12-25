import AppPresentation
import SwiftUI

// 会话条目的三种计时形状（A2：计时只画形状、不出数字；样稿 focus-and-feeling 的 `pageTimer`、`roadTimer`、`trailTimer`）。
// 都随这一段过去的时间填满（`FocusPanelState.fraction(of:at:)`，0…1）：读段一页横线按阅读顺序写满、走动段「今天的路」的标记往书那头挪、
// 运动的小径没有终点。The shape is the progress: since 28 November 2026 (Roger, the UI text audit's L13) the words「Just started /
// Halfway through / Almost done」are no longer printed under it; `SessionProgressShape` makes the shape one VoiceOver element that
// says them, so the shapes here carry no accessibility of their own.
// 几何按样稿的 viewBox（读段 270 × 62、走动 270 × 26、运动 270 × 40）等比缩放到条目的宽；形状的 `path(in:)` 是 nonisolated 的，
// 只读本身的 `let`（同 `App/Notebook/` 的写法）。
// They are always on a card (D-UI-15 v3: the verdict card, or its own on the locked Home; the scene Home's foot card, 25 December
// 2026), so they take the card's white where they cut a hole (the page's fill, the marker's ring), not the pad's colour.

/// 读段：一页印好的纸（右上角折一个角），四条横线，「字」随时间写满，钢笔光标停在写到的地方（`ReadingPage`）。The page is
/// the card's white inside its printed outline, drawn on the card rather than as a block of pad colour on it.
struct PageTimer: View {
    let fraction: Double

    var body: some View {
        let fill: ReadingPage.Fill = ReadingPage.fill(fraction)
        ZStack {
            PageOutline()
                .fill(NotebookColor.piece.color)
            PageOutline()
                .stroke(NotebookColor.rule.color, lineWidth: 1)
            PageFold()
                .stroke(NotebookColor.rule.color, lineWidth: 1)
            PageRules()
                .stroke(NotebookColor.rule.color, lineWidth: 1)
            PageWords(words: fill.words)
                .fill(NotebookColor.ink2.color.opacity(0.5))
            PageCaret(line: fill.caretLine, x: fill.caretX)
                .stroke(NotebookColor.pen.color, style: StrokeStyle(lineWidth: 1.5, lineCap: .round))
        }
        .aspectRatio(CGFloat(ReadingPage.width / ReadingPage.height), contentMode: .fit)
    }
}

/// 读段的格 → 视图的缩放（等比，按宽）。
private func pageScale(_ rect: CGRect) -> CGFloat {
    rect.width / CGFloat(ReadingPage.width)
}

/// 读段的格 → 视图：先等比缩放，再挪到框的左上角。
private func pageTransform(_ rect: CGRect) -> CGAffineTransform {
    let scale: CGFloat = pageScale(rect)
    return CGAffineTransform(a: scale, b: 0, c: 0, d: scale, tx: rect.minX, ty: rect.minY)
}

/// 纸的外框：右上角切掉 12.5 的折角。
struct PageOutline: Shape {
    nonisolated func path(in rect: CGRect) -> Path {
        let width: CGFloat = CGFloat(ReadingPage.width)
        let height: CGFloat = CGFloat(ReadingPage.height)
        var path = Path()
        path.move(to: CGPoint(x: 0.5, y: 0.5))
        path.addLine(to: CGPoint(x: width - 12.5, y: 0.5))
        path.addLine(to: CGPoint(x: width - 0.5, y: 12.5))
        path.addLine(to: CGPoint(x: width - 0.5, y: height - 0.5))
        path.addLine(to: CGPoint(x: 0.5, y: height - 0.5))
        path.closeSubpath()
        return path.applying(pageTransform(rect))
    }
}

/// 折角的那一笔。
struct PageFold: Shape {
    nonisolated func path(in rect: CGRect) -> Path {
        let width: CGFloat = CGFloat(ReadingPage.width)
        var path = Path()
        path.move(to: CGPoint(x: width - 12.5, y: 0.5))
        path.addLine(to: CGPoint(x: width - 12.5, y: 12.5))
        path.addLine(to: CGPoint(x: width - 0.5, y: 12.5))
        return path.applying(pageTransform(rect))
    }
}

/// 四条横线（左右各留 `ReadingPage.padding`）。
struct PageRules: Shape {
    nonisolated func path(in rect: CGRect) -> Path {
        let padding: CGFloat = CGFloat(ReadingPage.padding)
        var path = Path()
        for line in 0..<ReadingPage.lineCount {
            let y: CGFloat = CGFloat(ReadingPage.firstLineY + Double(line) * ReadingPage.lineSpacing) + 0.5
            path.move(to: CGPoint(x: padding, y: y))
            path.addLine(to: CGPoint(x: CGFloat(ReadingPage.width) - padding, y: y))
        }
        return path.applying(pageTransform(rect))
    }
}

/// 写上的「字」：横线上方 5 起、高 2.8 的圆头短条。
struct PageWords: Shape {
    let words: [ReadingPage.Word]

    nonisolated func path(in rect: CGRect) -> Path {
        let padding: CGFloat = CGFloat(ReadingPage.padding)
        var path = Path()
        for word in words {
            let y: CGFloat = CGFloat(ReadingPage.firstLineY + Double(word.line) * ReadingPage.lineSpacing) - 5
            let box = CGRect(x: padding + CGFloat(word.x), y: y, width: CGFloat(word.width), height: 2.8)
            path.addRoundedRect(in: box, cornerSize: CGSize(width: 1.4, height: 1.4))
        }
        return path.applying(pageTransform(rect))
    }
}

/// 钢笔光标：写到的那一行、写到的地方右边 1.6，一道竖笔（行上 9 到行下 1）。
struct PageCaret: Shape {
    let line: Int
    let x: Double

    nonisolated func path(in rect: CGRect) -> Path {
        let y: CGFloat = CGFloat(ReadingPage.firstLineY + Double(line) * ReadingPage.lineSpacing)
        let caretX: CGFloat = CGFloat(ReadingPage.padding + x) + 1.6
        var path = Path()
        path.move(to: CGPoint(x: caretX, y: y - 9))
        path.addLine(to: CGPoint(x: caretX, y: y + 1))
        return path.applying(pageTransform(rect))
    }
}

// MARK: - 走动段与运动

/// 走动段与运动的格（样稿的 viewBox 宽都是 270）。
private enum TrackGeometry {
    static let width: CGFloat = 270
    static let roadHeight: CGFloat = 26
    static let trailHeight: CGFloat = 40
    /// 走动段：路从 2 走到 246，右端是那本书。
    static let roadStart: CGFloat = 2
    static let roadEnd: CGFloat = 246
    static let roadY: CGFloat = 13
    /// 运动：小径从 2 起，标记最多走到 152（之后是渐淡的点，没有终点）。
    static let trailReach: CGFloat = 150
    static let trailY: CGFloat = 27

    static func roadMarkerX(_ fraction: Double) -> CGFloat {
        roadStart + (roadEnd - roadStart) * CGFloat(clamped(fraction))
    }

    static func trailMarkerX(_ fraction: Double) -> CGFloat {
        roadStart + trailReach * CGFloat(clamped(fraction))
    }

    static func clamped(_ fraction: Double) -> Double {
        fraction.isFinite ? min(max(fraction, 0), 1) : 0
    }
}

/// 走动段：「今天的路」的标记从起点往右端那本书挪（走完就回去读书）；走过的是实线，前面是虚线。
struct RoadTimer: View {
    let fraction: Double

    @ScaledMetric(relativeTo: .body) private var bookSize: CGFloat = 18

    var body: some View {
        let markerX: CGFloat = TrackGeometry.roadMarkerX(fraction)
        ZStack(alignment: .trailing) {
            TrackStartTick(top: 8, bottom: 18)
                .stroke(NotebookColor.ink3.color, lineWidth: 1.2)
            TrackSegment(from: TrackGeometry.roadStart, to: markerX, y: TrackGeometry.roadY)
                .stroke(NotebookColor.ink.color, style: StrokeStyle(lineWidth: 2, lineCap: .round))
            if markerX < TrackGeometry.roadEnd - 6 {
                TrackSegment(from: markerX + 7, to: TrackGeometry.roadEnd, y: TrackGeometry.roadY)
                    .stroke(NotebookColor.ink3.color, style: StrokeStyle(lineWidth: 1.5, dash: [2.5, 3]))
            }
            TrackMarker(x: markerX, y: TrackGeometry.roadY)
                .fill(NotebookColor.pen.color)
            TrackMarker(x: markerX, y: TrackGeometry.roadY)
                .stroke(NotebookColor.piece.color, lineWidth: 1.5)
            MarkImage(.focus)
                .frame(width: bookSize, height: bookSize)
                .foregroundStyle(NotebookColor.ink2.color)
        }
        .aspectRatio(TrackGeometry.width / TrackGeometry.roadHeight, contentMode: .fit)
    }
}

/// 运动：小径从起点走出去，前面是一串渐淡的点，没有终点（锻炼由手表或 WHOOP 看到停下才收尾）；右上角一句铅笔注「No finish line」。
struct TrailTimer: View {
    let fraction: Double
    var showsNote: Bool = true

    var body: some View {
        let markerX: CGFloat = TrackGeometry.trailMarkerX(fraction)
        ZStack(alignment: .topTrailing) {
            TrackStartTick(top: 22, bottom: 32)
                .stroke(NotebookColor.ink3.color, lineWidth: 1.2)
            TrackSegment(from: TrackGeometry.roadStart, to: markerX, y: TrackGeometry.trailY)
                .stroke(NotebookColor.ink.color, style: StrokeStyle(lineWidth: 2, lineCap: .round))
            TrailDots(from: markerX)
            TrackMarker(x: markerX, y: TrackGeometry.trailY)
                .fill(NotebookColor.pen.color)
            TrackMarker(x: markerX, y: TrackGeometry.trailY)
                .stroke(NotebookColor.piece.color, lineWidth: 1.5)
            // Handwritten in English only; Chinese prints it upright (D-UI-14 item 4, `HandNote`).
            if showsNote {
                HandNote(text: Text("focus.exercise.note"))
                    .padding(.trailing, 8)
            }
        }
        .aspectRatio(TrackGeometry.width / TrackGeometry.trailHeight, contentMode: .fit)
    }
}

/// 小径前面渐淡的点（隔 6.5，从 .9 起每个淡 .055，出了格就停）。
private struct TrailDots: View {
    let from: CGFloat

    var body: some View {
        ZStack {
            ForEach(0..<18, id: \.self) { index in
                let x: CGFloat = from + 9 + CGFloat(index) * 6.5
                if x <= 268 {
                    TrackMarker(x: x, y: TrackGeometry.trailY, radius: 1.1)
                        .fill(NotebookColor.ink3.color.opacity(max(0, 0.9 - Double(index) * 0.055)))
                }
            }
        }
    }
}

/// 格的单位 → 视图（等比，按宽；框的高由 `aspectRatio` 定）。
private func trackScale(_ rect: CGRect) -> CGFloat {
    rect.width / TrackGeometry.width
}

/// 起点的一道竖线（x = 2）。
struct TrackStartTick: Shape {
    let top: CGFloat
    let bottom: CGFloat

    nonisolated func path(in rect: CGRect) -> Path {
        let scale: CGFloat = trackScale(rect)
        var path = Path()
        path.move(to: CGPoint(x: rect.minX + 2 * scale, y: rect.minY + top * scale))
        path.addLine(to: CGPoint(x: rect.minX + 2 * scale, y: rect.minY + bottom * scale))
        return path
    }
}

/// 路上的一段横线。
struct TrackSegment: Shape {
    let from: CGFloat
    let to: CGFloat
    let y: CGFloat

    nonisolated func path(in rect: CGRect) -> Path {
        let scale: CGFloat = trackScale(rect)
        var path = Path()
        guard to > from else { return path }
        path.move(to: CGPoint(x: rect.minX + from * scale, y: rect.minY + y * scale))
        path.addLine(to: CGPoint(x: rect.minX + to * scale, y: rect.minY + y * scale))
        return path
    }
}

/// 路上的标记（半径 4.2 的钢笔蓝点，卡片白的描边）或小径前面的小点。
struct TrackMarker: Shape {
    let x: CGFloat
    let y: CGFloat
    var radius: CGFloat = 4.2

    nonisolated func path(in rect: CGRect) -> Path {
        let scale: CGFloat = trackScale(rect)
        let r: CGFloat = radius * scale
        let center = CGPoint(x: rect.minX + x * scale, y: rect.minY + y * scale)
        return Path(ellipseIn: CGRect(x: center.x - r, y: center.y - r, width: 2 * r, height: 2 * r))
    }
}

#if DEBUG
/// 预览：三种计时各取刚开始、过半、快结束，on a card as in the session entry；浅色与深色各一份。
private struct SessionTimersPreview: View {
    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                ForEach([0.1, 0.55, 0.9], id: \.self) { fraction in
                    PageTimer(fraction: fraction)
                    RoadTimer(fraction: fraction)
                    TrailTimer(fraction: fraction)
                }
            }
            .padding(.leading, NotebookMetrics.textLeading)
            .padding(.trailing, NotebookMetrics.pieceTextTrailing)
            .padding(.vertical, 16)
            .notebookPiece(seed: 5, outset: NotebookMetrics.homePieceOutset)
            .padding(.top, 24)
        }
        .notebookPage(pattern: .grid(offset: NotebookMetrics.homeGridOffset))
    }
}

#Preview("Session timers, light") {
    SessionTimersPreview()
}

#Preview("Session timers, dark") {
    SessionTimersPreview()
        .preferredColorScheme(.dark)
}
#endif
