import AppCore
import AppPresentation
import SceneEngine
import SwiftUI

/// The Energy page (product v3; the words of D-UI-25, 25 December 2026): one page for both of the classic Home's entries (`weather`,
/// "Energy today", and `energy`, "Energy now") and for Details' card, each with its own `detail.<entry>` identifier and data-source rows,
/// so the flows that open either still find theirs.
///
/// Top to bottom: how much energy there is now and until about when; the hero card (the time left before it changes, the rest of the
/// day as a strip with its "now" tick); "What it means today"; what the person said, where their answer still counts, and the next two
/// changes as rows, with "How often it's right" under them; and "How it's figured" and the data source, folded. Every time in words is to
/// the quarter hour (`WeatherReadout.asSaid`); the strip and the countdown keep the exact moments.
///
/// The words follow the sky, as on Home. Without a forecast (no sleep record this morning) they follow the person's own answer, and the
/// card says what the forecast waits for; with neither, one line says what would give one.
struct EnergyDetailPage: View {
    /// Which Home entry opened the page: `.weather` or `.energy`.
    let entry: HomeLayout.Entry
    let readouts: HomeReadouts
    let model: HomeReadoutsModel
    /// 画面那张快照（`SceneScreenModel.drawnSnapshot`）：「Rest of today」的色条另按它取到预报的右端（首页的色条只看 8 小时）。
    let drawn: SceneSnapshot?
    let close: NotebookCloseAction

    var body: some View {
        // One title, "Energy", whichever entry opened it (outside review A-27: Home's note led to "Energy today" and the notebook's
        // card to "Energy now" for the same page).
        DetailSheetFrame(
            mark: mark, label: Text(ReadoutText.plainName(entry)), stamp: stamp, close: close, identifier: AccessibilityID.Detail.sheet
        ) {
            EnergyBody(entry: entry, readouts: readouts, model: model, forecast: forecast)
                .modifier(NotebookContainerIdentifier(identifier: AccessibilityID.Detail.page(entry.rawValue)))
        }
    }

    /// The forecast to draw: the rest of the day where the snapshot gives it (the same snapshot at the same moment, up to the
    /// habitual bedtime: `stripHours: .infinity`), else the readout Home's strip comes from.
    private var forecast: WeatherReadout? {
        guard case .forecast(let readout) = readouts.weather else { return nil }
        guard case .forecast(let restOfDay)? = model.weather(drawn: drawn, at: readouts.now, stripHours: .infinity) else { return readout }
        return restOfDay
    }

    /// The margin icon: the sky's own; the check-in's mark while only an answer is known.
    private var mark: NotebookMark {
        if case .forecast(let readout) = readouts.weather { return ReadoutText.weatherMark(readout.current) }
        if case .reading = readouts.energy { return .checkIn }
        return .pending
    }

    /// Which moment the page speaks of: now, and that it is an estimate; or when the answer was given.
    private var stamp: Text {
        if case .forecast = readouts.weather { return Text("detail.energy.stamp") }
        switch readouts.energy {
        case .reading(let readout): return ReadoutText.energyStamp(readout.source)
        case .unknown, .waiting: return Text("detail.stamp.onHold")
        }
    }
}

private struct EnergyBody: View {
    let entry: HomeLayout.Entry
    let readouts: HomeReadouts
    let model: HomeReadoutsModel
    /// The forecast to draw; nil without one.
    let forecast: WeatherReadout?

    @Environment(\.calendar) private var calendar

    /// How long an answer counts (`SceneConstants.Scene.CurrentEnergy.validity`), in whole hours.
    private static let validityHours: Int = Int((SceneConstants.Scene.CurrentEnergy.validity / 3_600).rounded())

    var body: some View {
        // The same forecast with the times a sentence gives.
        let said: WeatherReadout? = forecast?.asSaid(at: readouts.now, calendar: calendar)
        let rows: [DetailRowItem] = rows(said)
        return VStack(alignment: .leading, spacing: 0) {
            DetailPageHeader(state: state, line: line(said))
            if let forecast, let said {
                hero(forecast)
                DetailMeansCard(advice(said))
            } else if case .reading = readouts.energy {
                forecastWait
            }
            if !rows.isEmpty || ScorecardSection.isShown(model) {
                DetailPiece(seed: DetailPieces.facts, startsWithSection: rows.isEmpty) {
                    if !rows.isEmpty {
                        DetailRows(rows: rows)
                    }
                    if ScorecardSection.isShown(model) {
                        if !rows.isEmpty {
                            DetailPartRule()
                        }
                        ScorecardSection(model: model)
                    }
                }
            }
            DetailFoldedCard(sources: model.dataSources(for: entry), showsDataByWhoop: model.showsDataByWhoop(for: entry)) {
                VStack(alignment: .leading, spacing: 10) {
                    DetailParagraph(Text("detail.weather.how"))
                    DetailParagraph(Text("detail.energy.how \(Self.validityHours) \(scenedayEnd, format: .dateTime.hour().minute())"))
                }
            }
        }
    }

    // MARK: - The head

    /// How much energy there is now: the sky's word, else the person's own answer's, else that it is not known.
    private var state: Text {
        if let forecast { return Text(ReadoutText.energyTitle(forecast.current)) }
        switch readouts.energy {
        case .reading(let readout): return Text(ReadoutText.energyBand(readout.band))
        case .unknown, .waiting: return Text("home.energy.unknown")
        }
    }

    /// Until about when; without a forecast, where the word comes from or what it takes to have one.
    private func line(_ said: WeatherReadout?) -> Text {
        if let said { return ReadoutText.energyUntil(said.title) }
        switch readouts.energy {
        case .reading(let readout):
            if readout.heldBack { return Text("detail.energy.lead.heldBack") }
            switch readout.source {
            case .reported: return Text("detail.energy.lead.reported")
            case .estimated: return Text("detail.energy.lead.estimated")
            }
        case .unknown(let lastAnswerAt?):
            return Text("detail.energy.lead.expired \(lastAnswerAt, format: .dateTime.hour().minute())")
        case .unknown(nil), .waiting:
            return Text("detail.energy.lead.unknown")
        }
    }

    // MARK: - The hero

    private func hero(_ forecast: WeatherReadout) -> some View {
        let figure: HeroValue? = countdown(forecast)
        return DetailHeroCard {
            if let figure {
                DetailFigure(value: figure, caption: Text(ReadoutText.weatherCaption(forecast.current)), emphasis: .underline)
                    // A countdown: it settles once and then runs down by itself, so its value is not a change in place.
                    .settles(at: "detail.weather.hero", value: 0)
            }
            HeroDrawing {
                VStack(alignment: .leading, spacing: 10) {
                    restOfTodayCaption
                    ForecastChart(readout: forecast, now: readouts.now)
                }
            }
        }
        .inkWritesOnce(at: "detail.weather.headline", data: MotionFingerprint.of(figure != nil))
    }

    /// The person's answer is known and the forecast is not: what it waits for, in the forecast's place.
    private var forecastWait: some View {
        DetailHeroCard {
            VStack(alignment: .leading, spacing: 4) {
                restOfTodayCaption
                Text("detail.weather.wait.lead")
                    .notebookText(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
    }

    private var restOfTodayCaption: some View {
        Text("detail.weather.chart.title")
            .notebookText(.sectionCaption)
            .fixedSize(horizontal: false, vertical: true)
    }

    /// 「4 h 10 m」（不足一分钟写「1 m」，同首页）；不再换天气时没有大读数（标题已说「for the rest of the day」）。
    private func countdown(_ readout: WeatherReadout) -> HeroValue? {
        guard let remaining = readout.remaining, let parts = DurationParts.make(countdown: remaining) else { return nil }
        let minutes = ReadoutValue.Segment(number: Text(parts.minutes, format: .number), unit: Text("home.unit.minutes"))
        // The minutes settle within their hour (`SettlingAmount.duration`); the hours stand still.
        let total: Int = parts.hours * 60 + parts.minutes
        let minutesOnTheWay: (Double) -> Text = { (progress: Double) -> Text in
            Text(SettlingAmount.duration(minutes: total, progress: progress).minutes, format: .number)
        }
        guard parts.hours > 0 else { return HeroValue(segments: [minutes], onTheWay: [minutesOnTheWay]) }
        let hours = ReadoutValue.Segment(number: Text(parts.hours, format: .number), unit: Text("home.unit.hours"))
        return HeroValue(segments: [hours, minutes], onTheWay: [nil, minutesOnTheWay])
    }

    // MARK: - What it means

    /// What to do with the energy there is, in one sentence. High energy that will dip names the time to use.
    private func advice(_ said: WeatherReadout) -> Text {
        switch said.title {
        case .until(.clear, let time): Text("detail.energy.means.clear.until \(time, format: .dateTime.hour().minute())")
        case .restOfDay(.clear): Text("detail.energy.means.clear.rest")
        case .until(.cloudy, _), .restOfDay(.cloudy): Text("detail.energy.means.cloudy")
        case .until(.rain, _), .restOfDay(.rain): Text("detail.energy.means.rain")
        }
    }

    // MARK: - Facts

    /// What the person said, while it counts, then the next two changes.
    private func rows(_ said: WeatherReadout?) -> [DetailRowItem] {
        var items: [DetailRowItem] = []
        if said != nil, case .reading(let readout) = readouts.energy, case .reported(let value?, _) = readout.source {
            items.append(DetailRowItem(
                label: Text("detail.energy.row.said"), value: Text(ReadoutText.energyAnswer(value)), note: ReadoutText.energyStamp(readout.source)
            ))
        }
        for span in said?.next.prefix(2) ?? [] {
            let note: Text = span.end.map { end in Text("home.energy.until \(end, format: .dateTime.hour().minute())") }
                ?? Text("detail.weather.intoEvening")
            items.append(DetailRowItem(
                label: Text(ReadoutText.weatherThen(span.weather)), value: Text("detail.about \(ReadoutText.time(span.start))"), note: note
            ))
        }
        return items
    }

    /// The scene day's end as a time of day (`SceneConstants.Scene.horizonHour`, 4 AM), for the method's sentence.
    private var scenedayEnd: Date {
        calendar.date(bySettingHour: SceneConstants.Scene.horizonHour, minute: 0, second: 0, of: readouts.now) ?? readouts.now
    }
}

/// 「How often it's right」：命中率与两个基线的横条（记分卡有了才画）+ 结论句（后端按 app 语言渲染，D-UI-10 第 10 条；
/// 不够 20 条时是一句「攒够 N 条后打分」）。还没读到为空。
private struct ScorecardSection: View {
    let model: HomeReadoutsModel

    /// Whether the section is drawn (its lines are read).
    static func isShown(_ model: HomeReadoutsModel) -> Bool {
        model.forecastScorecardLines != nil
    }

    var body: some View {
        if let lines = model.forecastScorecardLines {
            DetailSection(Text("detail.weather.accuracy"), note: ratings) {
                if let scorecard = model.forecastScorecard {
                    AccuracyBars(rows: [
                        AccuracyBars.Row(label: Text("detail.weather.bar.forecast"), rate: scorecard.forecast.rate, isForecast: true),
                        AccuracyBars.Row(label: Text("detail.weather.bar.cloudy"), rate: scorecard.alwaysCloudy.rate, isForecast: false),
                        AccuracyBars.Row(label: Text("detail.weather.bar.previous"), rate: scorecard.persistence.rate, isForecast: false),
                    ])
                    .padding(.bottom, 8)
                }
                ForEach(lines.indices, id: \.self) { index in
                    Text(verbatim: lines[index])
                        .notebookText(.fine)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
        }
    }

    /// "48 of your energy answers" (only once a scorecard exists; LP2: the scorecard counts energy answers only).
    private var ratings: Text? {
        model.forecastScorecard.map { scorecard in Text("detail.weather.ratings \(scorecard.labels)") }
    }
}
