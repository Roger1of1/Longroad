import AppPresentation
import SwiftUI

/// 方法页的一章在页上怎么画：页边记号与小型大写的章名（与首页的读数条目同一套记号与叫法；「画面」一章用 `info`）。
extension MethodsChapter {
    var mark: NotebookMark {
        switch self {
        case .picture: .info
        case .slope: .slope
        case .weather: .weatherCloudy
        case .bodyAge: .bodyAge
        case .todaysRoad: .todaysRoad
        case .focus: .focus
        }
    }

    var labelKey: LocalizedStringKey {
        switch self {
        case .picture: "methods.chapter.picture"
        case .slope: "methods.chapter.slope"
        case .weather: "methods.chapter.weather"
        case .bodyAge: "methods.chapter.bodyAge"
        case .todaysRoad: "methods.chapter.todaysRoad"
        case .focus: "methods.chapter.focus"
        }
    }
}

/// 方法页的一节（样稿 `.msec`：「A section opens like an entry」）：页边栏里这一章的记号，正文列里小型大写的章名 + 「§ 9」，然后是标题
///（20 中等，读屏的标题）与这一节的内容。节与节之间空 34；右边留 20。读屏：眉行读「Weather, Section 9」，标题可按标题跳节。
struct MethodsSectionFrame<Content: View>: View {
    let chapter: MethodsChapter
    let number: Int
    let title: Text
    let content: Content

    @ScaledMetric(relativeTo: .body) private var iconSize: CGFloat = NotebookMetrics.marginIcon

    init(chapter: MethodsChapter, number: Int, title: Text, @ViewBuilder content: () -> Content) {
        self.chapter = chapter
        self.number = number
        self.title = title
        self.content = content()
    }

    var body: some View {
        MarginRow(alignment: .top) {
            MarkImage(chapter.mark)
                .frame(width: iconSize, height: iconSize)
                .foregroundStyle(NotebookColor.ink.color)
        } content: {
            VStack(alignment: .leading, spacing: 0) {
                eyebrow
                title
                    .notebookText(.sectionTitle)
                    .fixedSize(horizontal: false, vertical: true)
                    .padding(.top, 6)
                    .padding(.bottom, 10)
                    .accessibilityAddTraits(.isHeader)
                content
            }
            .padding(.trailing, 20)
        }
        .padding(.top, 34)
    }

    /// 眉行（样稿 `.eb`：章名 + 「§ n」，高 24）。
    ///
    /// `LabelStampLayout` instead of an `HStack`: the chapter name is offered the whole line the "§ n" leaves and its own frame
    /// spans it (a flexible frame), with "§ n" still 9 pt after the text (same look when both fit); in the `HStack` the name got
    /// exactly its own width and the audit's pseudo-language pass flagged "Body age" as possibly clipped (Mac close-out of
    /// 22 October 2026).
    private var eyebrow: some View {
        LabelStampLayout(alignment: .firstTextBaseline, gap: 9) {
            Text(chapter.labelKey)
                .notebookText(.sectionCaption)
                .fixedSize(horizontal: false, vertical: true)
                .frame(maxWidth: .infinity, alignment: .leading)
            Text("methods.section \(number)")
                .notebookText(.stamp)
                .accessibilityLabel(Text("methods.section.spoken \(number)"))
        }
        .fixedSize(horizontal: false, vertical: true)
        .frame(minHeight: 24, alignment: .leading)
        .accessibilityElement(children: .combine)
    }
}

/// 一节的正文段落（后端句子，按 app 的文案语言；15.5，行高 1.45），段与段之间空 10。
struct MethodsParagraphs: View {
    let paragraphs: [String]

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            ForEach(paragraphs.indices, id: \.self) { index in
                Text(verbatim: paragraphs[index])
                    .notebookText(.body)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
    }
}
