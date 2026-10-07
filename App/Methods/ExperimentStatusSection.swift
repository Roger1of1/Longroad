import AppCore
import Experiment
import SwiftUI
import VitalsCore

/// 方法页的个人实验一节（规格 9.3，阶段 6 裁定 R-P6-13）：只排版。句子来自 `ExperimentCopy`（按 app 的文案语言渲染），日期按语言环境排。
///
/// - 一节开头：运行中说「有帮助」指多动的一档；关闭、还没开始、读不出来各如实一句；有周分析时给最近一次的日期。
/// - 每个因子：名字、状态一行（「还在观察 (n/60)」的 n、四态原话、定案的赢家、一年回表）、说明小字（还在观察的原因、定案是哪一边、
///   近四周减弱）、定案或回表的日期。不显示数值区间（规格 9.3）。
///
/// 跨车道视图桩（Task 1）：init 签名经地基闸冻结，Task 12 只改 body 与私有成员。
struct ExperimentStatusSection: View {
    let display: ExperimentDisplay

    var body: some View {
        Section {
            let summary = ExperimentCopy.summary(display, language: language)
            ForEach(summary.indices, id: \.self) { index in
                Text(verbatim: summary[index])
                    .font(.callout)
                    .fixedSize(horizontal: false, vertical: true)
            }
            if let analyzedAt = display.analyzedAt {
                LabeledContent("methods.experiment.analyzedAt") {
                    Text(analyzedAt, format: .dateTime.year().month().day())
                }
            }
            ForEach(display.factors, id: \.factor) { factor in
                factorRow(factor)
            }
        } header: {
            MethodsSectionHeader(Text("methods.experiment.title"))
        }
        .accessibilityIdentifier(AccessibilityID.Methods.experimentStatus)
    }

    private var language: CopyLanguage {
        AppLanguage.current
    }

    private func factorRow(_ factor: ExperimentFactorDisplay) -> some View {
        VStack(alignment: .leading, spacing: ChromeMetrics.itemSpacing / 3) {
            Text(verbatim: ExperimentCopy.factorName(factor.factor, language: language))
                .font(.headline)
            Text(verbatim: ExperimentCopy.status(factor, language: language))
            let notes = ExperimentCopy.notes(factor, language: language)
            ForEach(notes.indices, id: \.self) { index in
                Text(verbatim: notes[index])
                    .font(.footnote)
                    .foregroundStyle(ChromeColors.secondaryText)
            }
            concludedDate(factor.status)
        }
        .fixedSize(horizontal: false, vertical: true)
        .accessibilityElement(children: .combine)
    }

    /// 定案或回表的日期（生命周期记下的时刻；没有就不显示）。
    @ViewBuilder
    private func concludedDate(_ status: ExperimentFactorDisplay.Status) -> some View {
        switch status {
        case .settled(_, let since?):
            LabeledContent("methods.experiment.settledOn") {
                Text(since, format: .dateTime.year().month().day())
            }
            .font(.footnote)
        case .backToTable(let since?):
            LabeledContent("methods.experiment.backToTableOn") {
                Text(since, format: .dateTime.year().month().day())
            }
            .font(.footnote)
        default:
            EmptyView()
        }
    }
}

#if DEBUG
#Preview("Experiment: running") {
    List {
        ExperimentStatusSection(display: ExperimentDisplay(
            availability: .running,
            factors: [
                ExperimentFactorDisplay(factor: .walkLength, status: .observing(n: 12, needed: 60), recentlyWeakening: false),
                ExperimentFactorDisplay(factor: .readingInterval, status: .settled(.fixedHigh, since: .now), recentlyWeakening: false),
            ],
            analyzedAt: .now
        ))
    }
}

#Preview("Experiment: off with a settled factor") {
    List {
        ExperimentStatusSection(display: ExperimentDisplay(
            availability: .off,
            factors: [ExperimentFactorDisplay(factor: .walkLength, status: .backToTable(since: .now), recentlyWeakening: false)]
        ))
    }
}
#endif
