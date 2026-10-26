import SwiftUI

/// 斜线阴影（D-UI-9「斜线阴影表示『你平常的范围』或『已隐藏』」）：一道道 1 pt 的「/」斜线，垂直间距 5 pt
///（样稿 `repeating-linear-gradient(135deg, var(--hatch) 0 1px, transparent 1px 5px)`）。只是纹样；颜色由调用方填
///（`hatch`，范围带底下另垫 `wash-band`）。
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
        // 45° 的线沿横向每隔 spacing·√2 一条，垂直间距才是 spacing；从左下角往外多铺一个高度，盖满整个框。
        let step: CGFloat = spacing * 2.0.squareRoot()
        let half: CGFloat = lineWidth * 2.0.squareRoot() / 2
        var x: CGFloat = rect.minX - rect.height
        while x < rect.maxX {
            path.move(to: CGPoint(x: x - half, y: rect.maxY))
            path.addLine(to: CGPoint(x: x + rect.height - half, y: rect.minY))
            path.addLine(to: CGPoint(x: x + rect.height + half, y: rect.minY))
            path.addLine(to: CGPoint(x: x + half, y: rect.maxY))
            path.closeSubpath()
            x += step
        }
        return path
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
struct HatchedVeilRevealButton: View {
    let title: Text
    let spokenLabel: Text
    let action: () -> Void

    @ScaledMetric(relativeTo: .caption) private var veilWidth: CGFloat = 46
    @ScaledMetric(relativeTo: .caption) private var veilHeight: CGFloat = 20

    var body: some View {
        Button(action: action) {
            HStack(spacing: 9) {
                HatchedVeil()
                    .frame(width: veilWidth, height: veilHeight)
                // The words sit in a `LabelStampLayout` with no trailing piece, which reports up to 8 pt more than they need,
                // so they are offered more than their own width: in the plain `HStack` they got exactly their width and the
                // audit's pseudo-language pass flagged "Tap to show" as possibly clipped (Mac close-out of 22 October 2026).
                // That slack replaces the old 6 pt trailing padding (the button grows by at most 2 pt; the veil and the words
                // stay where they were). With it "Tap to show" passed (23 October). The audit lab found no effect of that slack
                // on a link button's label, so the pass is probably the words leaving the `HStack` beside the veil (see
                // `LabelStampLayout`); kept as it passes.
                LabelStampLayout(alignment: .center, gap: 0) {
                    title
                        .notebookText(.penCaption)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
            .padding(.leading, 4)
            .frame(minHeight: NotebookMetrics.minimumHitTarget)
        }
        .buttonStyle(NotebookVeilButtonStyle())
        .accessibilityLabel(spokenLabel)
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
