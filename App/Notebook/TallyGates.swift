import SwiftUI

/// 成组的计数刻痕（样稿 `gates(total, on)`：置信刻痕连着画下去——四道竖痕加一道斜划成一组五个，数到的钢笔蓝，还没到的钢笔蓝 .22）。
/// 用在试用的第几天（14 天里的第 6 天，设置的「Longroad Unlock」）与个人实验的读段数（60 里的 38，方法页 § 23）。
///
/// - 几何取样稿：高 12 的格里，竖痕宽 1.5、高 10、圆角 .75、间距 3.3；一组宽 17；斜划 1.4 pt、圆头，从 (x0 − 1.4, 9.4) 到 (x0 + 12.8, 2.6)。
/// - 只是图示：读屏不读（数由旁边的字说：「Day 6 of 14」「Still watching (38/60)」）。高固定 12 pt、不随动态字体放大——六十道刻痕放大两倍会撑出屏。
struct TallyGates: View {
    let total: Int
    let counted: Int

    private static let height: CGFloat = 12

    init(total: Int, counted: Int) {
        self.total = max(1, total)
        self.counted = min(max(0, counted), max(1, total))
    }

    var body: some View {
        ZStack {
            marks(range: 0..<counted, color: NotebookColor.pen.color)
            marks(range: counted..<total, color: NotebookColor.pen.color.opacity(0.22))
        }
        .frame(width: Self.height * TallyGateShape.aspectRatio(total: total), height: Self.height)
        .accessibilityHidden(true)
    }

    private func marks(range: Range<Int>, color: Color) -> some View {
        ZStack {
            TallyGateShape(range: range, total: total, part: .bars)
                .fill(color)
            TallyGateShape(range: range, total: total, part: .strikes)
                .stroke(color, style: StrokeStyle(lineWidth: 1.4, lineCap: .round))
        }
    }
}

/// 成组刻痕的形状：`total` 道里画 `range` 那几道的竖痕（`bars`）或斜划（`strikes`）。按框的高度缩放（格高 12）。
struct TallyGateShape: Shape {
    enum Part: Sendable {
        case bars
        case strikes
    }

    let range: Range<Int>
    let total: Int
    let part: Part

    /// 框的宽高比：每组宽 17，最后一组少 3 的右空（样稿 `ceil(total / 5) * 17 − 3`），格高 12。
    static func aspectRatio(total: Int) -> CGFloat {
        let groups: Int = (max(total, 1) + 4) / 5
        return (CGFloat(groups) * 17 - 3) / 12
    }

    nonisolated func path(in rect: CGRect) -> Path {
        var path = Path()
        let unit: CGFloat = rect.height / 12
        for index in range where index >= 0 && index < total {
            let start: CGFloat = CGFloat(index / 5) * 17 + 1.5
            let slot: Int = index % 5
            switch part {
            case .bars:
                guard slot < 4 else { continue }
                let x: CGFloat = rect.minX + (start + CGFloat(slot) * 3.3) * unit
                let bar = CGRect(x: x, y: rect.minY + unit, width: 1.5 * unit, height: 10 * unit)
                path.addRoundedRect(in: bar, cornerSize: CGSize(width: 0.75 * unit, height: 0.75 * unit))
            case .strikes:
                guard slot == 4 else { continue }
                path.move(to: CGPoint(x: rect.minX + (start - 1.4) * unit, y: rect.minY + 9.4 * unit))
                path.addLine(to: CGPoint(x: rect.minX + (start + 12.8) * unit, y: rect.minY + 2.6 * unit))
            }
        }
        return path
    }
}

#if DEBUG
/// 预览：试用第 6 天（14 道）与实验 38 / 60；浅色与深色各一份。
private struct TallyGatesPreview: View {
    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            TallyGates(total: 14, counted: 6)
            TallyGates(total: 60, counted: 38)
        }
        .padding(.leading, NotebookMetrics.textLeading)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .padding(.top, 24)
        .notebookPage()
    }
}

#Preview("Tally gates, light") {
    TallyGatesPreview()
}

#Preview("Tally gates, dark") {
    TallyGatesPreview()
        .preferredColorScheme(.dark)
}
#endif
