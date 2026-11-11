import AppPresentation
import SceneEngine
import SwiftUI

/// 天气详情页（样稿 field-notebook 的 `weatherSheet`、night-and-home-states 的 `weatherWaitSheet`；D-UI-10 第 5、6、10 条）：
/// 标题「Clear until 2:10 PM」、到下一次换天气还有多久、接下来两次换天气、今天剩下的时段条、怎么算的、预报记分卡（命中率与两个基线的
/// 横条 + 结论句，`ForecastScorecardCopy`）、数据来源。不画置信、不做「6 点后不那么准」（第 5 条）。还没有预报时说它从昨晚的睡眠开始。
///
/// On the aged pad (D-UI-15 v3, after the slope page), three cards under the header: the headline (the title, the time left),
/// the facts (the next two changes, a printed rule, "Rest of today"), and the method ("How it's figured", a printed rule, "How
/// often it's right"). The data source sits on the sheet. The page passes no `title` to the frame: the title is on the first
/// card.
struct WeatherDetailPage: View {
    let readouts: HomeReadouts
    let model: HomeReadoutsModel
    /// 画面那张快照（`SceneScreenModel.drawnSnapshot`）：「Rest of today」的色条另按它取到预报的右端（首页的色条只看 8 小时）。
    let drawn: SceneSnapshot?
    let close: NotebookCloseAction

    var body: some View {
        switch readouts.weather {
        case .forecast(let readout):
            DetailSheetFrame(
                mark: ReadoutText.weatherMark(readout.current), label: Text(HomeLayout.Entry.weather.labelKey),
                stamp: Text("detail.weather.forecastAt \(readout.forecastAt, format: .dateTime.hour().minute())"), close: close,
                identifier: AccessibilityID.Detail.sheet
            ) {
                WeatherForecastBody(title: ReadoutText.weatherTitle(readout.title), readout: restOfDay ?? readout, now: readouts.now,
                                    model: model)
                    .modifier(NotebookContainerIdentifier(identifier: AccessibilityID.Detail.page(HomeLayout.Entry.weather.rawValue)))
            }
        case .waiting:
            DetailSheetFrame(
                mark: .pending, label: Text(HomeLayout.Entry.weather.labelKey), stamp: Text("detail.stamp.onHold"), close: close,
                identifier: AccessibilityID.Detail.sheet
            ) {
                WeatherWaitingBody(title: Text(waitTitle), model: model)
                    .modifier(NotebookContainerIdentifier(identifier: AccessibilityID.Detail.page(HomeLayout.Entry.weather.rawValue)))
            }
        }
    }

    private var waitTitle: LocalizedStringKey { "home.weather.wait.lastNight" }

    /// 同一张快照、同一刻的预报，色条一直到预报的右端（习惯入睡；`WeatherReadout.make` 的 `stripHours: .infinity`）。
    private var restOfDay: WeatherReadout? {
        guard case .forecast(let readout)? = model.weather(drawn: drawn, at: readouts.now, stripHours: .infinity) else { return nil }
        return readout
    }
}

/// 有预报时的正文。
private struct WeatherForecastBody: View {
    let title: Text
    let readout: WeatherReadout
    let now: Date
    let model: HomeReadoutsModel

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            DetailPiece(seed: DetailPieces.headline) {
                DetailPageTitle(title)
                DetailFigure(value: hero, caption: Text(ReadoutText.weatherCaption(readout)), confidence: nil, emphasis: .underline)
                    // A countdown: it settles once and then runs down by itself, so its value is not a change in place.
                    .settles(at: "detail.weather.hero", value: 0)
            }
            .inkWritesOnce(at: "detail.weather.headline", data: MotionFingerprint.of(hero != nil))
            DetailPiece(seed: DetailPieces.facts, startsWithSection: facts.isEmpty) {
                if !facts.isEmpty {
                    DetailFacts(facts: facts, rules: [])
                    DetailPartRule()
                }
                DetailSection(Text("detail.weather.chart.title"), note: span) {
                    ForecastChart(readout: readout, now: now)
                }
            }
            WeatherMethodPiece(model: model)
            DetailSheetSection {
                DataSourceSection(rows: model.dataSources(for: .weather), showsDataByWhoop: model.showsDataByWhoop(for: .weather))
            }
        }
    }

    /// 「4 h 10 m」（不足一分钟写「1 m」，同首页）；不再换天气时没有大读数（标题已说「for the rest of the day」）。
    private var hero: HeroValue? {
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

    /// 接下来两次换天气：「Then cloudy 2:10 PM · Until 8:00 PM」「Then rain 7:50 PM · Into the evening」。
    private var facts: [DetailFact] {
        readout.next.prefix(2).map { span in
            DetailFact(
                label: Text(ReadoutText.weatherThen(span.weather)),
                value: ReadoutText.time(span.start),
                unit: nil,
                note: span.end.map { end in Text("detail.weather.untilTime \(end, format: .dateTime.hour().minute())") }
                    ?? Text("detail.weather.intoEvening")
            )
        }
    }

    /// 「10:00 AM – 10:00 PM」。
    private var span: Text {
        Text("detail.span \(ReadoutText.time(now)) \(ReadoutText.time(readout.stripEnd))")
    }
}

/// 还没有预报时的正文。
private struct WeatherWaitingBody: View {
    let title: Text
    let model: HomeReadoutsModel

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            DetailPiece(seed: DetailPieces.headline) {
                DetailPageTitle(title)
                DetailLead(Text("detail.weather.wait.lead"))
            }
            WeatherMethodPiece(model: model)
            DetailSheetSection {
                DataSourceSection(rows: model.dataSources(for: .weather), showsDataByWhoop: model.showsDataByWhoop(for: .weather))
            }
        }
    }
}

/// The method's card, with or without a forecast: "How it's figured", then, once the scorecard lines are read, a printed rule
/// and "How often it's right".
private struct WeatherMethodPiece: View {
    let model: HomeReadoutsModel

    var body: some View {
        DetailPiece(seed: DetailPieces.chart, startsWithSection: true) {
            HowItsFigured(Text("detail.weather.how"))
            if ScorecardSection.isShown(model) {
                DetailPartRule()
                ScorecardSection(model: model)
            }
        }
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
