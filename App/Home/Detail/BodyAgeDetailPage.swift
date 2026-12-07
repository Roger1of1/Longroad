import AgeEngine
import AppPresentation
import Insights
import SwiftUI

/// 身体年龄详情页（样稿 field-notebook 的 `bodySheet`、night-and-home-states 的 `calibSheet`；A4、A10，D-UI-10 第 3、4、7 条）。
///
/// - **遮住**（A4）：首页的遮挡状态带进来（`revealed`，每次进入首页默认遮住）。遮着时标题「Body age is hidden」、一个遮罩框和「Show」，
///   图也遮着；显出后是标题（按呈现类别）、大读数、可能的区间与实际年龄、12 周的图，「How it's figured」下面一个「Hide on Home again」。
///   遮住时视图里根本不放那个数。
/// - **校准中**（A10，第 4 条）：有早期估计时照样先遮住；显出后大读数标「Early estimate」、置信一道，图只画最新一份（「No age line yet」
///   + 早期估计的点与区间）；四道校准门逐条打勾（`detail.calibrationGate.<key>`）。还没有估计时没有数，只有四道门。
/// - 「What moves it」只写影响（helps / adds years / not counted），不写 neutral（第 7 条）。
///
/// Product v3, "A metric's page": the plain name with its gloss; the hero card (the state in words, the likely range, the value
/// with its caption, or the veil with "Show", or what it waits for); the 12-week chart (or its veil, or "No age line yet"); the
/// likely range and your age as rows with "What moves it" under them; the calibration checks while calibrating; "How it's
/// figured" and the data source, folded; and "Hide on Home again" once shown. The value, the range and the rows stay
/// `privacySensitive`, and hidden, the view holds no number at all. There is no "What it means today": body age is the slow
/// picture and asks nothing of today.
struct BodyAgeDetailPage: View {
    let readouts: HomeReadouts
    let model: HomeReadoutsModel
    @Binding var revealed: Bool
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
                        BodyAgeChartSection(state: readouts.bodyAge, revealed: revealed, model: model)
                    }
                }
                if revealed, let figures {
                    DetailPiece(seed: DetailPieces.facts) {
                        // The likely range and the actual age are `privacySensitive` too (spec 10.2), as they were under the value.
                        DetailRows(rows: BodyAgeHeadBlock.facts(figures).map { fact in DetailRowItem(fact) })
                            .privacySensitive()
                        if !model.bodyAgeFactors.isEmpty {
                            DetailPartRule()
                            FactorSection(factors: model.bodyAgeFactors)
                        }
                    }
                } else if !model.bodyAgeFactors.isEmpty, figures != nil {
                    DetailPiece(seed: DetailPieces.facts, startsWithSection: true) {
                        FactorSection(factors: model.bodyAgeFactors)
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
                if revealed && figures != nil {
                    Button {
                        revealed = false
                    } label: {
                        Text("detail.bodyAge.hideAgain")
                    }
                    .buttonStyle(.notebookLink(.small))
                    .padding(.leading, -6)
                    .accessibilityIdentifier(AccessibilityID.Detail.bodyAgeHide)
                }
            }
            .modifier(NotebookContainerIdentifier(identifier: AccessibilityID.Detail.page(HomeLayout.Entry.bodyAge.rawValue)))
        }
    }

    /// The hero card: the state in words, the likely range as its sub line, and the value (or the veil with "Show"). Revealed, the
    /// whole card is `privacySensitive`, as the title, the value and the range were.
    @ViewBuilder
    private var hero: some View {
        if revealed, figures != nil {
            DetailHeroCard(state: state, sub: sub) {
                BodyAgeHeadBlock(state: readouts.bodyAge, revealed: revealed, onShow: { revealed = true })
            }
            .privacySensitive()
        } else {
            DetailHeroCard(state: state, sub: sub) {
                BodyAgeHeadBlock(state: readouts.bodyAge, revealed: revealed, onShow: { revealed = true })
            }
        }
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

    /// The state in words: the presentation class (revealed), "hidden" (veiled), or what the page is on (calibrating, not yet).
    private var state: Text {
        guard let figures else {
            return Text(readouts.bodyAge == nil ? pendingTitle : calibratingTitle)
        }
        return revealed ? ReadoutText.bodyAgeTitle(figures) : Text("detail.bodyAge.hidden.title")
    }

    /// One line under it: the likely range once shown; what the wait is for while there is no figure.
    private var sub: Text? {
        guard let figures else {
            return Text(readouts.bodyAge == nil ? updatesMondays : calibratingLead)
        }
        guard revealed else { return nil }
        let range: ClosedRange<Int> = figures.likelyRange ?? figures.deltaRange
        return Text("detail.bodyAge.sub.range \(range.lowerBound) \(range.upperBound)")
    }

    private var pendingTitle: LocalizedStringKey { "home.entry.pending" }
    private var calibratingTitle: LocalizedStringKey { "home.bodyAge.calibrating" }
    private var updatesMondays: LocalizedStringKey { "home.bodyAge.updatesMondays" }
    private var calibratingLead: LocalizedStringKey { "detail.bodyAge.calibrating.lead" }
}

/// 英雄卡里的那一块：显出时大读数；遮着时遮罩框与「Show」；校准中没有数时什么也没有（那一句导语是英雄卡的副行）。The two facts that follow the value once
/// it is shown sit on a card of their own (`facts(_:)`).
private struct BodyAgeHeadBlock: View {
    let state: BodyAgeFigures.State?
    let revealed: Bool
    let onShow: () -> Void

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

    @ViewBuilder
    private func figuresBlock(_ figures: BodyAgeFigures, isEarly: Bool) -> some View {
        if revealed {
            // 年龄数字 `privacySensitive`（规格 10.2，与首页的身体年龄量值行同一口径）。
            DetailFigure(
                value: hero(figures), caption: Text(isEarly ? earlyCaption : caption), qualifier: earlyQualifier(isEarly),
                emphasis: .underline
            )
                // An age is not a measurement coming to rest: its figure stays still; only the pen marks under it are written.
                .inkWritesOnce(at: "detail.bodyAge.headline", data: MotionFingerprint.of(isEarly))
                .privacySensitive()
        } else {
            VeilBox(onShow: onShow)
        }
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

/// 遮着时的框（样稿 `.veilbox`）：斜线遮罩、「Hidden on Home」与一句说明、「Show」（`detail.bodyAgeShow`）。
///
/// On the headline card (D-UI-15 v3) it takes the value's place under the title, with no printed rules around it: the card's
/// edge already sets it apart. "Show" sits at the line's end when everything fits, else under the veil and words: one
/// `RowOrColumnLayout` (the `HStack` with a `Spacer`, 14 pt either side of it, or the `VStack`), not a `ViewThatFits` with two
/// copies (see the layout).
///
/// The veil is before its words while they keep their line or half of it, else over them (`BesideOrUnderLayout`, 30 November
/// 2026), and never wider than the line: it grows with the text (92 × 46 pt at the default size, 287 pt wide at AX5), and in
/// the `HStack` it was beside its words at every size, so from AX3 on a 320-pt layout (the column 216 pt) the veil alone
/// outgrew the card and pushed the words past the screen's right edge.
private struct VeilBox: View {
    let onShow: () -> Void

    @ScaledMetric(relativeTo: .body) private var veilWidth: CGFloat = 92
    @ScaledMetric(relativeTo: .body) private var veilHeight: CGFloat = 46

    var body: some View {
        RowOrColumnLayout(rowSpacing: 28, columnSpacing: 10, rowAlignment: .center, distribution: .spread) {
            BesideOrUnderLayout(pieceLeads: true, gap: 14, lineGap: 10, alignment: .center) {
                words
                veil
            }
            showButton
        }
        .padding(.top, 2)
        .padding(.bottom, 14)
    }

    /// The veil at its size, or the line's width when that is less.
    private var veil: some View {
        HatchedVeil()
            .frame(minWidth: 0, idealWidth: veilWidth, maxWidth: veilWidth)
            .frame(height: veilHeight)
            .accessibilityHidden(true)
    }

    private var words: some View {
        VStack(alignment: .leading, spacing: 2) {
            Text("detail.bodyAge.hidden.box")
                .notebookText(.body)
            Text("detail.bodyAge.hidden.boxSub")
                .notebookText(.fine)
        }
        .fixedSize(horizontal: false, vertical: true)
        .accessibilityElement(children: .combine)
    }

    private var showButton: some View {
        Button(action: onShow) {
            Text("detail.bodyAge.show")
        }
        .buttonStyle(.notebookPill)
        .accessibilityIdentifier(AccessibilityID.Detail.bodyAgeShow)
    }
}

/// 「Last 12 weeks」：正式值显出时是 12 周的图与图例；早期估计显出时是「No age line yet」+ 那一份的点与区间；遮着时遮罩；
/// 校准中没有估计时只有「No age line yet」。
private struct BodyAgeChartSection: View {
    let state: BodyAgeFigures.State?
    let revealed: Bool
    let model: HomeReadoutsModel

    var body: some View {
        switch state {
        case .released(let figures)?:
            DetailSection(Text("detail.bodyAge.chart.title \(ReadoutConstants.bodyAgeChartWeeks)")) {
                if revealed {
                    WeeklyAgeChart(weeks: AgeWeek.weeks(model.series(.bodyAge), actualAge: figures.actualAge),
                                   reference: Double(figures.actualAge ?? 0))
                    ChartLegend(items: [
                        ChartLegend.Item(swatch: .line, label: Text("detail.legend.bodyAge")),
                        ChartLegend.Item(swatch: .band, label: Text("detail.legend.likelyRange")),
                    ])
                } else {
                    ChartVeil()
                }
            }
        case .early(let estimate)?:
            DetailSection(Text("detail.bodyAge.chart.title \(ReadoutConstants.bodyAgeChartWeeks)")) {
                if revealed {
                    EarlyAgeChart(point: Double(point(estimate.figures)), range: range(estimate.figures),
                                  reference: estimate.figures.actualAge.map(Double.init) ?? (estimate.figures.point == nil ? 0 : nil))
                } else {
                    ChartVeil()
                }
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

/// 遮着的图（样稿 `.chart-veil`）。The caption is knocked out of the hatching in the card's colour (`HatchedVeil`'s own caption
/// sits on the sheet's), so no patch of another paper shows on the card (D-UI-15 v3).
private struct ChartVeil: View {
    var body: some View {
        HatchedVeil()
            .overlay {
                Text("detail.bodyAge.chart.hidden")
                    .notebookText(.sectionCaption)
                    .multilineTextAlignment(.center)
                    .fixedSize(horizontal: false, vertical: true)
                    .padding(.horizontal, 8)
                    .padding(.vertical, 4)
                    .background(NotebookColor.piece.color)
            }
            .frame(height: 136)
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
