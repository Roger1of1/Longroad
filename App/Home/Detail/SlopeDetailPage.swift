import AppPresentation
import Insights
import SceneEngine
import SwiftUI
import VitalsCore

/// 坡度详情页（样稿 field-notebook 的 `slopeSheet`、night-and-home-states 的 `slopeWaitSheet`；D-UI-8、A9）：标题是坡与档，
/// 四档的坡（今天那一档铅笔圈上）、7 夜均值的大读数与置信刻痕、平常范围与昨晚的睡眠心率、最近 28 夜的图、怎么算的、数据来源。
/// 还没有读数时说它在等什么（不拿昨天的数冒充今天的），图照样画最近的夜。
struct SlopeDetailPage: View {
    let readouts: HomeReadouts
    let model: HomeReadoutsModel
    let drawn: SceneSnapshot?
    let close: NotebookCloseAction

    var body: some View {
        switch readouts.slope {
        case .reading(let readout):
            DetailSheetFrame(
                mark: .slope, label: Text(HomeLayout.Entry.slope.labelKey), stamp: sinceStamp, title: Text(ReadoutText.slopeTitle(readout.tier)),
                close: close, identifier: AccessibilityID.Detail.sheet
            ) {
                SlopeReadingBody(readout: readout, model: model, drawn: drawn)
                    .modifier(NotebookContainerIdentifier(identifier: AccessibilityID.Detail.page(HomeLayout.Entry.slope.rawValue)))
            }
        case .waiting(let wait):
            DetailSheetFrame(
                mark: .slope, label: Text(HomeLayout.Entry.slope.labelKey), stamp: Text("detail.stamp.onHold"),
                title: Text(ReadoutText.slopeWaitTitle(wait)), close: close, identifier: AccessibilityID.Detail.sheet
            ) {
                SlopeWaitingBody(wait: wait, model: model)
                    .modifier(NotebookContainerIdentifier(identifier: AccessibilityID.Detail.page(HomeLayout.Entry.slope.rawValue)))
            }
        }
    }

    /// 「Since Fri, Oct 3」。
    private var sinceStamp: Text? {
        readouts.slopeSince.map { date in
            Text("home.slope.since \(date, format: .dateTime.weekday(.abbreviated).month(.abbreviated).day())")
        }
    }
}

/// 有读数时的正文。
private struct SlopeReadingBody: View {
    let readout: SlopeReadout
    let model: HomeReadoutsModel
    let drawn: SceneSnapshot?

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            TierScale(current: readout.slope)
                .padding(.bottom, 18)
            DetailFigure(value: hero, caption: caption, confidence: confidence)
            DetailFacts(facts: [usualRangeFact, sleepingHeartRateFact])
            SlopeChartSection(model: model, note: readout.bandWord.map(ReadoutText.bandNote))
            HowItsFigured(Text("detail.slope.how \(ReadoutConstants.rollingNights) \(ReadoutConstants.usualWeeks)"))
            DataSourceSection(rows: model.dataSources(for: .slope), showsDataByWhoop: model.showsDataByWhoop(for: .slope))
        }
    }

    private var hero: HeroValue? {
        readout.milliseconds.map { value in
            HeroValue(Text(Int(value.rounded()), format: .number), unit: Text("home.unit.ms"))
        }
    }

    /// 「Heart rate variability, 7-night average」（只有 SDNN 的表写 SDNN）。
    private var caption: Text {
        readout.isSDNN
            ? Text("detail.slope.caption.sdnn \(ReadoutConstants.rollingNights)")
            : Text("detail.slope.caption \(ReadoutConstants.rollingNights)")
    }

    private var confidence: ConfidenceMarks? {
        readout.confidenceMarks.map { marks in
            ConfidenceMarks(marks: marks, words: Text(ReadoutText.confidenceWords(marks: marks)))
        }
    }

    private var usualRangeFact: DetailFact {
        let range: ClosedRange<Int>? = readout.usualRange.map { Int($0.lowerBound.rounded())...Int($0.upperBound.rounded()) }
        return DetailFact(
            label: Text("detail.slope.fact.usual"),
            value: range.map(ReadoutText.range),
            unit: range == nil ? nil : Text("home.unit.ms"),
            note: readout.bandWord.map { Text(ReadoutText.bandWord($0)) }
        )
    }

    private var sleepingHeartRateFact: DetailFact {
        let rate: Double? = model.sleepingHeartRate(drawn: drawn)
        return DetailFact(
            label: Text("detail.slope.fact.sleepingHR"),
            value: rate.map { Text(Int($0.rounded()), format: .number) },
            unit: rate == nil ? nil : Text("detail.unit.bpm"),
            note: Text(rate == nil ? notInYet : lastNight)
        )
    }

    private var notInYet: LocalizedStringKey { "detail.notInYet" }
    private var lastNight: LocalizedStringKey { "detail.lastNight" }
}

/// 还没有读数时的正文：等什么、图、为什么要等（只戴 Apple Watch、等昨晚的数据时）、数据来源。
private struct SlopeWaitingBody: View {
    let wait: SlopeReadout.Wait
    let model: HomeReadoutsModel

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            if case .notAssessed(let reason) = wait {
                Text(ReadoutText.hazeReason(reason))
                    .notebookText(.sectionCaption)
                    .fixedSize(horizontal: false, vertical: true)
                    .padding(.bottom, 6)
            }
            DetailLead(Text(lead))
            SlopeChartSection(model: model, note: nil)
            if showsWhyItWaits {
                DetailSection(Text("detail.slope.why")) {
                    DetailParagraph(Text("detail.slope.why.body"))
                }
            }
            DataSourceSection(rows: model.dataSources(for: .slope), showsDataByWhoop: model.showsDataByWhoop(for: .slope))
        }
    }

    /// 「Why it waits」只讲只戴 Apple Watch 时那种等——醒来后手表才把昨晚的睡眠交给健康 app（样稿 night-and-home-states 的
    /// `slopeWaitSheet`）。WHOOP 的夜（等打分）与其余不评估的原因不是这回事，只留各自的引导句（D-UI-10 第 9 条，照实写）。
    private var showsWhyItWaits: Bool {
        guard case .lastNight = wait else { return false }
        return model.nightSource == .appleWatch
    }

    private var lead: LocalizedStringKey {
        switch wait {
        case .firstData: "detail.slope.wait.lead.firstData"
        case .lastNight: "detail.slope.wait.lead.lastNight"
        case .notAssessed: "detail.slope.wait.lead.notAssessed"
        }
    }
}

/// 「Last 28 nights」一节：图与图例；序列还没读到时不画这一节。
private struct SlopeChartSection: View {
    let model: HomeReadoutsModel
    let note: LocalizedStringKey?

    @Environment(\.calendar) private var calendar

    var body: some View {
        let nights: [SlopeReadout.ChartNight] = model.series(.hrv).map(SlopeReadout.chart) ?? []
        if !nights.isEmpty {
            DetailSection(Text("detail.slope.chart.title \(ReadoutConstants.hrvChartNights)"), note: span(nights)) {
                NightsChart(nights: nights, note: note)
                ChartLegend(items: [
                    ChartLegend.Item(swatch: .band, label: Text("detail.legend.usualRange")),
                    ChartLegend.Item(swatch: .line, label: Text("detail.legend.average \(ReadoutConstants.rollingNights)")),
                    ChartLegend.Item(swatch: .dot, label: Text("detail.legend.eachNight")),
                ])
            }
        }
    }

    /// 「Sep 12 – Oct 9」。
    private func span(_ nights: [SlopeReadout.ChartNight]) -> Text? {
        guard let first = nights.first?.day.startDate(in: calendar), let last = nights.last?.day.startDate(in: calendar) else { return nil }
        return Text("detail.span \(ReadoutText.shortDay(first)) \(ReadoutText.shortDay(last))")
    }
}

/// 坡度四档（样稿 `.tiers`）：四个坡的小图、坡名与档名，今天那一档铅笔圈上（读屏在那一格读「Today」、带选中）。放不下时两行两列。
struct TierScale: View {
    let current: SlopeTier

    private static let tiers: [SlopeTier] = [.flat, .gentle, .uphill, .steep]

    var body: some View {
        ViewThatFits(in: .horizontal) {
            HStack(alignment: .top, spacing: 6) {
                ForEach(Self.tiers, id: \.self) { tier in
                    TierCell(tier: tier, isCurrent: tier == current)
                }
            }
            Grid(alignment: .topLeading, horizontalSpacing: 6, verticalSpacing: 10) {
                GridRow {
                    TierCell(tier: .flat, isCurrent: current == .flat)
                    TierCell(tier: .gentle, isCurrent: current == .gentle)
                }
                GridRow {
                    TierCell(tier: .uphill, isCurrent: current == .uphill)
                    TierCell(tier: .steep, isCurrent: current == .steep)
                }
            }
        }
        .accessibilityElement(children: .contain)
    }
}

/// 四档里的一格。
private struct TierCell: View {
    let tier: SlopeTier
    let isCurrent: Bool

    @ScaledMetric(relativeTo: .footnote) private var glyphWidth: CGFloat = 40

    var body: some View {
        VStack(spacing: 2) {
            MarkImage(mark)
                .frame(width: glyphWidth, height: glyphWidth * 0.6)
                .foregroundStyle(isCurrent ? NotebookColor.ink.color : NotebookColor.ink3.color)
            Text(ReadoutText.tierSlopeWord(tier))
                .notebookText(.sectionCaption, color: isCurrent ? NotebookColor.ink : NotebookColor.ink2)
            Text(ReadoutText.tierWord(tier))
                .notebookText(.fine)
        }
        .multilineTextAlignment(.center)
        .fixedSize(horizontal: false, vertical: true)
        .padding(.horizontal, 6)
        .padding(.vertical, 6)
        .frame(minWidth: 64)
        .pencilCircled(isCurrent)
        .accessibilityElement(children: .combine)
        .accessibilityAddTraits(isCurrent ? .isSelected : [])
        .accessibilityValue(isCurrent ? Text("home.today.label.today") : Text(verbatim: ""))
    }

    private var mark: NotebookMark {
        switch tier {
        case .flat: .tierFlat
        case .gentle: .tierGentle
        case .uphill: .tierUphill
        case .steep: .tierSteep
        }
    }
}
