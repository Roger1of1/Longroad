import AppCore
import AppPresentation
import SwiftUI

/// 首跑时的详情页（样稿 night-and-home-states 的 `firstSheet`；A11）：还没有已结算的快照时，坡度一页、以及读数还在等的天气与
/// 身体年龄两页是这一页（未结算快照里已有预报、已有早期估计时开它们正常的页，见 `HomeDetailSheet`）——
/// 第一幅山坡什么时候来、为什么现在是「还没有」（不是出错）、正在取回历史（一句话 + 随回填填满的细线，不出数字）、
/// 「What comes when」的时间线、免责一句、这一页的数据来源。今天的路在首跑时照样有步数，用它自己的页。
struct FirstRunDetailPage: View {
    let page: HomeLayout.Entry
    /// 回填细线填到哪（0…1；`SceneScreenModel.backfillFill`）；不在回填时 nil（不画这一节）。
    let backfillFill: Double?
    let model: HomeReadoutsModel
    let close: NotebookCloseAction

    @Environment(\.copyLanguage) private var language

    var body: some View {
        DetailSheetFrame(
            mark: page.mark, label: Text(page.labelKey), stamp: Text("home.stamp.notYet"),
            title: Text("detail.firstRun.title"), close: close, identifier: AccessibilityID.Detail.sheet
        ) {
            VStack(alignment: .leading, spacing: 0) {
                DetailLead(Text("detail.firstRun.lead"))
                if let backfillFill {
                    DetailSection(Text("scene.firstRun.fetchingHistory")) {
                        BackfillRule(fraction: backfillFill)
                            .frame(height: 2)
                            .accessibilityElement()
                            .accessibilityLabel(Text("scene.firstRun.fetchingHistory"))
                            .accessibilityValue(Text(QualitativeProgressValue.key(for: ProgressBucket.bucket(fraction: backfillFill))))
                        DetailParagraph(Text("detail.firstRun.history.body"))
                    }
                }
                DetailSection(Text("detail.firstRun.when")) {
                    VStack(alignment: .leading, spacing: 0) {
                        WhenRow(title: Text("detail.firstRun.when.tomorrow"), detail: Text("detail.firstRun.when.tomorrow.body"), isNext: true)
                        WhenRow(title: Text("detail.firstRun.when.weeks"), detail: Text("detail.firstRun.when.weeks.body"), isNext: false)
                        WhenRow(title: Text("detail.firstRun.when.month"), detail: Text("detail.firstRun.when.month.body"), isNext: false)
                        WhenRow(title: Text("detail.firstRun.when.months"), detail: Text("detail.firstRun.when.months.body"), isNext: false)
                    }
                }
                Text(verbatim: MethodsContent.disclaimer.text(language))
                    .notebookText(.fine)
                    .fixedSize(horizontal: false, vertical: true)
                    .padding(.top, 20)
                DataSourceSection(rows: model.dataSources(for: page), showsDataByWhoop: model.showsDataByWhoop(for: page))
            }
            .modifier(NotebookContainerIdentifier(identifier: AccessibilityID.Detail.page(page.rawValue)))
        }
    }
}

/// 「What comes when」的一行（样稿 `ol.when`）：小型大写的时候 + 一句；下一步在页边点一个钢笔蓝的点。
private struct WhenRow: View {
    let title: Text
    let detail: Text
    let isNext: Bool

    var body: some View {
        VStack(alignment: .leading, spacing: 3) {
            title
                .notebookText(isNext ? .penCaption : .sectionCaption)
            detail
                .notebookText(.body)
                .fixedSize(horizontal: false, vertical: true)
        }
        .padding(.vertical, 8)
        .frame(maxWidth: .infinity, alignment: .leading)
        .overlay(alignment: .topLeading) {
            if isNext {
                Circle()
                    .fill(NotebookColor.pen.color)
                    .frame(width: 7, height: 7)
                    .offset(x: -(NotebookMetrics.textLeading - NotebookMetrics.marginColumn / 2) - 3.5, y: 13)
                    .accessibilityHidden(true)
            }
        }
        .overlay(alignment: .bottom) { DetailRuleLine() }
        .accessibilityElement(children: .combine)
    }
}
