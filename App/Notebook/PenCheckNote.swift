import SwiftUI

/// 钢笔打的勾 + 一句「记下了」（样稿 focus-and-feeling 的 `.noted`、`.card-done`：勾 20 pt 钢笔蓝，字 15 次要墨，行高至少 44）：
/// 专注结束弹层点了小人之后、落点卡片答了之后的那一行（走动段的分段自评也可以用）。字由调用方给——要把点的那个词标成钢笔蓝，
/// 在键里插一段带颜色的 `Text`（`Text("focus.endSheet.noted \(word)")`，`word` 是 `Text(verbatim:).foregroundStyle(钢笔蓝)`）。
/// 读屏把勾与字连成一句读。
struct PenCheckNote: View {
    let text: Text

    @ScaledMetric(relativeTo: .subheadline) private var iconSize: CGFloat = 20

    init(_ text: Text) {
        self.text = text
    }

    var body: some View {
        HStack(alignment: .center, spacing: 8) {
            MarkImage(.check)
                .frame(width: iconSize, height: iconSize)
                .foregroundStyle(NotebookColor.pen.color)
                .accessibilityHidden(true)
            text
                .notebookText(.body, color: .ink2)
                .fixedSize(horizontal: false, vertical: true)
        }
        // The check's ink starts on the line's left edge (`NotebookMetrics.checkLeadingBearing`).
        .padding(.leading, -iconSize * NotebookMetrics.checkLeadingBearing)
        .frame(minHeight: NotebookMetrics.minimumHitTarget, alignment: .leading)
        .accessibilityElement(children: .combine)
    }
}

#if DEBUG
/// 预览：结束弹层与落点卡片的两种；浅色与深色各一份。
private struct PenCheckNotePreview: View {
    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            PenCheckNote(Text(verbatim: "Noted: Good"))
            PenCheckNote(Text(verbatim: "Thanks. Noted as useful."))
        }
        .padding(.leading, NotebookMetrics.textLeading)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .padding(.top, 24)
        .notebookPage(.sheet)
    }
}

#Preview("Pen check note, light") {
    PenCheckNotePreview()
}

#Preview("Pen check note, dark") {
    PenCheckNotePreview()
        .preferredColorScheme(.dark)
}
#endif
