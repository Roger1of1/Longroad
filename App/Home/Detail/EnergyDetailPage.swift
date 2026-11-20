import AppCore
import AppPresentation
import SceneEngine
import SwiftUI

/// The Energy page (product v3: one page for "Energy today", the forecast for the rest of the day, and "Energy now", the state
/// the figure follows). Both Home entries (`weather`, `energy`) open it, each with its own sheet label, its own `detail.<entry>`
/// identifier and its own data-source rows, so the flows that open either still find theirs.
///
/// Top to bottom: the plain name with its gloss; the hero card (the state now in words, noted or estimated and until when; the
/// time left before the sky changes; the day's strip with its "now" tick); "What it means today"; the facts as rows (right now,
/// the next two changes) with "How often it's right" under them; and "How it's figured" and the data source, folded. With no
/// forecast yet the hero says what the forecast waits for; with no energy reading it says so and what would give one. The page
/// reads the same readouts as Home (`HomeReadouts.energy`, `.weather`).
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
        // card to "Energy now" for the same page); the stamp beside it says which moment it reads (the forecast's time, or the
        // answer's or estimate's).
        DetailSheetFrame(
            mark: mark, label: Text(ReadoutText.plainName(entry)), stamp: stamp, close: close, identifier: AccessibilityID.Detail.sheet
        ) {
            EnergyBody(entry: entry, readouts: readouts, model: model, restOfDay: restOfDay)
                .modifier(NotebookContainerIdentifier(identifier: AccessibilityID.Detail.page(entry.rawValue)))
        }
    }

    /// 同一张快照、同一刻的预报，色条一直到预报的右端（习惯入睡；`WeatherReadout.make` 的 `stripHours: .infinity`）。
    private var restOfDay: WeatherReadout? {
        guard case .forecast(let readout)? = model.weather(drawn: drawn, at: readouts.now, stripHours: .infinity) else { return nil }
        return readout
    }

    /// The margin icon: the sky's own for the forecast entry, the check-in mark for the state entry.
    private var mark: NotebookMark {
        guard entry == .weather else { return .checkIn }
        switch readouts.weather {
        case .forecast(let readout): return ReadoutText.weatherMark(readout.current)
        case .waiting: return .pending
        }
    }

    private var stamp: Text? {
        if entry == .weather {
            switch readouts.weather {
            case .forecast(let readout): return Text("detail.weather.forecastAt \(readout.forecastAt, format: .dateTime.hour().minute())")
            case .waiting: return Text("detail.stamp.onHold")
            }
        }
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
    let restOfDay: WeatherReadout?

    @Environment(\.calendar) private var calendar

    /// How long an answer counts (`SceneConstants.Scene.CurrentEnergy.validity`), in whole hours.
    private static let validityHours: Int = Int((SceneConstants.Scene.CurrentEnergy.validity / 3_600).rounded())

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            DetailPageHeader(title: Text(entry.labelKey), gloss: Text("detail.gloss.energy"))
            hero
            if let forecast = forecast {
                DetailMeansCard(sentence: meansSentence(forecast), action: nil)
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
                    DetailParagraph(Text("detail.energy.how \(Self.validityHours) \(scenedayEnd, format: .dateTime.hour().minute())"))
                    DetailParagraph(Text("detail.weather.how"))
                }
            }
        }
    }

    // MARK: - The hero

    @ViewBuilder
    private var hero: some View {
        DetailHeroCard(state: state, sub: sub) {
            if let forecast = forecast {
                if let figure = countdown(forecast) {
                    DetailFigure(value: figure, caption: Text(ReadoutText.weatherCaption(forecast)), confidence: nil, emphasis: .underline)
                        // A countdown: it settles once and then runs down by itself, so its value is not a change in place.
                        .settles(at: "detail.weather.hero", value: 0)
                }
                HeroDrawing {
                    VStack(alignment: .leading, spacing: 10) {
                        Text("detail.weather.chart.title")
                            .notebookText(.sectionCaption)
                            .fixedSize(horizontal: false, vertical: true)
                        ForecastChart(readout: forecast, now: readouts.now)
                    }
                }
            } else if case .waiting = readouts.weather {
                VStack(alignment: .leading, spacing: 4) {
                    Text("home.weather.wait.lastNight")
                        .notebookText(.sectionCaption)
                        .fixedSize(horizontal: false, vertical: true)
                    Text("detail.weather.wait.lead")
                        .notebookText(.secondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
        }
        .inkWritesOnce(at: "detail.weather.headline", data: MotionFingerprint.of(forecast.flatMap { readout in countdown(readout) } != nil))
    }

    /// The forecast to draw: the rest of the day where the snapshot gives it, else the readout Home's strip comes from.
    private var forecast: WeatherReadout? {
        guard case .forecast(let readout) = readouts.weather else { return nil }
        return restOfDay ?? readout
    }

    /// The state now in words: the figure's energy band, or why there is none.
    private var state: Text {
        switch readouts.energy {
        case .reading(let readout): Text(ReadoutText.energyBand(readout.band))
        case .unknown: Text("home.energy.unknown")
        case .waiting: Text("home.entry.pending")
        }
    }

    /// One line under it: the forecast's headline ("Clear until 2:39 PM"), or where the energy comes from and until when.
    private var sub: Text? {
        if case .forecast(let readout) = readouts.weather {
            return ReadoutText.weatherTitle(readout.title)
        }
        return energyLead
    }

    /// One sentence: until when the figure keeps this, or why there is nothing to follow.
    private var energyLead: Text {
        switch readouts.energy {
        case .reading(let readout):
            if readout.heldBack { return Text("detail.energy.lead.heldBack") }
            switch readout.source {
            case .reported: return Text("detail.energy.lead.reported")
            case .estimated: return Text("detail.energy.lead.estimated")
            }
        case .unknown(let lastAnswerAt):
            return lastAnswerAt == nil ? Text("detail.energy.lead.unknown") : Text("detail.energy.lead.expired")
        case .waiting:
            return Text("home.energy.wait.context")
        }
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

    /// One plain sentence for the sky now and when it next changes.
    private func meansSentence(_ readout: WeatherReadout) -> Text {
        let change: Date? = readout.next.first?.start
        switch (readout.current, change) {
        case (.clear, let time?): return Text("detail.energy.means.clear.until \(time, format: .dateTime.hour().minute())")
        case (.clear, nil): return Text("detail.energy.means.clear.rest")
        case (.cloudy, let time?): return Text("detail.energy.means.cloudy.until \(time, format: .dateTime.hour().minute())")
        case (.cloudy, nil): return Text("detail.energy.means.cloudy.rest")
        case (.rain, let time?): return Text("detail.energy.means.rain.until \(time, format: .dateTime.hour().minute())")
        case (.rain, nil): return Text("detail.energy.means.rain.rest")
        }
    }

    // MARK: - Facts

    /// "Right now" (noted or estimated, and until when), then the next two changes of the sky.
    private var rows: [DetailRowItem] {
        var items: [DetailRowItem] = []
        if case .reading(let readout) = readouts.energy {
            items.append(DetailRowItem(
                label: Text("detail.energy.row.now"), value: ReadoutText.energyStamp(readout.source),
                note: ReadoutText.energyContext(readout)
            ))
        }
        if let forecast = forecast {
            for span in forecast.next.prefix(2) {
                let note: Text = span.end.map { end in Text("detail.weather.untilTime \(end, format: .dateTime.hour().minute())") }
                    ?? Text("detail.weather.intoEvening")
                items.append(DetailRowItem(
                    label: Text(ReadoutText.weatherThen(span.weather)), value: ReadoutText.time(span.start), isNumeric: true, note: note
                ))
            }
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
