import SwiftUI

/// 置信刻痕（D-UI-9「置信用三道计数刻痕加一个词，不用彩色徽章」；D-UI-10 第 5 条）：`maximum` 道竖刻痕，前 `marks` 道是钢笔蓝，
/// 其余是钢笔蓝 .22；后面跟一个钢笔蓝的小型大写词（「High confidence」「Early estimate」，由调用方给）。
///
/// - 刻痕的几何取样稿 `tally(n)`：14 × 12 的格里，竖条宽 1.7、高 10、圆角 .85、间距 4.6，画成 15 × 13（随动态字体放大）。
/// - 读屏只读那个词（`words`），不读「三道里的两道」：刻痕是词的图示。`showsWords == false`（坡度条目的眉行只画刻痕）时词照样给读屏。
/// - 这里只画；几道由谁定（`DailyReport` 的置信、早期估计一道）是纯函数 `ConfidenceTally` 的事（第 1c 步，AppPresentation），
///   本视图因此不叫那个名字。
struct ConfidenceMarks: View {
    let marks: Int
    let maximum: Int
    let words: Text
    let showsWords: Bool

    @ScaledMetric(relativeTo: .caption) private var height: CGFloat = 13

    init(marks: Int, of maximum: Int = 3, words: Text, showsWords: Bool = true) {
        self.maximum = max(1, maximum)
        self.marks = min(max(0, marks), self.maximum)
        self.words = words
        self.showsWords = showsWords
    }

    var body: some View {
        HStack(spacing: 7) {
            tally
            if showsWords {
                words
                    .notebookText(.penCaption)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(words)
        // A static text, not a control: without the trait the audit took the combined element for something to tap and
        // reported its 17 pt height as "Hit area is too small" on the slope detail page (Mac close-out of 23 October 2026).
        .accessibilityAddTraits(.isStaticText)
    }

    private var tally: some View {
        ZStack {
            TallyBars(range: 0..<marks, count: maximum)
                .fill(NotebookColor.pen.color)
            TallyBars(range: marks..<maximum, count: maximum)
                .fill(NotebookColor.pen.color.opacity(0.22))
        }
        .frame(width: height * TallyBars.aspectRatio(count: maximum), height: height)
        .inkRevealed(beat: .tally, tallyMarks: maximum)
    }
}

/// 计数刻痕的竖条：`count` 道里画 `range` 那几道（样稿 `tally(n)` 的几何，按框的高度缩放）。
struct TallyBars: Shape {
    let range: Range<Int>
    let count: Int

    /// 框的宽高比：三道是 14 : 12 的格（左右各留 1 与 2.1）；道数多了按间距 4.6 加宽。
    static func aspectRatio(count: Int) -> CGFloat {
        (4.8 + CGFloat(max(1, count) - 1) * 4.6) / 12
    }

    nonisolated func path(in rect: CGRect) -> Path {
        var path = Path()
        let unit: CGFloat = rect.height / 12
        for index in range where index >= 0 && index < count {
            let bar = CGRect(x: rect.minX + (1 + CGFloat(index) * 4.6) * unit, y: rect.minY + unit, width: 1.7 * unit, height: 10 * unit)
            path.addRoundedRect(in: bar, cornerSize: CGSize(width: 0.85 * unit, height: 0.85 * unit))
        }
        return path
    }
}

#if DEBUG
/// 预览：三档置信、早期估计一道、只画刻痕；浅色与深色各一份。
private struct ConfidenceMarksPreview: View {
    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            ConfidenceMarks(marks: 3, words: Text(verbatim: "High confidence"))
            ConfidenceMarks(marks: 2, words: Text(verbatim: "Medium confidence"))
            ConfidenceMarks(marks: 1, words: Text(verbatim: "Low confidence"))
            ConfidenceMarks(marks: 1, words: Text(verbatim: "Early estimate"))
            ConfidenceMarks(marks: 2, words: Text(verbatim: "Medium confidence"), showsWords: false)
        }
        .padding(.leading, NotebookMetrics.textLeading)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .padding(.top, 24)
        .notebookPage(.sheet)
    }
}

#Preview("Confidence marks, light") {
    ConfidenceMarksPreview()
}

#Preview("Confidence marks, dark") {
    ConfidenceMarksPreview()
        .preferredColorScheme(.dark)
}
#endif
