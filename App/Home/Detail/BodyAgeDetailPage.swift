import AppPresentation
import Insights
import SwiftUI

/// The body-age page (D-UI-25, 25 December 2026; plan of 24 December, section 3.5): one number, one sentence, nothing to tap.
///
/// Top to bottom: "By our formula, your body age is", the number, the largest thing on the page ("Early" beside it while the
/// engine still calibrates), how it stands to the real age ("3 years younger than your real age, 36"), and one quiet line that
/// says why it can point another way than the figure in the picture; the last twelve weeks as one line beside the real age
/// (`WeeklyAgeChart`); what makes it younger or older, the biggest effect first; "How it's figured", which starts by saying that
/// it is a wellness estimate, and the data source, both folded. The sheet's header names the page and is its heading; no title
/// repeats it (D-UI-22).
///
/// While there is no number the first card says what it takes (`BodyAgeFigures.Wait`), and only the folded card follows. A chart
/// or rows with nothing in them are left out, not explained. Without a birthday the number is the difference itself, with its
/// sign, and there is no chart. Someone whose earlier weeks had numbers from an older formula is told so: in the new one's first
/// week by the quiet line under the number, which may have jumped, and from the second on by "From this formula on" under the chart.
/// No "What it means today": body age asks nothing of today.
///
/// Until then the page opened veiled (A4), gave the likely range beside the number and as a band in the chart (D-UI-10 items 3
/// and 4), called four years either way "on par with your peers" (item 7) and listed four calibration checks (A10).
struct BodyAgeDetailPage: View {
    let readouts: HomeReadouts
    let model: HomeReadoutsModel
    let close: NotebookCloseAction

    @Environment(\.calendar) private var calendar

    var body: some View {
        DetailSheetFrame(
            mark: .heart, label: Text(HomeLayout.Entry.bodyAge.labelKey), stamp: stamp, labelIsHeading: true, close: close,
            identifier: AccessibilityID.Detail.sheet
        ) {
            VStack(alignment: .leading, spacing: 0) {
                switch readouts.bodyAge {
                case .released(let figures):
                    number(figures, isEarly: false)
                case .early(let estimate):
                    number(estimate.figures, isEarly: true)
                case .waiting(let wait):
                    waiting(wait)
                }
                DetailFoldedCard(sources: model.dataSources(for: .bodyAge), showsDataByWhoop: model.showsDataByWhoop(for: .bodyAge)) {
                    VStack(alignment: .leading, spacing: 10) {
                        DetailParagraph(Text("detail.bodyAge.wellness"))
                        DetailParagraph(Text("detail.bodyAge.how"))
                    }
                }
            }
            .modifier(NotebookContainerIdentifier(identifier: AccessibilityID.Detail.page(HomeLayout.Entry.bodyAge.rawValue)))
        }
    }

    /// "Week of Oct 6": the week the number is from (`ReadoutText.bodyAgeWeek`).
    private var stamp: Text? {
        switch readouts.bodyAge {
        case .released(let figures): ReadoutText.bodyAgeWeek(figures, calendar: calendar)
        case .early(let estimate): ReadoutText.bodyAgeWeek(estimate.figures, calendar: calendar)
        case .waiting: nil
        }
    }

    // MARK: - With a number

    @ViewBuilder
    private func number(_ figures: BodyAgeFigures, isEarly: Bool) -> some View {
        let factors: [BodyAgeFigures.Factor] = model.bodyAgeFactors
        let isNewFormula: Bool = WeeklyAgeLine.isFirstWeekOfNewFormula(model.series(.bodyAge))
        let quietLine: LocalizedStringKey = isNewFormula ? "detail.bodyAge.newFormula" : "detail.bodyAge.overMonths"
        DetailPiece(seed: DetailPieces.headline) {
            VStack(alignment: .leading, spacing: 6) {
                BodyAgeHeadline(figures: figures, isEarly: isEarly)
                Text(quietLine)
                    .notebookText(.fine)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        if let line = WeeklyAgeLine.make(series: model.series(.bodyAge), actualAge: figures.actualAge) {
            DetailPiece(seed: DetailPieces.chart, startsWithSection: true) {
                DetailSection(Text("detail.bodyAge.chart.title \(ReadoutConstants.bodyAgeChartWeeks)")) {
                    WeeklyAgeChart(line: line)
                    if line.beginsWithNewFormula {
                        Text("detail.bodyAge.chart.newFormula")
                            .notebookText(.fine)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                }
            }
        }
        if !factors.isEmpty {
            DetailPiece(seed: DetailPieces.facts, startsWithSection: true) {
                DetailSection(Text("detail.bodyAge.moves")) {
                    DetailRows(rows: factors.map(Self.row))
                }
            }
        }
    }

    private static func row(_ factor: BodyAgeFigures.Factor) -> DetailRowItem {
        DetailRowItem(label: Text(ReadoutText.ageMetric(factor.metric)), value: Text(ReadoutText.ageEffect(factor.effect)))
    }

    // MARK: - Without one

    private func waiting(_ wait: BodyAgeFigures.Wait) -> some View {
        DetailPiece(seed: DetailPieces.headline) {
            Text(ReadoutText.bodyAgeWait(wait))
                .notebookText(.cardHeadline)
                .fixedSize(horizontal: false, vertical: true)
        }
    }
}

/// The first card's three lines: what the number is, the number, and how it stands to the real age (`ReadoutText`). VoiceOver
/// reads them as one sentence, and the one element is the UI tests' sign that the number is on the page
/// (`AccessibilityID.Detail.bodyAgeValue`).
private struct BodyAgeHeadline: View {
    let figures: BodyAgeFigures
    let isEarly: Bool

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            Text(ReadoutText.bodyAgeLead(figures))
                .notebookText(.lead)
                .fixedSize(horizontal: false, vertical: true)
                .padding(.bottom, 4)
            DetailFigure(
                value: HeroValue(ReadoutText.bodyAgeNumber(figures), unit: Text("home.unit.years")), caption: nil,
                qualifier: isEarly ? Text("home.bodyAge.earlyEstimate") : nil, emphasis: .underline
            )
            // An age is not a measurement coming to rest: its figure stays still; only the pen mark under it is written.
            .inkWritesOnce(at: "detail.bodyAge.headline", data: MotionFingerprint.of(isEarly))
            if let line = ReadoutText.bodyAgeLine(figures) {
                line
                    .notebookText(.entrySentence)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        // What iOS hides on a locked phone stays hidden (spec 10.2).
        .privacySensitive()
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(ReadoutText.bodyAgeSpoken(figures))
        .accessibilityValue(isEarly ? Text("home.bodyAge.earlyEstimate") : Text(verbatim: ""))
        .accessibilityIdentifier(AccessibilityID.Detail.bodyAgeValue)
    }
}
