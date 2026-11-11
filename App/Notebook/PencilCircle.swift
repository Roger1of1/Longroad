import SwiftUI

/// 铅笔圈（D-UI-9「今天的档位用铅笔圈」）：钢笔蓝、手画的椭圆，横向拉伸着圈住一样东西（样稿 `x-ring`，96 × 60 的格、
/// `preserveAspectRatio="none"`；坡度四档里今天那一档、夜间来源两选一里选中的那个词）。记号是生成器出的 `ring`。
/// 圈是 app 替你做的记号，所以是钢笔蓝；只是装饰，被圈的意思由调用方另给读屏（`aria-current` → `.accessibilityAddTraits(.isSelected)`
/// 或在标签里说「Today」）。
struct PencilCircle: View {
    var body: some View {
        MarkImage(.ring, stretches: true)
            .foregroundStyle(NotebookColor.pen.color)
            .inkRevealed(.ring, beat: .ring)
            .accessibilityHidden(true)
    }
}

extension View {
    /// 给这个视图画上铅笔圈（比它左右各宽 3、上下各高 2，样稿 `.tier .ring`）。圈不占版面，不挡点击。
    func pencilCircled(_ isCircled: Bool = true) -> some View {
        overlay {
            if isCircled {
                PencilCircle()
                    .padding(.horizontal, -3)
                    .padding(.vertical, -2)
                    .allowsHitTesting(false)
            }
        }
    }
}

#if DEBUG
/// 预览：坡度四档，今天那一档圈上；浅色与深色各一份。
private struct PencilCirclePreview: View {
    private let tiers: [(mark: NotebookMark, word: String, sub: String)] = [
        (.tierFlat, "Flat", "Go"), (.tierGentle, "Gentle", "Steady"), (.tierUphill, "Uphill", "Care"), (.tierSteep, "Steep", "Recover"),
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
