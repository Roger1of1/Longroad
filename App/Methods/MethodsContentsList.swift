import AppPresentation
import SwiftUI

/// 方法页的目录（样稿 `.cth`、`.toc`：「Contents are filed under the Home entries」）：小型大写的「Contents」，然后每章一节索引——
/// 这一章的记号与小型大写的章名，下面每一节一行：标题、点线引导、Reddit Mono 的节号。点一行滚到那一节（`jump`）。读屏：每行读标题与
/// 「Section 10」，是按钮。
///
/// One card (D-UI-15 v3, `MethodsPiece`): "Contents" at its top, then each chapter with its mark in the card's left column and
/// its rows under a printed rule, printed rules between the rows. The chapters and rows are this page's own, not `IndexSection`
/// and `RuledRow`, so a row's pressed wash stays on the card.
struct MethodsContentsList: View {
    let model: MethodsModel
    let jump: (MethodsModel.Item) -> Void

    var body: some View {
        MethodsPiece(seed: MethodsPieces.contents) {
            Text("methods.contents")
                .notebookText(.sectionCaption)
                .fixedSize(horizontal: false, vertical: true)
                .accessibilityAddTraits(.isHeader)
                .padding(.leading, NotebookMetrics.textLeading)
            ForEach(model.chapters) { chapter in
                MethodsContentsChapter(model: model, chapter: chapter, jump: jump)
            }
        }
    }
}

/// 目录里的一章（样稿 `.toc .ix`）：the mark in the card's left column beside the chapter's name (a heading for VoiceOver), a
/// printed rule, then the rows. 14 pt of card between one chapter's last row and the next chapter's name.
private struct MethodsContentsChapter: View {
    let model: MethodsModel
    let chapter: MethodsModel.Chapter
    let jump: (MethodsModel.Item) -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            MethodsMarginRow(mark: chapter.chapter.mark, alignment: .center) {
                Text(chapter.chapter.labelKey)
                    .notebookText(.sectionCaption)
                    .fixedSize(horizontal: false, vertical: true)
                    .frame(minHeight: 24, alignment: .leading)
                    .accessibilityAddTraits(.isHeader)
            }
            .padding(.bottom, 6)
            MethodsRule()
            // 行的标识用下标：正文各节的标识是 `Item.id`（滚动的目标），目录行不能与它们重名，否则 `scrollTo` 可能停在目录上。
            ForEach(chapter.items.indices, id: \.self) { index in
                let item: MethodsModel.Item = chapter.items[index]
                MethodsContentsRow(title: MethodsItemTitle.text(for: item, in: model), number: model.number(of: item) ?? 0,
                                   showsRule: index > 0) {
                    jump(item)
                }
            }
        }
        .padding(.top, 14)
    }
}

/// 目录的一行：标题（可折行）、点线引导、节号（Reddit Mono 12、最淡的墨）。整行是按钮。
///
/// The row is the text column plus `bleed` on either side, so its pressed wash (`NotebookRowButtonStyle`) stays inside the card;
/// at least 46 pt tall (a 44-pt target). A printed rule above every row but the chapter's first (the chapter's rule is above
/// that one). At the accessibility sizes the number goes under the title, without the leader, as `RuledRow` does.
private struct MethodsContentsRow: View {
    let title: Text
    let number: Int
    let showsRule: Bool
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            MethodsContentsRowLabel(title: title, number: number, showsRule: showsRule)
        }
        .buttonStyle(NotebookRowButtonStyle())
        .padding(.leading, NotebookMetrics.textLeading - MethodsContentsRowLabel.bleed)
        .padding(.trailing, -MethodsContentsRowLabel.bleed)
        .accessibilityLabel(title)
        .accessibilityValue(Text("methods.section.spoken \(number)"))
    }
}

/// The row's layout (inside the button, so the whole row takes the tap and the wash).
private struct MethodsContentsRowLabel: View {
    let title: Text
    let number: Int
    let showsRule: Bool

    /// How far the row reaches past the text column on either side.
    static let bleed: CGFloat = 8

    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    var body: some View {
        line
            .frame(maxWidth: .infinity, minHeight: 46, alignment: .leading)
            .padding(.horizontal, Self.bleed)
            .overlay(alignment: .top) {
                if showsRule {
                    Rectangle()
                        .fill(NotebookColor.rule.color)
                        .frame(height: NotebookMetrics.hairline)
                        .padding(.horizontal, Self.bleed)
                        .accessibilityHidden(true)
                }
            }
            .contentShape(.rect)
    }

    @ViewBuilder
    private var line: some View {
        if dynamicTypeSize.isAccessibilitySize {
            VStack(alignment: .leading, spacing: 4) {
                titleText
                numberText
            }
            .padding(.vertical, 10)
        } else {
            // The title ranks between the number and the leader, so a long title wraps beside the number and the leader only
            // takes what the title leaves (as on `RuledRow`'s line).
            HStack(alignment: .firstTextBaseline, spacing: 6) {
                titleText
                    .layoutPriority(0.5)
                DottedLeader()
                    .stroke(NotebookColor.ink3.color.opacity(0.5), style: StrokeStyle(lineWidth: 1.5, lineCap: .round, dash: [0, 3.5]))
                    .frame(minWidth: 10, maxWidth: .infinity)
                    .frame(height: 1.5)
                    .alignmentGuide(.firstTextBaseline) { dimensions in dimensions[.bottom] }
                    .accessibilityHidden(true)
                numberText
                    .layoutPriority(1)
            }
            .padding(.vertical, 12)
        }
    }

    private var titleText: some View {
        title
            .notebookFont(NotebookFont.lead)
            .foregroundStyle(NotebookColor.ink.color)
            .fixedSize(horizontal: false, vertical: true)
    }

    private var numberText: some View {
        Text(number, format: .number)
            .notebookFont(NotebookFont.fact)
            .foregroundStyle(NotebookColor.ink3.color)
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
