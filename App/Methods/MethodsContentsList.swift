import AppPresentation
import SwiftUI

/// 方法页的目录（样稿 `.cth`、`.toc`：「Contents are filed under the Home entries」）：小型大写的「Contents」，然后每章一节索引——页边栏里
/// 这一章的记号与小型大写的章名，下面每一节一行：标题、点线引导、Reddit Mono 的节号。点一行滚到那一节（`jump`）。读屏：每行读标题与
/// 「Section 9」，是按钮。
struct MethodsContentsList: View {
    let model: MethodsModel
    let jump: (MethodsModel.Item) -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            Text("methods.contents")
                .notebookText(.sectionCaption)
                .fixedSize(horizontal: false, vertical: true)
                .accessibilityAddTraits(.isHeader)
                .padding(.leading, NotebookMetrics.textLeading)
                .padding(.top, 28)
            ForEach(model.chapters) { chapter in
                MethodsContentsChapter(model: model, chapter: chapter, jump: jump)
            }
        }
    }
}

/// 目录里的一章（样稿 `.toc .ix`：章与章之间空 14）。
private struct MethodsContentsChapter: View {
    let model: MethodsModel
    let chapter: MethodsModel.Chapter
    let jump: (MethodsModel.Item) -> Void

    var body: some View {
        IndexSection(mark: chapter.chapter.mark, title: Text(chapter.chapter.labelKey)) {
            // 行的标识用下标：正文各节的标识是 `Item.id`（滚动的目标），目录行不能与它们重名，否则 `scrollTo` 可能停在目录上。
            ForEach(chapter.items.indices, id: \.self) { index in
                let item: MethodsModel.Item = chapter.items[index]
                MethodsContentsRow(title: MethodsItemTitle.text(for: item, in: model), number: model.number(of: item) ?? 0) {
                    jump(item)
                }
            }
        }
        .padding(.top, -12)
    }
}

/// 目录的一行：标题（可折行）、点线引导、节号（Reddit Mono 12、最淡的墨）。整行是按钮。
private struct MethodsContentsRow: View {
    let title: Text
    let number: Int
    let action: () -> Void

    var body: some View {
        RuledRow(title: title, action: action) {
            Text(number, format: .number)
                .font(NotebookFont.fact)
                .foregroundStyle(NotebookColor.ink3.color)
        }
        .accessibilityLabel(title)
        .accessibilityValue(Text("methods.section.spoken \(number)"))
    }
}

/// 一项的标题：正文各节是后端句子（`MethodsContent`，按 app 的文案语言），记分卡与个人实验两节是视图字。
enum MethodsItemTitle {
    @MainActor
    static func text(for item: MethodsModel.Item, in model: MethodsModel) -> Text {
        switch item {
        case .section(let section):
            Text(verbatim: model.title(of: section))
        case .forecastScorecard:
            Text("methods.forecastScorecard.title")
        case .experiment:
            Text("methods.experiment.title")
        }
    }
}
