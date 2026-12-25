import AgeEngine
import AppPresentation
import Insights
import SwiftUI

/// 身体年龄详情页（样稿 field-notebook 的 `bodySheet`、night-and-home-states 的 `calibSheet`；A10，D-UI-10 第 4、7 条）。
///
/// - **Open at once** (D-UI-25, 25 December 2026): the number stands in the page's first frame. Until then the page opened veiled
///   as Home was (A4), with "Show" on the veil and "Hide on Home again" at its foot.
/// - **校准中**（A10，第 4 条）：有早期估计时大读数标「Early estimate」，图只画最新一份（「No age line yet」+ 早期估计的点与区间）；四道校准门
///   逐条打勾（`detail.calibrationGate.<key>`）。还没有估计时没有数，只有四道门。
/// - 「What moves it」只写影响（helps / adds years / not counted），不写 neutral（第 7 条）。
///
/// Product v3, "A metric's page": the plain name with its gloss; the hero card (the state in words, the likely range, the value
/// with its caption, or what it waits for); the 12-week chart (or "No age line yet"); the likely range and your age as rows with
/// "What moves it" under them; the calibration checks while calibrating; "How it's figured" and the data source, folded. The
/// value, the range and the rows stay `privacySensitive`. There is no "What it means today": body age is the slow picture and
/// asks nothing of today.
struct BodyAgeDetailPage: View {
    let readouts: HomeReadouts
    let model: HomeReadoutsModel
    let close: NotebookCloseAction

    @Environment(\.calendar) private var calendar

    var body: some View {
        DetailSheetFrame(
            mark: .bodyAge, label: Text(HomeLayout.Entry.bodyAge.labelKey), stamp: stamp, close: close,
            identifier: AccessibilityID.Detail.sheet
        ) {
            VStack(alignment: .leading, spacing: 0) {
                DetailPageHeader(title: Text(HomeLayout.Entry.bodyAge.labelKey), gloss: Text("detail.gloss.bodyAge"))
                hero
                if readouts.bodyAge != nil {
                    DetailPiece(seed: DetailPieces.chart, startsWithSection: true) {
                        BodyAgeChartSection(state: readouts.bodyAge, model: model)
                    }
                }
                if let figures {
                    DetailPiece(seed: DetailPieces.facts) {
                        // The likely range and the actual age are `privacySensitive` too (spec 10.2), as they were under the value.
                        DetailRows(rows: BodyAgeHeadBlock.facts(figures).map { fact in DetailRowItem(fact) })
                            .privacySensitive()
                        if !model.bodyAgeFactors.isEmpty {
                            DetailPartRule()
                            FactorSection(factors: model.bodyAgeFactors)
                        }
                    }
                }
                if let checklist = model.calibration, showsChecks {
                    DetailPiece(seed: DetailPieces.checks, startsWithSection: true) {
                        CalibrationSection(checklist: checklist)
                    }
                }
                DetailFoldedCard(sources: model.dataSources(for: .bodyAge), showsDataByWhoop: model.showsDataByWhoop(for: .bodyAge)) {
                    DetailParagraph(Text(figures == nil ? calibratingHow : how))
                }
            }
            .modifier(NotebookContainerIdentifier(identifier: AccessibilityID.Detail.page(HomeLayout.Entry.bodyAge.rawValue)))
        }
    }

    /// The hero card: the state in words, the likely range as its sub line, and the value. With a value the whole card is
    /// `privacySensitive`: the title and the range name the age too.
    private var hero: some View {
        DetailHeroCard(state: state, sub: sub) {
            BodyAgeHeadBlock(state: readouts.bodyAge)
        }
        .privacySensitive(figures != nil)
    }

    private var how: LocalizedStringKey { "detail.bodyAge.how" }
    private var calibratingHow: LocalizedStringKey { "detail.bodyAge.how.calibrating" }

    /// 正式值或早期估计的数（校准中没有估计、还没读到为 nil）。
    private var figures: BodyAgeFigures? {
        switch readouts.bodyAge {
        case .released(let figures)?: figures
        case .early(let estimate)?: estimate.figures
        case .calibrating?, nil: nil
        }
    }

    /// 早期估计或校准中：列四道门。
    private var showsChecks: Bool {
        switch readouts.bodyAge {
        case .early?, .calibrating?: true
        case .released?, nil: false
        }
    }

    /// 「Updated Mon, Oct 6」（周更的那个星期一）。
    private var stamp: Text? {
        let week: Int? = figures?.weekIndex ?? model.bodyAgeWeekIndex
        return week.flatMap { WeekIndexDate.mondayStart(ofWeek: $0, calendar: calendar) }.map { date in
            Text("detail.bodyAge.updated \(date, format: .dateTime.weekday(.abbreviated).month(.abbreviated).day())")
        }
    }

    /// The state in words: the presentation class, or what the page is on (calibrating, not yet).
    private var state: Text {
        guard let figures else {
            return Text(readouts.bodyAge == nil ? pendingTitle : calibratingTitle)
        }
        return ReadoutText.bodyAgeTitle(figures)
    }

    /// One line under it: the likely range, or what the wait is for while there is no figure.
    private var sub: Text? {
        guard let figures else {
            return Text(readouts.bodyAge == nil ? updatesMondays : calibratingLead)
        }
        let range: ClosedRange<Int> = figures.likelyRange ?? figures.deltaRange
        return Text("detail.bodyAge.sub.range \(range.lowerBound) \(range.upperBound)")
    }

    private var pendingTitle: LocalizedStringKey { "home.entry.pending" }
    private var calibratingTitle: LocalizedStringKey { "home.bodyAge.calibrating" }
    private var updatesMondays: LocalizedStringKey { "home.bodyAge.updatesMondays" }
    private var calibratingLead: LocalizedStringKey { "detail.bodyAge.calibrating.lead" }
}

/// 英雄卡里的那一块：大读数；校准中没有数时什么也没有（那一句导语是英雄卡的副行）。The two facts that follow the value sit on a card of
/// their own (`facts(_:)`).
private struct BodyAgeHeadBlock: View {
    let state: BodyAgeFigures.State?

    var body: some View {
        switch state {
        case .released(let figures)?:
            figuresBlock(figures, isEarly: false)
        case .early(let estimate)?:
            figuresBlock(estimate.figures, isEarly: true)
        case .calibrating?, nil:
            EmptyView()
        }
    }

    private func figuresBlock(_ figures: BodyAgeFigures, isEarly: Bool) -> some View {
        // 年龄数字 `privacySensitive`（规格 10.2，与首页的身体年龄量值行同一口径）。
        DetailFigure(
            value: hero(figures), caption: Text(isEarly ? earlyCaption : caption), qualifier: earlyQualifier(isEarly),
            emphasis: .underline
        )
        // An age is not a measurement coming to rest: its figure stays still; only the pen marks under it are written.
        .inkWritesOnce(at: "detail.bodyAge.headline", data: MotionFingerprint.of(isEarly))
        .privacySensitive()
        // One element with the page's sign that its number is there (the UI tests wait for it).
        .accessibilityElement(children: .combine)
        .accessibilityIdentifier(AccessibilityID.Detail.bodyAgeValue)
    }

    private var caption: LocalizedStringKey { "detail.bodyAge.caption" }
    private var earlyCaption: LocalizedStringKey { "detail.bodyAge.early.caption" }

    private func hero(_ figures: BodyAgeFigures) -> HeroValue {
        if let point = figures.point {
            return HeroValue(Text(point, format: .number), unit: Text("home.unit.years"))
        }
        return HeroValue(Text(figures.delta, format: .number.sign(strategy: .always())), unit: Text("home.unit.years"))
    }

    /// "Early estimate" beside the figure, in words only (D-UI-10 item 5, amended 20 November 2026).
    private func earlyQualifier(_ isEarly: Bool) -> Text? {
        isEarly ? Text("home.bodyAge.earlyEstimate") : nil
    }

    /// 可能的区间（只写数值，A4）与实际年龄（不知道生日时不写这一条）。
    static func facts(_ figures: BodyAgeFigures) -> [DetailFact] {
        let range: ClosedRange<Int> = figures.likelyRange ?? figures.deltaRange
        var facts: [DetailFact] = [
            DetailFact(label: Text("detail.bodyAge.fact.likely"), value: ReadoutText.range(range), unit: Text("home.unit.years"), note: nil),
        ]
        if let age = figures.actualAge {
            facts.append(DetailFact(
                label: Text("detail.bodyAge.fact.yourAge"), value: Text(age, format: .number), unit: Text("home.unit.years"),
                note: Text("detail.bodyAge.fact.calendar")
            ))
        }
        return facts
    }
}

/// 「Last 12 weeks」：正式值是 12 周的图与图例；早期估计是「No age line yet」+ 那一份的点与区间；校准中没有估计时只有「No age line yet」。
private struct BodyAgeChartSection: View {
    let state: BodyAgeFigures.State?
    let model: HomeReadoutsModel

    var body: some View {
        switch state {
        case .released(let figures)?:
            DetailSection(Text("detail.bodyAge.chart.title \(ReadoutConstants.bodyAgeChartWeeks)")) {
                WeeklyAgeChart(weeks: AgeWeek.weeks(model.series(.bodyAge), actualAge: figures.actualAge),
                               reference: Double(figures.actualAge ?? 0))
                ChartLegend(items: [
                    ChartLegend.Item(swatch: .line, label: Text("detail.legend.bodyAge")),
                    ChartLegend.Item(swatch: .band, label: Text("detail.legend.likelyRange")),
                ])
            }
        case .early(let estimate)?:
            DetailSection(Text("detail.bodyAge.chart.title \(ReadoutConstants.bodyAgeChartWeeks)")) {
                EarlyAgeChart(point: Double(point(estimate.figures)), range: range(estimate.figures),
                              reference: estimate.figures.actualAge.map(Double.init) ?? (estimate.figures.point == nil ? 0 : nil))
            }
        case .calibrating?:
            DetailSection(Text("detail.bodyAge.chart.title \(ReadoutConstants.bodyAgeChartWeeks)")) {
                EarlyAgeChart(point: nil, range: nil, reference: nil)
            }
        case nil:
            EmptyView()
        }
    }

    private func point(_ figures: BodyAgeFigures) -> Int {
        figures.point ?? figures.delta
    }

    private func range(_ figures: BodyAgeFigures) -> ClosedRange<Double> {
        let range: ClosedRange<Int> = figures.likelyRange ?? figures.deltaRange
        return Double(range.lowerBound)...Double(range.upperBound)
    }
}

/// 「What it's waiting for」：四道校准门逐条打勾（`detail.calibrationGate.<key>`），右边印计数，下面一句 8 周豁免的说明。
private struct CalibrationSection: View {
    let checklist: CalibrationChecklist

    var body: some View {
        DetailSection(
            Text("detail.bodyAge.checks"),
            note: Text("detail.bodyAge.checks.count \(checklist.passedCount) \(CalibrationChecklist.gateCount)")
        ) {
            VStack(alignment: .leading, spacing: 0) {
                ForEach(checklist.rows, id: \.gate) { row in
                    CalibrationRow(row: row)
                }
            }
            Text("detail.bodyAge.gate.footnote \(ReadoutConstants.gateWindowWeeks)")
                .notebookText(.fine)
                .fixedSize(horizontal: false, vertical: true)
                .padding(.top, 8)
        }
    }
}

/// 一道门：钢笔蓝的勾（过了、或豁免）或一个虚线圈（还在等），名、说明、计数（「21 of 21」）与还差几。
///
/// The mark leads the row inside the card (D-UI-15 v3: a mark never hangs off a card onto the paper), the words after it. The
/// count is at the line's end while the words keep their line or half of it, else under them (`BesideOrUnderLayout`, 30
/// November 2026), so they are never squeezed into a narrow column: until then the count went under only at the
/// accessibility sizes, and at xxxLarge on a 320-pt layout "21 of 21" (102 pt) left the words 66 pt.
private struct CalibrationRow: View {
    let row: CalibrationChecklist.Row

    @ScaledMetric(relativeTo: .body) private var iconSize: CGFloat = NotebookMetrics.smallIcon

    var body: some View {
        HStack(alignment: .top, spacing: 10) {
            MarkImage(row.status == .waiting ? .pending : .check)
                .frame(width: iconSize, height: iconSize)
                .foregroundStyle(row.status == .waiting ? NotebookColor.ink3.color : NotebookColor.pen.color)
                .accessibilityHidden(true)
            BesideOrUnderLayout(gap: 8, lineGap: 4, alignment: .top) {
                VStack(alignment: .leading, spacing: 2) {
                    Text(name)
                        .notebookText(.body)
                    Text(subtitle)
                        .notebookText(.fine)
                    status
                }
                .fixedSize(horizontal: false, vertical: true)
                count
            }
        }
        .padding(.vertical, 8)
        .overlay(alignment: .bottom) { DetailRuleLine() }
        .accessibilityElement(children: .combine)
        .accessibilityIdentifier(AccessibilityID.Detail.calibrationGate(row.gate.rawValue))
    }

    /// 「21 of 21」: on one line beside the words; under them it wraps rather than run past the card.
    private var count: some View {
        Text("detail.bodyAge.gate.count \(row.count) \(row.required)")
            .notebookText(.settingValue)
            .fixedSize(horizontal: false, vertical: true)
    }

    /// 过了 / 还在等 / 豁免（读屏也读这个词）；还在等时写还差几或「近 8 周要有一条新的」。
    @ViewBuilder
    private var status: some View {
        switch row.status {
        case .done:
            Text("detail.bodyAge.gate.done")
                .notebookText(.penCaption)
        case .waived:
            Text("detail.bodyAge.gate.waived")
                .notebookText(.penCaption)
        case .waiting:
            if row.needsRecentSample {
                Text("detail.bodyAge.gate.needsRecent \(ReadoutConstants.gateWindowWeeks)")
                    .notebookText(.sectionCaption)
            } else if let remaining = row.remaining {
                Text("detail.bodyAge.gate.more \(remaining)")
                    .notebookText(.sectionCaption)
            }
        }
    }

    private var name: LocalizedStringKey {
        switch row.gate {
        case .scoredNights: "detail.bodyAge.gate.scoredNights"
        case .sleepRegularity: "detail.bodyAge.gate.sleepRegularity"
        case .cardioFitness: "detail.bodyAge.gate.cardioFitness"
        case .walkingSpeed: "detail.bodyAge.gate.walkingSpeed"
        }
    }

    private var subtitle: LocalizedStringKey {
        switch row.gate {
        case .scoredNights: "detail.bodyAge.gate.scoredNights.sub"
        case .sleepRegularity: "detail.bodyAge.gate.sleepRegularity.sub"
        case .cardioFitness: "detail.bodyAge.gate.cardioFitness.sub"
        case .walkingSpeed: "detail.bodyAge.gate.walkingSpeed.sub"
        }
    }
}

/// 「What moves it」：各项的名与影响词（恰好在参照点上的不写词）。Printed rules run between the rows; the card's rule under
/// the last one leads to "How it's figured" (D-UI-15 v3).
private struct FactorSection: View {
    let factors: [BodyAgeFigures.Factor]

    var body: some View {
        DetailSection(Text("detail.bodyAge.moves")) {
            VStack(alignment: .leading, spacing: 0) {
                ForEach(factors.indices, id: \.self) { index in
                    FactorRow(factor: factors[index], isFirst: index == 0)
                }
            }
        }
    }
}

private struct FactorRow: View {
    let factor: BodyAgeFigures.Factor
    let isFirst: Bool

    var body: some View {
        HStack(alignment: .firstTextBaseline, spacing: 8) {
            Text(ReadoutText.ageMetric(factor.metric))
                .notebookText(.body)
                .fixedSize(horizontal: false, vertical: true)
            Spacer(minLength: 8)
            if let effect = ReadoutText.ageEffect(factor.effect) {
                Text(effect)
                    .notebookText(.secondary, color: factor.effect == .notCounted ? NotebookColor.ink3 : NotebookColor.ink2)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .padding(.vertical, 8)
        .overlay(alignment: .top) {
            if !isFirst {
                DetailRuleLine()
            }
        }
        .accessibilityElement(children: .combine)
    }
}
