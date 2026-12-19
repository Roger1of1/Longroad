import SwiftUI

/// 铅笔圈（D-UI-9「今天的档位用铅笔圈」）：钢笔蓝、手画的椭圆，横向拉伸着圈住一样东西（样稿 `x-ring`，96 × 60 的格、
/// `preserveAspectRatio="none"`；坡度四档里今天那一档、夜间来源两选一里选中的那个词）。记号是生成器出的 `ring`。
/// 圈是 app 替你做的记号，所以是钢笔蓝；只是装饰，被圈的意思由调用方另给读屏（`aria-current` → `.accessibilityAddTraits(.isSelected)`
/// 或在标签里说「Today」）。
///
/// The ring is an ellipse stretched over a frame, and an ellipse inside a box cuts the box's corners: its ink spans about 94%
/// of the frame's width and 90% of its height (`ring`, 96 × 60; the tall master `ring-tall`, 60 × 92, spans 95% and 92%). So
/// the frame has to be larger than what it rings by enough for the ellipse to clear the corners of the text inside: the mock's
/// 3 / 2 pt (`NotebookMetrics.ringOutset`) is right for a wide cell with short words in its middle, and too little for a cell
/// that its text fills (the slope page's tier cells, 10 November 2026: the ring cut through "Steady"). A cell taller than wide
/// takes the tall master, which is stretched less there and so keeps the pen's weight.
struct PencilCircle: View {
    /// The mock's ring: the wide master, for a word or a cell wider than tall.
    var isTall: Bool = false

    var body: some View {
        MarkImage(isTall ? .ringTall : .ring, stretches: true)
            .foregroundStyle(NotebookColor.pen.color)
            .inkRevealed(.ring, beat: .ring)
            .accessibilityHidden(true)
    }
}

extension View {
    /// 给这个视图画上铅笔圈（比它左右各宽 3、上下各高 2，样稿 `.tier .ring`）。圈不占版面，不挡点击。`tall` takes the tall master
    /// and `outset` moves the ring's frame out from the view's (see `PencilCircle` for when the default is too tight).
    func pencilCircled(_ isCircled: Bool = true, tall: Bool = false, outset: CGSize = NotebookMetrics.ringOutset) -> some View {
        overlay {
            if isCircled {
                PencilCircle(isTall: tall)
                    .padding(.horizontal, -outset.width)
                    .padding(.vertical, -outset.height)
                    .allowsHitTesting(false)
            }
        }
    }
}

extension NotebookMetrics {
    /// How far the pen ring's frame reaches beyond what it rings by default (the mock's `.tier .ring`: 3 pt either side, 2 pt
    /// above and below).
    static let ringOutset = CGSize(width: 3, height: 2)
}

#if DEBUG
/// 预览：坡度四档，今天那一档圈上；浅色与深色各一份。
private struct PencilCirclePreview: View {
    private let tiers: [(mark: NotebookMark, word: String, sub: String)] = [
        (.tierDownhill, "Downhill", "Go"), (.tierFlat, "Flat", "Steady"), (.tierUphill, "Uphill", "Care"), (.tierSteep, "Very steep", "Recover"),
    ]

    var body: some View {
        HStack(spacing: 2) {
            ForEach(tiers.indices, id: \.self) { index in
                tier(tiers[index], isCurrent: index == 1)
            }
        }
        .padding(.leading, NotebookMetrics.textLeading)
        .padding(.trailing, 22)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .padding(.top, 24)
        .notebookPage(.sheet)
    }

    private func tier(_ tier: (mark: NotebookMark, word: String, sub: String), isCurrent: Bool) -> some View {
        VStack(spacing: 1) {
            MarkImage(tier.mark)
                .frame(width: 36, height: 22)
                .foregroundStyle(isCurrent ? NotebookColor.ink.color : NotebookColor.ink3.color)
                .padding(.bottom, 3)
            Text(verbatim: tier.word)
                .notebookText(.link, color: isCurrent ? NotebookColor.ink : NotebookColor.ink2)
            Text(verbatim: tier.sub)
                .notebookFont(NotebookFont.caption)
                .foregroundStyle(NotebookColor.ink2.color)
        }
        .padding(.vertical, 7)
        .frame(maxWidth: .infinity)
        .pencilCircled(isCurrent)
    }
}

#Preview("Pencil circle, light") {
    PencilCirclePreview()
}

#Preview("Pencil circle, dark") {
    PencilCirclePreview()
        .preferredColorScheme(.dark)
}
#endif
