import AppPresentation
import Insights
import SwiftUI

/// The body-age page (D-UI-25, 25 December 2026; plan of 24 December, section 3.5; since later that day in the order of D-UI-29): one number,
/// one sentence, nothing to tap.
///
/// Top to bottom: "By our formula, your body age is", the number, the largest thing on the page ("Early" beside it while the engine still
/// calibrates), and how it stands to the real age ("3 years younger than your real age, 36"); one plain sentence on what moves it; and "See
/// the numbers" (`BodyAgeNumbers`), which holds how it is worked out, what makes this one younger or older and the last twelve weeks. The
/// sheet's header names the page and is its heading; no title repeats it (D-UI-22), and no picture stands on it: the one in the scene is about
/// last night. No blue box either: body age asks nothing of today.
///
/// While there is no number the card says what it takes (`BodyAgeFigures.Wait`). Without a birthday the number is the difference itself,
/// with its sign. Someone whose earlier weeks had numbers from an older formula is told so under the number in the new one's first week,
/// because it may have jumped, and from the second on by "From this formula on" under the chart.
///
/// Until D-UI-25 the page opened veiled (A4), gave the likely range beside the number and as a band in the chart (D-UI-10 items 3 and 4),
/// called four years either way "on par with your peers" (item 7) and listed four calibration checks (A10).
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
                PageCard {
                    switch readouts.bodyAge {
                    case .released(let figures):
                        number(figures, isEarly: false)
                    case .early(let estimate):
                        number(estimate.figures, isEarly: true)
                    case .waiting(let wait):
                        Text(ReadoutText.bodyAgeWait(wait))
                            .notebookText(.cardHeadline)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                }
                PageSentence(Text("detail.bodyAge.is"))
                NumbersFold {
                    BodyAgeNumbers(figures: figures, model: model)
                }
            }
            .modifier(NotebookContainerIdentifier(identifier: AccessibilityID.Detail.page(HomeLayout.Entry.bodyAge.rawValue)))
        }
    }

    private var figures: BodyAgeFigures? {
        switch readouts.bodyAge {
        case .released(let figures): figures
        case .early(let estimate): estimate.figures
        case .waiting: nil
        }
    }

    /// "Week of Oct 6": the week the number is from (`ReadoutText.bodyAgeWeek`).
    private var stamp: Text? {
        figures.flatMap { figures in ReadoutText.bodyAgeWeek(figures, calendar: calendar) }
    }

    private func number(_ figures: BodyAgeFigures, isEarly: Bool) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            BodyAgeHeadline(figures: figures, isEarly: isEarly)
            if WeeklyAgeLine.isFirstWeekOfNewFormula(model.series(.bodyAge)) {
                Text("detail.bodyAge.newFormula")
                    .notebookText(.fine)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
    }
}

/// Behind "See the numbers" on the body-age page: who the number is compared with and that it is a wellness estimate; what makes it younger or
/// older, the biggest effect first; the last twelve weeks as one line beside the real age (`WeeklyAgeChart`); and the sources. A chart or rows
/// with nothing in them are left out, not explained; without a birthday there is no chart.
private struct BodyAgeNumbers: View {
    /// Nil while there is no number.
    let figures: BodyAgeFigures?
    let model: HomeReadoutsModel

    var body: some View {
        FoldMethod(Text("detail.bodyAge.how"), Text("detail.bodyAge.overMonths"), Text("detail.bodyAge.wellness"))
        if let figures {
            let factors: [BodyAgeFigures.Factor] = model.bodyAgeFactors
            if !factors.isEmpty {
                FoldPart(Text("detail.bodyAge.moves")) {
                    DetailRows(rows: factors.map(Self.row))
                }
            }
            if let line = WeeklyAgeLine.make(series: model.series(.bodyAge), actualAge: figures.actualAge) {
                FoldPart(Text("detail.bodyAge.chart.title \(ReadoutConstants.bodyAgeChartWeeks)")) {
                    WeeklyAgeChart(line: line)
                    if line.beginsWithNewFormula {
                        Text("detail.bodyAge.chart.newFormula")
                            .notebookText(.fine)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                }
            }
        }
        FoldSources(rows: model.dataSources(for: .bodyAge), showsDataByWhoop: model.showsDataByWhoop(for: .bodyAge))
    }

    private static func row(_ factor: BodyAgeFigures.Factor) -> DetailRowItem {
        DetailRowItem(label: Text(ReadoutText.ageMetric(factor.metric)), value: Text(ReadoutText.ageEffect(factor.effect)))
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
                number: ReadoutText.bodyAgeNumber(figures), unit: Text("home.unit.years"),
                qualifier: isEarly ? Text("home.bodyAge.earlyEstimate") : nil
            )
            // Only the pen mark under the number is written.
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
