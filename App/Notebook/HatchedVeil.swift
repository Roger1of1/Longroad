import SwiftUI

/// 斜线阴影（D-UI-9「斜线阴影表示『你平常的范围』或『已隐藏』」）：一道道 1 pt 的「/」斜线，垂直间距 5 pt
///（样稿 `repeating-linear-gradient(135deg, var(--hatch) 0 1px, transparent 1px 5px)`）。只是纹样；颜色由调用方填
///（`hatch`，范围带底下另垫 `wash-band`）。
///
/// Every line is cut at the frame's left and right edges, so the path never reaches past the frame (30 November 2026). The
/// lines used to run a whole height past both edges and leave the trimming to the caller's clip: nothing showed, but the views
/// it is drawn in took the path's reach as their frame for VoiceOver and the UI tests. The Body age chart (150 pt high) read
/// 150 pt wider than itself on each side, its veil 136 pt, and `NotebookFitTests` found them 99-116 pt past the screen's edges
/// at every text size (the 8b45bab5 Mac round).
struct HatchLines: Shape {
    let spacing: CGFloat
    let lineWidth: CGFloat

    init(spacing: CGFloat = 5, lineWidth: CGFloat = 1) {
        self.spacing = spacing
        self.lineWidth = lineWidth
    }

    nonisolated func path(in rect: CGRect) -> Path {
        var path = Path()
        guard spacing > 0, rect.width > 0, rect.height > 0 else { return path }
        // 45° 的线沿横向每隔 spacing·√2 一条，垂直间距才是 spacing；从左下角往外多铺一个高度，盖满整个框，每条再按框的左右边裁齐。
        let step: CGFloat = spacing * 2.0.squareRoot()
        let half: CGFloat = lineWidth * 2.0.squareRoot() / 2
        var x: CGFloat = rect.minX - rect.height
        while x < rect.maxX {
            let line: [CGPoint] = [
                CGPoint(x: x - half, y: rect.maxY),
                CGPoint(x: x + rect.height - half, y: rect.minY),
                CGPoint(x: x + rect.height + half, y: rect.minY),
                CGPoint(x: x + half, y: rect.maxY),
            ]
            let inside: [CGPoint] = cut(cut(line, at: rect.minX, keepsRight: true), at: rect.maxX, keepsRight: false)
            if inside.count >= 3 {
                path.addLines(inside)
                path.closeSubpath()
            }
            x += step
        }
        return path
    }

    /// The part of `polygon` on one side of the vertical line at `x` (right of it with `keepsRight`, else left), the line
    /// included. A line runs the frame's full height, so cutting it at the left and right edges keeps it inside the frame.
    nonisolated private func cut(_ polygon: [CGPoint], at x: CGFloat, keepsRight: Bool) -> [CGPoint] {
        guard let last = polygon.last else { return [] }
        var kept: [CGPoint] = []
        var previous: CGPoint = last
        for point in polygon {
            let pointKept: Bool = keepsRight ? point.x >= x : point.x <= x
            let previousKept: Bool = keepsRight ? previous.x >= x : previous.x <= x
            // One end on each side: the two differ in x, so the edge crosses the line once.
            if pointKept != previousKept {
                let share: CGFloat = (x - previous.x) / (point.x - previous.x)
                kept.append(CGPoint(x: x, y: previous.y + share * (point.y - previous.y)))
            }
            if pointKept { kept.append(point) }
            previous = point
        }
        return kept
    }
}

/// 遮罩（「已隐藏」，A4 的身体年龄）：斜线阴影 + 1 pt 虚线框、圆角 2（样稿 `.veil`、`.chart-veil`）。大小由调用方给：读数条目里 46 × 20、
/// 详情页的遮罩框 92 × 46、图表的遮罩整宽 136 高。`caption` 放在框正中（`.chart-veil`：小型大写 12、次要墨，例如「Hidden with the number」）。
///
/// - **只换掉数，不盖住数**：隐藏态的视图里根本不放那个数（读屏、截图、无障碍审计都拿不到），所以这是一个占位的框，不是盖在内容上的一层。
/// - 斜线是装饰；隐藏态一定另有字说明（`caption` 或旁边的「Tap to show」）。「增强对比度」下虚线框改用 `ink-3`（平时的虚线对纸约 2.4:1）。
struct HatchedVeil: View {
    var caption: Text? = nil

    @Environment(\.colorSchemeContrast) private var contrast

    var body: some View {
        let shape = RoundedRectangle(cornerRadius: 2)
        ZStack {
            HatchLines()
                .fill(NotebookColor.hatch.color)
                .clipShape(shape)
            shape
                .strokeBorder(frameColor, style: StrokeStyle(lineWidth: NotebookMetrics.hairline, dash: [3, 3]))
            if let caption {
                caption
                    .notebookText(.sectionCaption)
                    .multilineTextAlignment(.center)
                    .fixedSize(horizontal: false, vertical: true)
                    .padding(.horizontal, 8)
                    .padding(.vertical, 4)
                    .background(NotebookColor.sheet.color)
            }
        }
    }

    private var frameColor: Color {
        contrast == .increased ? NotebookColor.ink3.color : NotebookColor.dashline.color
    }
}

/// 「Tap to show」：首页隐藏着的读数旁的显出按钮（样稿 `.reveal`：46 × 20 的遮罩 + 钢笔蓝小型大写的字，隔 9，高 44）。
/// 字与读屏标签（「Show body age」）由调用方给，标识也是（`scene.bodyAgeReveal`）；放进读数条目时用 `ReadoutEntry` 的
/// `measureIsInteractive`，按钮才能在整行按钮之上单独点、单独被读屏读到。
///
/// The button is at least 44 pt tall to tap, but takes only its veil's height and 4 pt above and below in the row it sits in
/// (`OverhangingTapTarget`), and its veil starts on the caller's left edge, the pressed wash reaching `washInset` beyond it
/// (10 November 2026). As a 44-pt row it made Home's body-age card 16 pt taller than the entries beside it, with a loose gap
/// under the sentence, and its veil sat 4 pt right of the text column (`home-more_*` of the 9 November Mac round); the mock's
/// entry keeps one height, the tap area overlapping the lines around it.
struct HatchedVeilRevealButton: View {
    let title: Text
    let spokenLabel: Text
    let action: () -> Void

    @ScaledMetric(relativeTo: .caption) private var veilWidth: CGFloat = 46
    @ScaledMetric(relativeTo: .caption) private var veilHeight: CGFloat = 20

    /// The pressed wash reaches this far left of the veil.
    private static let washInset: CGFloat = 4
    /// The row the button takes: its content and this much above and below.
    private static let rowMargin: CGFloat = 4

    var body: some View {
        OverhangingTapTarget(minimum: NotebookMetrics.minimumHitTarget, margin: Self.rowMargin) {
            Button(action: action) {
                HStack(spacing: 9) {
                    HatchedVeil()
                        .frame(width: veilWidth, height: veilHeight)
                    // The words sit in a `LabelStampLayout` with no trailing piece, which reports up to 8 pt more than they
                    // need, so they are offered more than their own width: in the plain `HStack` they got exactly their width
                    // and the audit's pseudo-language pass flagged "Tap to show" as possibly clipped (Mac close-out of 22
                    // October 2026). That slack replaces the old 6 pt trailing padding (the button grows by at most 2 pt; the
                    // veil and the words stay where they were). With it "Tap to show" passed (23 October). The audit lab found
                    // no effect of that slack on a link button's label, so the pass is probably the words leaving the `HStack`
                    // beside the veil (see `LabelStampLayout`); kept as it passes.
                    LabelStampLayout(alignment: .center, gap: 0) {
                        title
                            .notebookText(.penCaption)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                }
                .padding(.leading, Self.washInset)
                // As tall as the tap target the layout offers (at least 44 pt), its content centred.
                .frame(maxHeight: .infinity)
            }
            .buttonStyle(NotebookVeilButtonStyle())
            .accessibilityLabel(spokenLabel)
        }
        .padding(.leading, -Self.washInset)
    }
}

/// Lets its one subview be at least `minimum` points tall to tap while taking, in the layout around it, only the subview's own
/// height and `margin` above and below: the tap target then reaches past its row on both sides, centred on it. Once the
/// subview's content is `minimum` tall or more (large text sizes), the row is the content's height, as a `minHeight` frame
/// gives. The subview must accept the height it is offered (`.frame(maxHeight: .infinity)`).
private struct OverhangingTapTarget: Layout {
    let minimum: CGFloat
    let margin: CGFloat

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        guard let subview = subviews.first else { return .zero }
        let content: CGSize = subview.sizeThatFits(ProposedViewSize(width: proposal.width, height: nil))
        return CGSize(width: content.width, height: min(content.height + 2 * margin, max(content.height, minimum)))
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        guard let subview = subviews.first else { return }
        let content: CGSize = subview.sizeThatFits(ProposedViewSize(width: bounds.width, height: nil))
        let target = ProposedViewSize(width: bounds.width, height: max(content.height, minimum))
        subview.place(at: CGPoint(x: bounds.minX, y: bounds.midY), anchor: .leading, proposal: target)
    }
}

/// 显出按钮的按下态：钢笔蓝 6% 的底、圆角 6（样稿 `.reveal:hover`）。
private struct NotebookVeilButtonStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .background {
                RoundedRectangle(cornerRadius: 6)
                    .fill(configuration.isPressed ? NotebookColor.penWash.color : Color.clear)
            }
            .contentShape(.rect)
    }
}

#if DEBUG
/// 预览：条目里的小遮罩与显出按钮、详情页的遮罩框、图表的遮罩；浅色与深色各一份。
private struct HatchedVeilPreview: View {
    var body: some View {
        VStack(alignment: .leading, spacing: 18) {
            HatchedVeilRevealButton(
                title: Text(verbatim: "Tap to show"),
                spokenLabel: Text(verbatim: "Show body age"),
                action: {}
            )
            HatchedVeil()
                .frame(width: 92, height: 46)
            HatchedVeil(caption: Text(verbatim: "Hidden with the number"))
                .frame(height: 136)
        }
        .padding(.leading, NotebookMetrics.textLeading)
        .padding(.trailing, 22)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .padding(.top, 24)
        .notebookPage(.sheet)
    }
}

#Preview("Hatched veil, light") {
    HatchedVeilPreview()
}

#Preview("Hatched veil, dark") {
    HatchedVeilPreview()
        .preferredColorScheme(.dark)
}
#endif
