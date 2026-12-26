import AppCore
import AppPresentation
import SceneEngine
import SwiftUI

/// The Energy page, behind the sky (`docs/plans/2026-12-25-coast-and-pages.md`, section 4; D-UI-28 and D-UI-29, 25 December 2026): one page
/// for both of the classic Home's entries (`weather`, "Energy today", and `energy`, "Energy now") and for Details' card, each with its own
/// `detail.<entry>` identifier and data-source rows, so the flows that open either still find theirs.
///
/// Top to bottom: the rest of the day as one sky, now and the next two changes side by side (`EnergySky`); how much energy there is now and
/// where the day's hardest thing goes; and what the forecast is made of, in the two things everybody can check, the hours asleep and the time
/// of waking. The sky is the page's picture, so there is no card. Everything else is behind "See the numbers" (`EnergyNumbers`). Every time in
/// words is to the quarter hour (`WeatherReadout.asSaid`); the strip in the fold keeps the exact moments.
///
/// Without a forecast (no sleep record this morning) there is no sky to draw: the page keeps the notebook's plain header, says what the
/// person answered, while that counts, and what the forecast waits for. With no answer either it asks for one, and Home's "How do you feel?"
/// stands under the box: the first two readers looked for it there (25 December 2026).
struct EnergyDetailPage: View {
    /// Which Home entry opened the page: `.weather` or `.energy`.
    let entry: HomeLayout.Entry
    let readouts: HomeReadouts
    let model: HomeReadoutsModel
    /// 画面那张快照（`SceneScreenModel.drawnSnapshot`）：「Rest of today」的色条另按它取到预报的右端（首页的色条只看 8 小时）。
    let drawn: SceneSnapshot?
    let top: PageTop
    /// Opens the check-in over the page; nil where nobody is there to answer.
    let openCheckIn: (() -> Void)?
    let close: NotebookCloseAction

    @Environment(\.calendar) private var calendar
    @Environment(\.locale) private var locale
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    @Environment(\.notebookMargins) private var margins

    var body: some View {
        let sky: WeatherReadout.State = self.sky
        let stretches: [EnergyPage.Stretch] = EnergyPage.stretches(sky, at: readouts.now, calendar: calendar)
        if stretches.isEmpty {
            DetailSheetFrame(
                mark: mark, label: Text(ReadoutText.pageName(entry)), close: close, identifier: AccessibilityID.Detail.sheet
            ) {
                VStack(alignment: .leading, spacing: 0) {
                    content(sky)
                }
                .modifier(NotebookContainerIdentifier(identifier: AccessibilityID.Detail.page(entry.rawValue)))
            }
        } else {
            // The skies are painted whatever the hill is, so the words on them always take the picture's ink.
            PageFrame(entry: entry, daylight: top.daylight, close: close) {
                EnergySky(stretches: stretches, daylight: top.daylight, coast: top.coast)
            } content: {
                content(sky)
            }
        }
    }

    /// The forecast to say and draw: the rest of the day where the snapshot gives it (the same snapshot at the same moment, up to the
    /// habitual bedtime: `stripHours: .infinity`), else the readout Home's strip comes from.
    private var sky: WeatherReadout.State {
        guard case .forecast = readouts.weather else { return readouts.weather }
        guard let restOfDay = model.weather(drawn: drawn, at: readouts.now, stripHours: .infinity), case .forecast = restOfDay else {
            return readouts.weather
        }
        return restOfDay
    }

    /// The notebook margin's icon on the plain header: the check-in's mark while only an answer is known.
    private var mark: NotebookMark {
        if case .reading = readouts.energy { return .checkIn }
        return .pending
    }

    @ViewBuilder
    private func content(_ sky: WeatherReadout.State) -> some View {
        PageHead(answer: EnergyPage.answer(
            sky: sky, spirit: readouts.energy, call: readouts.call(calendar: calendar), at: readouts.now, calendar: calendar
        ))
        if let openCheckIn, EnergyPage.asksForAnswer(sky: sky, spirit: readouts.energy) {
            Button(action: openCheckIn) {
                Label {
                    Text("scene.link.checkIn")
                } icon: {
                    MarkImage(.checkIn)
                }
            }
            .buttonStyle(.notebookPrimary)
            .accessibilityIdentifier(AccessibilityID.Detail.checkIn)
            // Its outline starts where the box does.
            .padding(.leading, -margins.pieceOutset.leading)
            .padding(.bottom, 20)
        }
        if dynamicTypeSize.isAccessibilitySize {
            // The sky's own words do not fit its columns at these sizes: they are rows here (`EnergySky`).
            EnergyStretchRows(stretches: EnergyPage.stretches(sky, at: readouts.now, calendar: calendar))
        }
        if let whatItIs {
            PageSentence(Text(verbatim: whatItIs.words(locale)))
                .accessibilityLabel(Text(verbatim: whatItIs.spoken(locale)))
        }
        NumbersFold {
            EnergyNumbers(entry: entry, readouts: readouts, model: model, forecast: forecast(sky), awakeSince: awakeSince)
        }
    }

    private func forecast(_ sky: WeatherReadout.State) -> WeatherReadout? {
        guard case .forecast(let forecast) = sky else { return nil }
        return forecast
    }

    private var whatItIs: CatalogLine? {
        EnergyPage.whatItIs(sky: readouts.weather, spirit: readouts.energy, slept: readouts.slept, awakeSince: awakeSince)
    }

    /// When last night's sleep ended.
    private var awakeSince: Date? { model.sleepWindow(drawn: drawn)?.upperBound }
}

/// Behind "See the numbers" on the Energy page: how the forecast is made and how long an answer counts; last night's hours beside the usual,
/// and since when the person has been awake; what they said, while it counts; the rest of the day as a strip with its "now" tick, and the next
/// two changes; how often the forecast is right; and the sources.
private struct EnergyNumbers: View {
    let entry: HomeLayout.Entry
    let readouts: HomeReadouts
    let model: HomeReadoutsModel
    /// Nil without one.
    let forecast: WeatherReadout?
    let awakeSince: Date?

    @Environment(\.calendar) private var calendar
    @Environment(\.locale) private var locale

    /// How long an answer counts (`SceneConstants.Scene.CurrentEnergy.validity`), in whole hours.
    private static let validityHours: Int = Int((SceneConstants.Scene.CurrentEnergy.validity / 3_600).rounded())

    var body: some View {
        let night: [DetailRowItem] = nightRows
        FoldMethod(
            Text("detail.weather.how"),
            Text("detail.energy.how \(Self.validityHours)")
        )
        if !night.isEmpty {
            DetailRows(rows: night)
        }
        if case .reading(let readout) = readouts.energy, readout.heldBack {
            FoldText(Text("detail.energy.lead.heldBack"))
                .padding(.top, 8)
        }
        if let forecast {
            FoldPart(Text("detail.weather.chart.title")) {
                ForecastChart(readout: forecast, now: readouts.now)
                DetailRows(rows: changeRows(forecast))
            }
        }
        ScorecardSection(model: model)
        FoldSources(rows: model.dataSources(for: entry), showsDataByWhoop: model.showsDataByWhoop(for: entry))
    }

    // MARK: The rows

    /// What everybody can check the forecast against, and what the person said.
    private var nightRows: [DetailRowItem] {
        var rows: [DetailRowItem] = []
        let slept: Text = Text("detail.energy.row.slept")
        if let sleep = readouts.sleep {
            let against: Text = ReadoutText.usually(sleep, locale)
            rows.append(DetailRowItem(label: slept, value: against, spokenValue: ReadoutText.usually(sleep, locale, spoken: true)))
        } else if let hours = readouts.slept {
            rows.append(DetailRowItem(label: slept, value: Text(verbatim: hours.words(locale)), spokenValue: Text(verbatim: hours.spoken(locale))))
        }
        if let awakeSince {
            rows.append(DetailRowItem(label: Text("detail.energy.row.awake"), value: ReadoutText.time(awakeSince)))
        }
        if case .reading(let readout) = readouts.energy, case .reported(let value?, _) = readout.source {
            rows.append(DetailRowItem(
                label: Text("detail.energy.row.said"), value: Text(ReadoutText.energyAnswer(value)), note: ReadoutText.energyStamp(readout.source)
            ))
        }
        return rows
    }

    /// How long it stays as it is, to the minute, then the next two changes to the quarter hour.
    private func changeRows(_ forecast: WeatherReadout) -> [DetailRowItem] {
        var rows: [DetailRowItem] = []
        if let remaining = forecast.remaining, let parts = DurationParts.make(countdown: remaining) {
            rows.append(DetailRowItem(
                label: Text(ReadoutText.weatherCaption(forecast.current)), value: Text(verbatim: parts.words(locale)),
                spokenValue: Text(verbatim: parts.spoken(locale))
            ))
        }
        let said: WeatherReadout = forecast.asSaid(at: readouts.now, calendar: calendar)
        for span in said.next {
            let note: Text = span.end.map { end in Text("home.energy.until \(end, format: .dateTime.hour().minute())") }
                ?? Text("detail.weather.intoEvening")
            rows.append(DetailRowItem(
                label: Text(ReadoutText.weatherThen(span.weather)), value: Text("detail.about \(ReadoutText.time(span.start))"), note: note
            ))
        }
        return rows
    }
}

/// 「How often it's right」：命中率与两个基线的横条（记分卡有了才画）+ 结论句（后端按 app 语言渲染，D-UI-10 第 10 条；
/// 不够 20 条时是一句「攒够 N 条后打分」）。还没读到为空。
private struct ScorecardSection: View {
    let model: HomeReadoutsModel

    var body: some View {
        if let lines = model.forecastScorecardLines {
            FoldPart(Text("detail.weather.accuracy"), note: ratings) {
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
