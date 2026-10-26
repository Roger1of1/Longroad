import SwiftUI

/// 来源标（A7；D-UI-10 第 9 条「来自 WHOOP 的读数在详情页写 Data by WHOOP」）：一行小字，前面一个页边记号（缺省是平放的表带 `band`，
/// 不放 WHOOP 标志）。字由调用方给（键在第 2 步的 `detail.` 前缀下）；只戴 Apple Watch 的人屏上不出现 WHOOP，所以调用方按夜间来源决定
/// 放不放这一行（R-P6-36）。读屏把记号与字当一句读。
struct SourceTagLine: View {
    let text: Text
    let mark: NotebookMark?

    @ScaledMetric(relativeTo: .footnote) private var iconSize: CGFloat = 18

    init(_ text: Text, mark: NotebookMark? = .band) {
        self.text = text
        self.mark = mark
    }

    var body: some View {
        HStack(alignment: .center, spacing: 6) {
            if let mark {
                MarkImage(mark)
                    .frame(width: iconSize, height: iconSize)
                    .foregroundStyle(NotebookColor.ink3.color)
            }
            text
                .notebookText(.fine)
                .fixedSize(horizontal: false, vertical: true)
        }
        .accessibilityElement(children: .combine)
    }
}

#if DEBUG
/// 预览：详情页底下的来源标，带表带记号与不带记号；浅色与深色各一份。
private struct SourceTagLinePreview: View {
    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            SourceTagLine(Text(verbatim: "Data by WHOOP"))
            SourceTagLine(Text(verbatim: "Data by WHOOP"), mark: nil)
        }
        .padding(.leading, NotebookMetrics.textLeading)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .padding(.top, 24)
        .notebookPage(.sheet)
    }
}

#Preview("Source tag, light") {
    SourceTagLinePreview()
}

#Preview("Source tag, dark") {
    SourceTagLinePreview()
        .preferredColorScheme(.dark)
}
#endif
