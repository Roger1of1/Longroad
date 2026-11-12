import AppCore
import AppPresentation
import SwiftUI

/// 方法页的本体（`MethodsScreen` 带着组合根构造模型，这里 `@State` 持有；Field Notebook 样稿 `p-meth`，笔记本的最后几页）：页眉「Settings」，
/// 题记（裁定 R-P6-33，斜体）、标题「Methods & disclaimer」与一句导语；目录按首页的读数分章（`MethodsContentsList`，点一行滚到那一节）；
/// 正文各节按同一顺序（`MethodsSectionFrame`：章的页边记号、章名与「§ n」、标题、段落）——§ 10 是本人的预报记分卡（横条与结论，
/// `ForecastScorecardSection`），§ 11 是「身体年龄怎么算」，§ 23 是本人的个人实验（`ExperimentResultsSection`）；页尾免责一次
///（`WellnessDisclaimer`）。统计术语只在这一页出现；正文与实验句子是后端句子（模型按注入的语言渲染），页头、目录、章名与两节结果的标签是
/// 视图字（`methods.*`）。
///
/// 进页即滚到 `jumpTo` 那一项（设置的「Learn more」）；DEBUG 直达 `-DVScreen experiment` / `methodsScorecard` 时滚到实验 / 记分卡一节
///（`DebugLaunchScreen`，Release 恒为 nil）。系统导航栏藏起来，页眉自己画（同 `IndexPage`）；返回、读屏的「两指 Z」都退回设置。
///
/// On the aged pad (D-UI-15 v3) the running head stays on the paper and everything under it sits on cards (`MethodsPiece`): the
/// epigraph with the title and lead, the contents, one card per section, and the disclaimer.
struct MethodsPage: View {
    @State private var model: MethodsModel
    /// 进页即滚到的那一项（`MethodsScreen.jumpTo`）。
    private let jumpTo: String?
    @Environment(\.dismiss) private var dismiss
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    init(model: MethodsModel, jumpTo: String? = nil) {
        _model = State(initialValue: model)
        self.jumpTo = jumpTo
    }

    var body: some View {
        VStack(spacing: 0) {
            RunningHead(label: Text("common.settings"), identifier: nil) {
                dismiss()
            }
            ScrollViewReader { proxy in
                ScrollView {
                    MethodsPageContent(model: model) { item in
                        jump(to: item.id, proxy: proxy)
                    }
                }
                .scrollIndicators(.hidden)
                .onAppear {
                    if let target = initialTarget {
                        proxy.scrollTo(target, anchor: .top)
                    }
                }
            }
        }
        .notebookPage()
        .toolbar(.hidden, for: .navigationBar)
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier(AccessibilityID.Methods.screen)
        .accessibilityAction(.escape) {
            dismiss()
        }
        .task {
            await model.load()
        }
    }

    /// 进页要滚到的那一项：调用方给的，或 DEBUG 直达的实验 / 记分卡一节。
    private var initialTarget: String? {
        if let jumpTo { return jumpTo }
        switch DebugLaunchScreen.current {
        case .experiment: return MethodsModel.Item.experiment.id
        case .methodsScorecard: return MethodsModel.Item.forecastScorecard.id
        default: return nil
        }
    }

    private func jump(to id: String, proxy: ScrollViewProxy) {
        if reduceMotion {
            proxy.scrollTo(id, anchor: .top)
        } else {
            withAnimation {
                proxy.scrollTo(id, anchor: .top)
            }
        }
    }
}

/// 页的内容：页头、目录、各节、免责。
private struct MethodsPageContent: View {
    let model: MethodsModel
    let jump: (MethodsModel.Item) -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            MethodsPiece(seed: MethodsPieces.head) {
                VStack(alignment: .leading, spacing: 0) {
                    MethodsEpigraph(text: model.epigraph, source: model.epigraphSource)
                    MethodsHeading()
                }
                .padding(.leading, NotebookMetrics.textLeading)
            }
            MethodsContentsList(model: model, jump: jump)
            ForEach(model.items) { item in
                MethodsItemView(model: model, item: item)
            }
            MethodsDisclaimer(seed: MethodsPieces.disclaimer(after: model.items.count))
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.bottom, 96)
    }
}

/// 题记（样稿 `.epi`：斜体 20、出处小型大写 13，下面一条印刷横线）。读屏当一句读。At the top of the head card, the rule
/// between it and the title.
private struct MethodsEpigraph: View {
    let text: String
    let source: String

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text(verbatim: text)
                .notebookFont(NotebookFont.epigraph)
                .foregroundStyle(NotebookColor.ink.color)
                .fixedSize(horizontal: false, vertical: true)
            Text(verbatim: source)
                .notebookFont(NotebookFont.captionLabel)
                .foregroundStyle(NotebookColor.ink2.color)
                .fixedSize(horizontal: false, vertical: true)
        }
        .padding(.bottom, 18)
        .frame(maxWidth: .infinity, alignment: .leading)
        .overlay(alignment: .bottom) {
            Rectangle()
                .fill(NotebookColor.rule.color)
                .frame(height: NotebookMetrics.hairline)
                .accessibilityHidden(true)
        }
        .accessibilityElement(children: .combine)
    }
}

/// 标题与导语（样稿 `.p-title`、`.p-lead`）。
private struct MethodsHeading: View {
    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("methods.title")
                .notebookText(.pageTitle)
                .fixedSize(horizontal: false, vertical: true)
                .accessibilityAddTraits(.isHeader)
            Text("methods.intro")
                .notebookText(.lead)
                .fixedSize(horizontal: false, vertical: true)
        }
        .padding(.top, 20)
    }
}

/// The disclaimer at the page's foot (spec 10.6), on its own card: the `info` mark in the card's left column, the small-caps
/// label, then the sentence (`MethodsContent.disclaimer`, the one place the catalogue may say "medical", so not in the string
/// catalog). What `WellnessDisclaimer` draws on the paper, laid on a card; VoiceOver reads it as one sentence, as before.
private struct MethodsDisclaimer: View {
    let seed: Int

    var body: some View {
        MethodsPiece(seed: seed) {
            MethodsMarginRow(mark: .info, alignment: .top) {
                VStack(alignment: .leading, spacing: 8) {
                    Text("methods.disclaimer.label")
                        .notebookText(.sectionCaption)
                        .frame(minHeight: 24, alignment: .leading)
                    Text(verbatim: MethodsContent.disclaimer.text(AppLanguage.current))
                        .notebookText(.body)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
            .accessibilityElement(children: .combine)
            .accessibilityIdentifier(AccessibilityID.Methods.disclaimer)
        }
    }
}

/// 正文的一项：一节 `MethodsContent`、预报记分卡或个人实验（后两者读到之前只有标题）。
private struct MethodsItemView: View {
    let model: MethodsModel
    let item: MethodsModel.Item

    var body: some View {
        MethodsSectionFrame(
            chapter: model.chapter(of: item) ?? .picture,
            number: model.number(of: item) ?? 0,
            title: MethodsItemTitle.text(for: item, in: model)
        ) {
            content
        }
    }

    @ViewBuilder
    private var content: some View {
        switch item {
        case .section(let section):
            MethodsParagraphs(paragraphs: model.paragraphs(of: section))
        case .forecastScorecard:
            ForecastScorecardSection(scorecard: model.scorecard, lines: model.forecastLines)
        case .experiment:
            if let display = model.experiment {
                ExperimentResultsSection(display: display)
            }
        }
    }
}
