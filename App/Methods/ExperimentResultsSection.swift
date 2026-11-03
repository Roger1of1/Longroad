import AppCore
import AppPresentation
import Experiment
import SwiftUI
import VitalsCore

/// 方法页 § 22「Your experiment」的内容（规格 9.3，裁定 R-P6-13；样稿 `p-meth3`）：只排版，句子来自 `ExperimentCopy`（按 app 的文案语言），
/// 日期按语言环境排。四种状态（`ExperimentDisplay.Availability`）都画：
///
/// - 运行中：先一句「有帮助」指多动的一档；每个因子一行（`ExperimentFactorRow`：名字、两个选项的分钟、状态——还在观察时带成组刻痕数到
///   n / 60）；最近一次周分析的日期。
/// - 关闭：一句「已在设置里关掉」（有定案的因子时多一句「已定下的仍生效」），只列已有结论的因子。
/// - 还没有周分析、读不出来：各如实一句。
///
/// 最后一句小字是下结论的门槛（`ExperimentConstants.Analysis.displayThreshold` 个合格读段、跨 `minimumClaimDays` 天）与「结果不出现在画上」。
/// 不显示数值区间（规格 9.3）。读屏：每个因子一行读一句。
struct ExperimentResultsSection: View {
    let display: ExperimentDisplay

    private var language: CopyLanguage {
        AppLanguage.current
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            MethodsParagraphs(paragraphs: ExperimentCopy.summary(display, language: language))
                .padding(.bottom, display.factors.isEmpty ? 0 : 12)
            ForEach(Array(display.factors.enumerated()), id: \.element.factor) { entry in
                ExperimentFactorRow(factor: entry.element, language: language, isFirst: entry.offset == 0)
            }
            ExperimentFootnote(analyzedAt: display.analyzedAt)
                .padding(.top, 12)
        }
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier(AccessibilityID.Methods.experimentStatus)
    }
}

/// 一个因子（样稿 `.xr`）：左边名字（15.5 中等）与两个选项的分钟（「5 or 10 minutes」），右边状态（`ExperimentCopy.status`）；还在观察且没到
/// 门槛时下面一排成组刻痕（n / 60）；说明小字（还在观察的原因、定案是哪一边、近四周减弱）与定案或回表的日期。上下各一条印刷横线。
/// 一行放不下（大字号）时名字与状态上下排。
///
/// The name and the status share one `LabelStampLayout` (the status at the line's end, at least 10 pt after the name, or 4 pt
/// under it), not a `ViewThatFits` with two copies of each (see `RowOrColumnLayout`).
private struct ExperimentFactorRow: View {
    let factor: ExperimentFactorDisplay
    let language: CopyLanguage
    let isFirst: Bool

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            LabelStampLayout(alignment: .firstTextBaseline, gap: 10, lineGap: 4, placement: .lineEnd) {
                nameBlock
                statusText
            }
            if let tally = observingTally {
                TallyGates(total: tally.needed, counted: tally.n)
                    .padding(.top, 2)
            }
            ForEach(notes.indices, id: \.self) { index in
                Text(verbatim: notes[index])
                    .notebookText(.fine)
                    .fixedSize(horizontal: false, vertical: true)
            }
            ExperimentConcludedDate(status: factor.status)
        }
        .padding(.top, 12)
        .padding(.bottom, 13)
        .frame(maxWidth: .infinity, alignment: .leading)
        .overlay(alignment: .top) {
            if isFirst {
                FactorRule()
            }
        }
        .overlay(alignment: .bottom) {
            FactorRule()
        }
        .accessibilityElement(children: .combine)
    }

    private var nameBlock: some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(verbatim: ExperimentCopy.factorName(factor.factor, language: language))
                .notebookFont(NotebookFont.emphasis)
                .foregroundStyle(NotebookColor.ink.color)
                .fixedSize(horizontal: false, vertical: true)
            Text("methods.experiment.options \(optionMinutes.low) \(optionMinutes.high)")
                .notebookFont(NotebookFont.legend)
                .foregroundStyle(NotebookColor.ink2.color)
                .fixedSize(horizontal: false, vertical: true)
        }
    }

    private var statusText: some View {
        Text(verbatim: ExperimentCopy.status(factor, language: language))
            .notebookFont(NotebookFont.emphasis)
            .foregroundStyle(NotebookColor.ink.color)
            .fixedSize(horizontal: false, vertical: true)
    }

    /// 两个选项的分钟，小的在前（走动段 5 或 10、读段 25 或 50；`ExperimentFactor.minutes(high:)`）。
    private var optionMinutes: (low: Int, high: Int) {
        let more: Int = factor.factor.minutes(high: true)
        let less: Int = factor.factor.minutes(high: false)
        return (min(more, less), max(more, less))
    }

    /// 还在观察、没到门槛时的刻痕（n / needed）；到了门槛或已有结论不画。
    private var observingTally: (n: Int, needed: Int)? {
        guard case .observing(let n, let needed, _) = factor.status, n < needed else { return nil }
        return (n, needed)
    }

    private var notes: [String] {
        ExperimentCopy.notes(factor, language: language)
    }
}

/// 定案或回表的日期（生命周期记下的时刻；没有就不写）。
private struct ExperimentConcludedDate: View {
    let status: ExperimentFactorDisplay.Status

    var body: some View {
        switch status {
        case .settled(_, let since?):
            Text("methods.experiment.settledOn \(since, format: .dateTime.year().month(.abbreviated).day())")
                .notebookText(.fine)
                .fixedSize(horizontal: false, vertical: true)
        case .backToTable(let since?):
            Text("methods.experiment.backToTableOn \(since, format: .dateTime.year().month(.abbreviated).day())")
                .notebookText(.fine)
                .fixedSize(horizontal: false, vertical: true)
        default:
            EmptyView()
        }
    }
}

/// 一节末尾的小字：最近一次周分析的日期（有才写）与下结论的门槛。
private struct ExperimentFootnote: View {
    let analyzedAt: Date?

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            if let analyzedAt {
                Text("methods.experiment.latestLook \(analyzedAt, format: .dateTime.weekday(.abbreviated).month(.abbreviated).day())")
                    .notebookText(.fine)
                    .fixedSize(horizontal: false, vertical: true)
            }
            Text("methods.experiment.rule \(ExperimentConstants.Analysis.displayThreshold) \(ExperimentConstants.Analysis.minimumClaimDays)")
                .notebookText(.fine)
                .fixedSize(horizontal: false, vertical: true)
        }
    }
}

/// 因子行上下的印刷横线（与横线行同色）。
private struct FactorRule: View {
    var body: some View {
        Rectangle()
            .fill(NotebookColor.rule.color)
            .frame(height: NotebookMetrics.hairline)
            .accessibilityHidden(true)
    }
}

#if DEBUG
/// 预览：运行中（一个还在观察、一个已定案）与关闭（有一个回表的因子）；浅色与深色各一份。
private struct ExperimentResultsPreview: View {
    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 34) {
                ExperimentResultsSection(display: ExperimentDisplay(
                    availability: .running,
                    factors: [
                        ExperimentFactorDisplay(factor: .walkLength, status: .observing(n: 38, needed: 60), recentlyWeakening: false),
                        ExperimentFactorDisplay(factor: .readingInterval, status: .settled(.fixedHigh, since: .now), recentlyWeakening: false),
                    ],
                    analyzedAt: .now
                ))
                ExperimentResultsSection(display: ExperimentDisplay(
                    availability: .off,
                    factors: [ExperimentFactorDisplay(factor: .walkLength, status: .backToTable(since: .now), recentlyWeakening: false)]
                ))
            }
            .padding(.leading, NotebookMetrics.textLeading)
            .padding(.trailing, 20)
            .padding(.top, 24)
        }
        .notebookPage()
    }
}

#Preview("Experiment, light") {
    ExperimentResultsPreview()
}

#Preview("Experiment, dark") {
    ExperimentResultsPreview()
        .preferredColorScheme(.dark)
}
#endif
