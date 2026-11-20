import AgeEngine
import AppPresentation
import Foundation
import Insights
import ModelEngine
import SceneEngine
import SwiftUI
import VitalsCore

/// 首页读数与详情页的字（D-UI-8、D-UI-10 第 6–9、18 条）：纯函数给语义值，这里 `switch` 成目录键（`home.` / `detail.`，数字一律经占位符）。
/// 视图里不各自拼键：同一个说法只在这里写一次。
enum ReadoutText {

    // MARK: - The plain words (D-UI-19, decision 6), one set (outside review A-15, 20 November 2026)

    /// Recovery's state in plain words, by the slope's tier ("Fully recovered", "Steady", "A bit strained", "Strained"): the one
    /// set Home's note, the Notebook's card and ledger and the Recovery page say. Changed here, it changes everywhere.
    static func recoveryWord(_ slope: SlopeTier) -> LocalizedStringKey {
        switch slope {
        case .flat: "home.notebook.recovery.go"
        case .gentle: "home.notebook.recovery.steady"
        case .uphill: "home.notebook.recovery.care"
        case .steep: "home.notebook.recovery.recover"
        }
    }

    static func recoveryWord(_ tier: StatusTier) -> LocalizedStringKey {
        recoveryWord(SlopeTier(tier: tier))
    }

    /// A count of steps with its noun, "6,240 steps", and for one "One step", so that "1 steps" never shows (outside review A-23).
    static func steps(_ count: Int) -> Text {
        count == 1 ? Text("detail.scrub.oneStep") : Text("detail.scrub.steps \(Text(count, format: .number))")
    }

    /// A reading's plain name ("Recovery", "Energy", "Day so far", "You, today", "Body age"): Home's notes and the Notebook's cards.
    static func plainName(_ entry: HomeLayout.Entry) -> LocalizedStringKey {
        switch entry {
        case .energy, .weather: "home.notebook.name.energy"
        case .road: "home.notebook.name.road"
        case .slope: "home.notebook.name.slope"
        case .figureAge: "home.notebook.name.figureAge"
        case .bodyAge: "home.notebook.name.bodyAge"
        }
    }

    // MARK: - 坡度

    /// 首页与详情页的标题：坡 + 档（「Gentle slope · Steady」；D-UI-10 第 7 条之外的坡度说法，A9 的 resistance 在方法页）。
    static func slopeTitle(_ tier: StatusTier) -> LocalizedStringKey {
        switch tier {
        case .go: "home.slope.title.go"
        case .steady: "home.slope.title.steady"
        case .care: "home.slope.title.care"
        case .recover: "home.slope.title.recover"
        }
    }

    /// 坡度四档的坡名（详情页的四档表）。
    static func tierSlopeWord(_ slope: SlopeTier) -> LocalizedStringKey {
        switch slope {
        case .flat: "detail.slope.tier.flat"
        case .gentle: "detail.slope.tier.gentle"
        case .uphill: "detail.slope.tier.uphill"
        case .steep: "detail.slope.tier.steep"
        }
    }

    /// 坡度四档的档名（详情页的四档表）。
    static func tierWord(_ slope: SlopeTier) -> LocalizedStringKey {
        switch slope {
        case .flat: "detail.slope.tier.go"
        case .gentle: "detail.slope.tier.steady"
        case .uphill: "detail.slope.tier.care"
        case .steep: "detail.slope.tier.recover"
        }
    }

    /// 还没有坡度读数的标题。
    static func slopeWaitTitle(_ wait: SlopeReadout.Wait) -> LocalizedStringKey {
        switch wait {
        case .firstData: "home.slope.wait.firstData"
        case .lastNight: "home.slope.wait.lastNight"
        case .notAssessed: "home.slope.wait.notAssessed"
        }
    }

    /// 坡度不评估的原因（短语；完整的句子在 Insights 的 `ReportCopy`，读数区用短的）。
    static func hazeReason(_ reason: HazeReason) -> LocalizedStringKey {
        switch reason {
        case .unscorable: "home.slope.reason.unscorable"
        case .travelNotAssessed: "home.slope.reason.travel"
        case .weekWindowThin: "home.slope.reason.thinWeek"
        case .bandNotEstablished: "home.slope.reason.learning"
        case .stale: "home.slope.reason.stale"
        case .awaitingScore, .noSleepRecord, .watchWearLow, .appleDataUnavailable, .bodyAgeCalibrating: "home.slope.reason.other"
        }
    }

    /// HRV 相对平常范围（详情页事实行的小字）。
    static func bandWord(_ word: SlopeReadout.BandWord) -> LocalizedStringKey {
        switch word {
        case .below: "detail.slope.band.below"
        case .within: "detail.slope.band.within"
        case .above: "detail.slope.band.above"
        }
    }

    /// 图上的铅笔注（装饰，读屏不读）。
    static func bandNote(_ word: SlopeReadout.BandWord) -> LocalizedStringKey {
        switch word {
        case .below: "detail.slope.note.below"
        case .within: "detail.slope.note.within"
        case .above: "detail.slope.note.above"
        }
    }

    /// 置信的那个词（D-UI-10 第 5 条：坡度三档、早期估计一道）；刻痕数 → 词。
    static func confidenceWords(marks: Int) -> LocalizedStringKey {
        switch marks {
        case 3...: "home.confidence.high"
        case 2: "home.confidence.medium"
        default: "home.confidence.low"
        }
    }

    // MARK: - 天气

    /// 「Clear / Cloudy / Rain until 2:10 PM」或「… for the rest of the day」（D-UI-10 第 6 条）。
    static func weatherTitle(_ title: WeatherReadout.Title) -> Text {
        switch title {
        case .until(let weather, let date):
            weatherUntil(weather, date: date)
        case .restOfDay(let weather):
            Text(weatherRestOfDay(weather))
        }
    }

    /// 「Clear until 2:10 PM」(the weather title, and each stretch the forecast chart speaks).
    static func weatherUntil(_ weather: Weather, date: Date) -> Text {
        switch weather {
        case .clear: Text("home.weather.until.clear \(date, format: .dateTime.hour().minute())")
        case .cloudy: Text("home.weather.until.cloudy \(date, format: .dateTime.hour().minute())")
        case .rain: Text("home.weather.until.rain \(date, format: .dateTime.hour().minute())")
        }
    }

    /// The sky's strip in words, stretch by stretch: "Clear until 2:40 PM, Cloudy until 5:00 PM, Rain for the rest of today"
    /// (VoiceOver's words for the Notebook's sky bar, which is hidden from it; outside review A-9). Nil without a stretch.
    static func skySpoken(_ strip: [WeatherReadout.Span]) -> Text? {
        var spoken: Text?
        for span in strip {
            let words: Text = span.end.map { end in weatherUntil(span.weather, date: end) } ?? Text(weatherRestOfDay(span.weather))
            spoken = spoken.map { earlier in Text("home.notebook.join \(earlier) \(words)") } ?? words
        }
        return spoken
    }

    private static func weatherRestOfDay(_ weather: Weather) -> LocalizedStringKey {
        switch weather {
        case .clear: "home.weather.rest.clear"
        case .cloudy: "home.weather.rest.cloudy"
        case .rain: "home.weather.rest.rain"
        }
    }

    /// 天气词（详情页事实行与色条上的小型大写）。
    static func weatherWord(_ weather: Weather) -> LocalizedStringKey {
        switch weather {
        case .clear: "detail.weather.word.clear"
        case .cloudy: "detail.weather.word.cloudy"
        case .rain: "detail.weather.word.rain"
        }
    }

    /// 「Then cloudy」（详情页第一行事实）。
    static func weatherThen(_ weather: Weather) -> LocalizedStringKey {
        switch weather {
        case .clear: "detail.weather.then.clear"
        case .cloudy: "detail.weather.then.cloudy"
        case .rain: "detail.weather.then.rain"
        }
    }

    /// 大读数下的说明：此刻天气到下一次换天气还有多久。
    static func weatherCaption(_ readout: WeatherReadout) -> LocalizedStringKey {
        guard readout.remaining != nil else { return "detail.weather.caption.rest" }
        switch readout.current {
        case .clear: return "detail.weather.caption.clear"
        case .cloudy: return "detail.weather.caption.cloudy"
        case .rain: return "detail.weather.caption.rain"
        }
    }

    /// 页边图标：此刻的天气本身就是一张预报（没有预报画 `pending`）。
    static func weatherMark(_ weather: Weather?) -> NotebookMark {
        weather.map(NotebookMark.weather) ?? .pending
    }

    // MARK: - Energy (LP4 Step C)

    /// The figure's energy band in words (the Energy entry's sentence and its page's title).
    static func energyBand(_ band: SpiritBand) -> LocalizedStringKey {
        switch band {
        case .high: "home.energy.band.high"
        case .steady: "home.energy.band.steady"
        case .low: "home.energy.band.low"
        case .drained: "home.energy.band.drained"
        }
    }

    // MARK: - Today's age (the daily age's phase 2)

    /// "A child's day", "A grown-up's day", "An old-timer's day".
    static func figureAgeTitle(_ level: FigureAgeLevel) -> LocalizedStringKey {
        switch level {
        case .child: "home.figureAge.child"
        case .middle: "home.figureAge.middle"
        case .old: "home.figureAge.old"
        }
    }

    /// The morning record's one-line reason (design note §8): the stand-out part in the level's direction, or the override.
    static func figureAgeReason(_ readout: FigureAgeReadout) -> LocalizedStringKey {
        switch (readout.level, readout.shownReason) {
        case (.child, .nightHeart): "home.figureAge.reason.child.nightHeart"
        case (.child, .sleepLength): "home.figureAge.reason.child.sleepLength"
        case (.child, .movement): "home.figureAge.reason.child.movement"
        case (.child, _): "home.figureAge.reason.child.usual"
        case (.middle, .travel): "home.figureAge.reason.middle.travel"
        case (.middle, _): "home.figureAge.reason.middle.usual"
        case (.old, .nightHeart): "home.figureAge.reason.old.nightHeart"
        case (.old, .sleepLength): "home.figureAge.reason.old.sleepLength"
        case (.old, .lateBedtime): "home.figureAge.reason.old.lateBedtime"
        case (.old, .movement): "home.figureAge.reason.old.movement"
        case (.old, .strain): "home.figureAge.reason.old.strain"
        case (.old, .unwell): "home.figureAge.reason.old.unwell"
        case (.old, _): "home.figureAge.reason.old.usual"
        }
    }

    /// The record time: "Noted 2:40 PM" for an answer, "Estimated" for the body's prediction (LP4: text must say so).
    static func energyStamp(_ source: SpiritReadout.Source) -> Text {
        switch source {
        case .reported(_, let observedAt?):
            Text("home.energy.noted \(observedAt, format: .dateTime.hour().minute())")
        case .reported(_, nil):
            Text("home.energy.noted.now")
        case .estimated:
            Text("home.energy.estimated")
        }
    }

    /// The line under the sentence: until when it holds, and on a strain day that the figure is kept steady.
    static func energyContext(_ readout: SpiritReadout) -> Text? {
        if readout.heldBack { return Text("home.energy.heldBack") }
        guard let until = readout.until else { return nil }
        switch readout.source {
        case .reported:
            return Text("home.energy.until \(until, format: .dateTime.hour().minute())")
        case .estimated:
            return Text("home.energy.estimated.until \(until, format: .dateTime.hour().minute())")
        }
    }

    /// Neither an answer nor an estimate: the expired answer's time if there was one today, else where to answer.
    static func energyUnknownContext(lastAnswerAt: Date?) -> Text {
        guard let lastAnswerAt else { return Text("home.energy.unknown.context") }
        return Text("home.energy.expired \(lastAnswerAt, format: .dateTime.hour().minute())")
    }

    // MARK: - 身体年龄

    /// 标题按呈现类别（D-UI-10 第 7 条，R-P7-33：差 4 年以内说持平）。
    static func bodyAgeTitle(_ figures: BodyAgeFigures) -> Text {
        switch figures.presentation {
        case .onParWithPeers: Text("home.bodyAge.onPar")
        case .youngerThanPeers: Text("home.bodyAge.younger \(abs(figures.delta))")
        case .olderThanPeers: Text("home.bodyAge.older \(abs(figures.delta))")
        }
    }

    /// What moves it 的项名。
    static func ageMetric(_ metric: AgeMetric) -> LocalizedStringKey {
        switch metric {
        case .vo2Max: "detail.bodyAge.metric.vo2Max"
        case .sleepRHR: "detail.bodyAge.metric.sleepRHR"
        case .sleepRegularity: "detail.bodyAge.metric.sleepRegularity"
        case .walkingSpeed: "detail.bodyAge.metric.walkingSpeed"
        }
    }

    /// What moves it 的影响词；恰好落在参照点上的不写词（D-UI-10 第 7 条：不写 neutral）。
    static func ageEffect(_ effect: BodyAgeFigures.Effect) -> LocalizedStringKey? {
        switch effect {
        case .helps: "detail.bodyAge.effect.helps"
        case .addsYears: "detail.bodyAge.effect.addsYears"
        case .notCounted: "detail.bodyAge.effect.notCounted"
        case .noEffect: nil
        }
    }

    // MARK: - 数据来源

    static func source(_ source: DataSourceRows.Source) -> LocalizedStringKey {
        switch source {
        case .whoop: "detail.source.whoop"
        case .appleWatch: "detail.source.appleWatch"
        case .iPhone: "detail.source.iPhone"
        case .healthApp: "detail.source.healthApp"
        }
    }

    static func sourceInput(_ input: DataSourceRows.Input) -> LocalizedStringKey {
        switch input {
        case .overnightHRV: "detail.input.overnightHRV"
        case .sleepingHeartRate: "detail.input.sleepingHeartRate"
        case .wakeTime: "detail.input.wakeTime"
        case .lastNightsSleep: "detail.input.lastNightsSleep"
        case .workouts: "detail.input.workouts"
        case .daytimeHeartRate: "detail.input.daytimeHeartRate"
        case .cardioFitness: "detail.input.cardioFitness"
        case .sleepRegularity: "detail.input.sleepRegularity"
        case .walkingSpeed: "detail.input.walkingSpeed"
        case .steps: "detail.input.steps"
        }
    }

    /// 一行来源用到的输入连成一句（「Overnight HRV · Sleeping heart rate」）：每两项经 `detail.source.join` 接上（译文自己定连接符）。
    static func inputs(_ inputs: [DataSourceRows.Input]) -> Text {
        guard let first = inputs.first else { return Text(verbatim: "") }
        var text = Text(sourceInput(first))
        for input in inputs.dropFirst() {
            text = Text("detail.source.join \(text) \(Text(sourceInput(input)))")
        }
        return text
    }

    // MARK: - 数与时刻

    /// 「7 h 20 min」（时长；分钟四舍五入）。
    static func duration(_ parts: DurationParts) -> Text {
        Text("home.duration \(parts.hours) \(parts.minutes)")
    }

    /// 时刻「2:10 PM」（按注入的语言环境）。
    static func time(_ date: Date) -> Text {
        Text(date, format: .dateTime.hour().minute())
    }

    /// 日子「Oct 3」。
    static func shortDay(_ date: Date) -> Text {
        Text(date, format: .dateTime.month(.abbreviated).day())
    }

    /// 日子「Mon, Oct 6」。
    static func weekdayDay(_ date: Date) -> Text {
        Text(date, format: .dateTime.weekday(.abbreviated).month(.abbreviated).day())
    }

    /// 两个整数的区间「41–55」（en dash；数是印上去的，不进目录）。
    static func range(_ range: ClosedRange<Int>) -> Text {
        Text(verbatim: "\(range.lowerBound)\u{2013}\(range.upperBound)")
    }
}

/// 字里要的引擎常数（D-UI-10 第 18 条：读数区的常数取引擎常量作占位符，不写死；一处改处处跟着改）。计算属性、主线程隔离：
/// 图的窗长取首页读数模型（`@MainActor`）的常量。
@MainActor
enum ReadoutConstants {
    /// 坡度的比较量：近 7 夜的滚动均值。
    static var rollingNights: Int { EngineParameters.SWC.rollingWindowCycles }
    /// 平常范围：近 28 夜（4 周）。
    static var usualWeeks: Int { EngineParameters.SWC.recomputeWindowCycles / 7 }
    /// 今天的路：睡不到 6 小时，起点往后挪（位置阶梯的短睡阈值）。
    static var shortSleepHours: Int { Int(AgeParameters.Microlife.Sleep.shortThreshold / 3_600) }
    /// 校准门「近 8 周」的窗与豁免时点。
    static var gateWindowWeeks: Int { AgeParameters.Display.CalibrationExit.sampleWindowDays / 7 }
    /// 坡度详情页的图：最近 28 夜。
    static var hrvChartNights: Int { HomeReadoutsModel.hrvChartNights }
    /// 身体年龄详情页的图：最近 12 周。
    static var bodyAgeChartWeeks: Int { HomeReadoutsModel.bodyAgeChartWeeks }
}

extension LocalDay {
    /// 这一天的当地零点（显示用）：按公历建、只取调用方日历的时区（`LocalDay` 是公历年月日，同 `WeekIndexDate.mondayStart`）；
    /// 显示时交给日期格式，按本人的日历与语言写出来。算不出时 nil。
    func startDate(in calendar: Calendar) -> Date? {
        var gregorian = Calendar(identifier: .gregorian)
        gregorian.timeZone = calendar.timeZone
        return gregorian.date(from: DateComponents(year: year, month: month, day: day))
    }
}
