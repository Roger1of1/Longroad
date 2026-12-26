import AppPresentation
import Foundation
import Insights
import SceneEngine
import SwiftUI
import VitalsCore

/// The page You today, behind the person in the picture (`docs/plans/2026-12-25-coast-and-pages.md`, section 4; D-UI-28 and D-UI-29, 25 December
/// 2026; the look itself: `docs/plans/2026-11-10-figure-daily-age-design.md`, §8). Top to bottom: him, close up; why he looks as he does and
/// how the person may feel, with last night beside the usual, and what to do today; the last seven nights as bars with that day's person on
/// each (`NightBarsCard`), and under them the picture's rule. Last night's heart, hours and yesterday's steps against the usual are behind
/// "See the numbers". No streaks, badges or notifications. The page reads the same model as Home's entry (`HomeReadoutsModel.figureAgePage`),
/// after the week's missing records are written once (`loadDetail(.figureAge)`).
///
/// Never an age (the plan's 2.2): "age", "younger" and "older" belong to body age, and the fold says how the two differ.
struct FigureAgeDetailPage: View {
    let readouts: HomeReadouts
    let model: HomeReadoutsModel
    let drawn: SceneSnapshot?
    let scene: SceneScreenModel
    let top: PageTop
    let close: NotebookCloseAction

    @Environment(\.calendar) private var calendar

    var body: some View {
        PageFrame(entry: .figureAge, daylight: top.light, close: close) {
            PagePicture(subject: .person, scene: scene, top: top)
        } content: {
            PageHead(answer: answer)
            if let bars {
                NightBarsCard(bars: bars, family: scene.figureFamily)
            } else {
                // The card says it under its bars.
                PageSentence(Text("detail.figureAge.is"))
            }
            NumbersFold {
                YouNumbers(parts: model.figureAgePage(drawn: drawn)?.parts ?? [], sleep: readouts.sleep, model: model, drawn: drawn)
            }
        }
    }

    private var answer: PageAnswer {
        YouPage.answer(
            person: readouts.figureAge, mark: readouts.unwellMark, sleep: readouts.sleep, bedtime: model.bedtimeAgainstUsual(drawn: drawn),
            steps: model.stepsAgainstUsual(drawn: drawn), call: readouts.call(calendar: calendar),
            isEvening: DayCall.isEvening(readouts.now, calendar: calendar)
        )
    }

    /// Nil until there is a night or a look to show.
    private var bars: NightBars? {
        guard let bars = model.nightBars(drawn: drawn) else { return nil }
        return bars.nights.contains { night in night.height != nil || night.day.level != nil } ? bars : nil
    }
}

/// Behind "See the numbers" on You today: how the look is worked out, then last night's heart and hours and yesterday's steps, each beside the
/// usual, and the sources.
private struct YouNumbers: View {
    let parts: [FigureAgePage.Part]
    let sleep: SleepAgainstUsual?
    let model: HomeReadoutsModel
    let drawn: SceneSnapshot?

    @Environment(\.locale) private var locale

    var body: some View {
        FoldMethod(Text("detail.figureAge.how"))
        if let heartRow {
            DetailRows(rows: [heartRow])
            if namesTheHeart {
                FoldText(Text("detail.heart.calm"))
                    .padding(.bottom, 10)
            }
        }
        DetailRows(rows: [part(.sleep).map(sleepRow), part(.movement).map(stepsRow)].compactMap { row in row })
        FoldSources(rows: model.dataSources(for: .figureAge), showsDataByWhoop: model.showsDataByWhoop(for: .figureAge))
    }

    private func part(_ kind: FigureAgePage.PartKind) -> FigureAgePage.Part? {
        parts.first { part in part.kind == kind }
    }

    // MARK: The rows: last night's number beside the usual where both are known, else how it compared, in words

    private var heart: AgainstUsual? { model.heartAgainstUsual(drawn: drawn) }

    private var heartRow: DetailRowItem? {
        guard let part = part(.heart) else { return nil }
        guard let heart else { return DetailRowItem(label: Text("detail.figureAge.part.heart"), value: Text(Self.comparison(part))) }
        return DetailRowItem(label: Text("detail.slope.fact.sleepingHR"), value: Self.usually(heart), unit: Text("detail.unit.bpm"))
    }

    /// The heart's row gives a number, or says that last night was less calm: then what moves it, and that it is no health check, stands
    /// under it.
    private var namesTheHeart: Bool {
        heart != nil || part(.heart)?.comparison == .below
    }

    private func sleepRow(_ part: FigureAgePage.Part) -> DetailRowItem {
        let window: Text? = model.sleepWindow(drawn: drawn).map { window in
            Text("detail.span \(ReadoutText.time(window.lowerBound)) \(ReadoutText.time(window.upperBound))")
        }
        let name: Text = Text("detail.figureAge.part.sleep")
        guard let sleep else { return DetailRowItem(label: name, value: Text(Self.comparison(part)), note: window) }
        return DetailRowItem(
            label: name, value: ReadoutText.usually(sleep, locale), spokenValue: ReadoutText.usually(sleep, locale, spoken: true), note: window
        )
    }

    private func stepsRow(_ part: FigureAgePage.Part) -> DetailRowItem {
        let steps: Text? = model.stepsAgainstUsual(drawn: drawn).map(Self.usually)
        return DetailRowItem(label: Text("detail.figureAge.part.movement"), value: steps ?? Text(Self.comparison(part)))
    }

    /// "4,210, usually 7,900".
    private static func usually(_ pair: AgainstUsual) -> Text {
        Text("detail.figureAge.usually \(Text(pair.value, format: .number)) \(Text(pair.usual, format: .number))")
    }

    private static func comparison(_ part: FigureAgePage.Part) -> LocalizedStringKey {
        switch (part.kind, part.comparison) {
        case (.heart, .better): "detail.figureAge.compare.calmer"
        case (.heart, .below): "detail.figureAge.compare.lessCalm"
        case (.sleep, .better): "detail.figureAge.compare.better"
        case (.sleep, .below): "detail.figureAge.compare.worse"
        case (.movement, .better): "detail.figureAge.compare.more"
        case (.movement, .below): "detail.figureAge.compare.less"
        case (_, .about): "detail.figureAge.compare.about"
        }
    }
}
