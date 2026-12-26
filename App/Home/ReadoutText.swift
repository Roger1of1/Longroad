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
///
/// The words are those of D-UI-25 (25 December 2026; `docs/plans/2026-12-24-clear-first-minute.md`, section 2.1): recovery is Good, Normal,
/// Low or Very low; energy is High, Medium or Low; the person is like a kid, the usual self or looking old, never an age; steps are
/// steps. `ClearWordsCatalogTests` keeps the words they replaced from coming back.
enum ReadoutText {

    // MARK: - The plain words (D-UI-19, decision 6), one set (outside review A-15, 20 November 2026)

    /// Recovery's state in plain words, by the slope's tier ("Good", "Normal", "Low", "Very low"): the one set the cards, the
    /// week's ledger, the Recovery page's road, the tour and Settings say. Changed here, it changes everywhere.
    static func recoveryWord(_ slope: SlopeTier) -> LocalizedStringKey {
        switch slope {
        case .go: "home.notebook.recovery.go"
        case .steady: "home.notebook.recovery.steady"
        case .care: "home.notebook.recovery.care"
        case .recover: "home.notebook.recovery.recover"
        }
    }

    static func recoveryWord(_ tier: StatusTier) -> LocalizedStringKey {
        recoveryWord(SlopeTier(tier: tier))
    }

    /// A count of steps with its noun, "6,240 steps", and for one "One step", so that "1 steps" never shows (outside review A-23).
    static func steps(_ count: Int) -> Text {
        count == 1 ? Text("detail.scrub.oneStep") : Text("detail.scrub.steps \(Text(count, format: .number))")
    }

    /// The line under today's steps: "About 9,100 by bedtime"; nil where nothing more is on the way (`RoadReadout.byBedtime`).
    static func byBedtime(_ readout: RoadReadout) -> Text? {
        readout.byBedtime.map { steps in Text("home.road.byBedtime \(Text(steps, format: .number))") }
    }

    /// A reading's plain name on its card in Details ("Energy", "Steps", "Last night", "Recovery", "Body age"). The person's card is
    /// called by the time it speaks of; the page behind it has a name of its own (`pageName`).
    static func plainName(_ entry: HomeLayout.Entry) -> LocalizedStringKey {
        switch entry {
        case .energy, .weather: "home.notebook.name.energy"
        case .road: "home.notebook.name.road"
        case .slope: "home.notebook.name.slope"
        case .figureAge: "home.notebook.name.figureAge"
        case .bodyAge: "home.notebook.name.bodyAge"
        }
    }

    /// The name at the top of a page: the card's, but "You today" for the person, as the action that opens the page from Home's picture
    /// says it (`ScenePart.pageName`).
    static func pageName(_ entry: HomeLayout.Entry) -> LocalizedStringKey {
        entry == .figureAge ? entry.labelKey : plainName(entry)
    }

    // MARK: - 坡度

    /// The slope as the picture draws it ("Downhill"), where a slope and its meaning stand side by side (the tour, Settings).
    static func tierSlopeWord(_ slope: SlopeTier) -> LocalizedStringKey {
        switch slope {
        case .go: "detail.slope.tier.downhill"
        case .steady: "detail.slope.tier.flat"
        case .care: "detail.slope.tier.uphill"
        case .recover: "detail.slope.tier.steep"
        }
    }

    /// 还没有坡度读数的标题, chosen by what is missing (`SlopeReadout.Wait.kind`).
    static func slopeWaitTitle(_ wait: SlopeReadout.Wait) -> LocalizedStringKey {
        switch wait.kind {
        case .waiting: "home.slope.wait.lastNight"
        case .learning: "home.slope.wait.learning"
        case .noReading: "home.slope.wait.none"
        }
    }

    /// 坡度不评估的原因（短语；完整的句子在 Insights 的 `ReportCopy`，读数区用短的）。Of a day that gets no reading; the first weeks have
    /// their own title and line. The Recovery page's own words (`RecoveryPage.why`).
    static func hazeReason(_ reason: HazeReason) -> LocalizedStringKey {
        LocalizedStringKey(RecoveryPage.why(reason).key)
    }

    /// Where the week's average stands against the person's usual range ("Inside your usual"): Details' second line, the Recovery
    /// page's row and the pencil note in its chart.
    static func bandWord(_ word: SlopeReadout.BandWord) -> LocalizedStringKey {
        switch word {
        case .below: "detail.slope.band.below"
        case .within: "detail.slope.band.within"
        case .above: "detail.slope.band.above"
        }
    }

    /// The recovery card's second line in Details (`RecoveryCardNote`).
    static func recoveryNote(_ note: RecoveryCardNote) -> LocalizedStringKey {
        switch note {
        case .band(let word): bandWord(word)
        case .roughNight(weekIsGood: true): "home.notebook.recovery.roughNight.good"
        case .roughNight(weekIsGood: false): "home.notebook.recovery.roughNight.normal"
        case .goodNight: "home.notebook.recovery.goodNight"
        }
    }

    // MARK: - 天气

    // Every time in these sentences is said to the quarter hour: give them the forecast `asSaid(at:calendar:)`.

    /// The sky as energy: "High energy until about 2:45 PM", or "... for the rest of the day" (D-UI-10 item 6; the words of D-UI-25).
    static func weatherTitle(_ title: WeatherReadout.Title) -> Text {
        switch title {
        case .until(let weather, let date):
            weatherUntil(weather, date: date)
        case .restOfDay(let weather):
            Text(weatherRestOfDay(weather))
        }
    }

    /// "High energy until about 2:45 PM" (the sky's title, and each stretch the forecast chart speaks).
    static func weatherUntil(_ weather: Weather, date: Date) -> Text {
        switch weather {
        case .clear: Text("home.weather.until.clear \(date, format: .dateTime.hour().minute())")
        case .cloudy: Text("home.weather.until.cloudy \(date, format: .dateTime.hour().minute())")
        case .rain: Text("home.weather.until.rain \(date, format: .dateTime.hour().minute())")
        }
    }

    /// The day's strip in words, stretch by stretch: "High energy until about 2:45 PM, Medium energy until about 5:00 PM, Low energy
    /// for the rest of the day" (VoiceOver's words for the strip in Details, which is hidden from it; outside review A-9). Nil
    /// without a stretch.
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

    /// The energy a sky stands for, in one word ("High"), on the strips.
    static func weatherWord(_ weather: Weather) -> LocalizedStringKey {
        switch weather {
        case .clear: "detail.weather.word.clear"
        case .cloudy: "detail.weather.word.cloudy"
        case .rain: "detail.weather.word.rain"
        }
    }

    /// "Then medium energy": what comes next.
    static func weatherThen(_ weather: Weather) -> LocalizedStringKey {
        switch weather {
        case .clear: "detail.weather.then.clear"
        case .cloudy: "detail.weather.then.cloudy"
        case .rain: "detail.weather.then.rain"
        }
    }

    /// What the countdown runs down to ("Until your energy dips").
    static func weatherCaption(_ current: Weather) -> LocalizedStringKey {
        switch current {
        case .clear: "detail.weather.caption.clear"
        case .cloudy: "detail.weather.caption.cloudy"
        case .rain: "detail.weather.caption.rain"
        }
    }

    /// 页边图标：此刻的天气本身就是一张预报（没有预报画 `pending`）。
    static func weatherMark(_ weather: Weather?) -> NotebookMark {
        weather.map(NotebookMark.weather) ?? .pending
    }

    // MARK: - Energy (LP4 Step C)

    /// How much energy there is ("High energy"), whatever says so: the sky or the person's own answer. Three words; the picture's two lowest
    /// bands share one, as everywhere (`EnergyWord`).
    static func energyWord(_ energy: EnergyWord) -> LocalizedStringKey {
        switch energy {
        case .high: "home.energy.band.high"
        case .medium: "home.energy.band.medium"
        case .low: "home.energy.band.low"
        }
    }

    /// The energy a sky stands for ("High energy").
    static func energyTitle(_ weather: Weather) -> LocalizedStringKey { energyWord(EnergyWord(weather)) }

    /// Until about when the sky's energy holds: "Until about 2:45 PM", or "For the rest of the day".
    static func energyUntil(_ title: WeatherReadout.Title) -> Text {
        switch title {
        case .until(_, let date): Text("home.energy.until \(date, format: .dateTime.hour().minute())")
        case .restOfDay: Text("home.energy.restOfDay")
        }
    }

    /// The person's energy in words ("High energy").
    static func energyBand(_ band: SpiritBand) -> LocalizedStringKey { energyWord(EnergyWord(band)) }

    // MARK: - Last night

    /// The line under last night's hours in Details (`NightCardLine`): "Less than your usual 7 h 36", or the record's reason.
    static func nightLine(_ line: NightCardLine, locale: Locale) -> Text {
        switch line {
        case .less(let usual): Text("home.notebook.night.less \(hours(usual, locale))")
        case .more(let usual): Text("home.notebook.night.more \(hours(usual, locale))")
        case .about(let usual): Text("home.notebook.night.about \(hours(usual, locale))")
        case .reason(let person): Text(figureAgeReason(person))
        }
    }

    /// A length of time inside a sentence: "5 h 50", "8 h" (`CatalogLine.duration`, as Home's facts write it).
    static func hours(_ parts: DurationParts, _ locale: Locale) -> String {
        CatalogLine.duration(parts).words(locale)
    }

    // MARK: - You today (the person in the picture)

    /// "Like a kid today", "Your usual self today", "Looking old today": how the person looks, never an age.
    static func figureAgeTitle(_ level: FigureAgeLevel) -> LocalizedStringKey {
        switch level {
        case .child: "home.figureAge.child"
        case .middle: "home.figureAge.middle"
        case .old: "home.figureAge.old"
        }
    }

    /// The same on any day of the week, without "today" ("Looking old"): the week's rows as VoiceOver reads them.
    static func figureAgeLook(_ level: FigureAgeLevel) -> LocalizedStringKey {
        switch level {
        case .child: "home.figureAge.look.child"
        case .middle: "home.figureAge.look.middle"
        case .old: "home.figureAge.look.old"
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

    /// What is said of one of the seven nights on the page You today when its bar is touched (`NightBars.Telling`): "Thursday: 5h 40m asleep,
    /// less than usual". The last one is "Last night".
    static func night(_ night: NightBars.Night, calendar: Calendar, locale: Locale) -> Text {
        let name: Text = night.day.isToday ? Text("detail.lastNight") : weekday(night.day, calendar: calendar)
        switch night.telling {
        case .less(let slept): return Text("detail.figureAge.night.less \(name) \(hours(slept, locale))")
        case .more(let slept): return Text("detail.figureAge.night.more \(name) \(hours(slept, locale))")
        case .asUsual(let slept): return Text("detail.figureAge.night.usual \(name) \(hours(slept, locale))")
        case .hours(let slept): return Text("detail.figureAge.night.hours \(name) \(hours(slept, locale))")
        case .reason(let slept?):
            return Text("detail.figureAge.night.reason \(dayReason(night.day, calendar: calendar)) \(hours(slept, locale))")
        case .reason(nil), .nothing: return dayReason(night.day, calendar: calendar)
        }
    }

    /// The weekday the person woke on ("Tuesday").
    private static func weekday(_ day: FigureAgePage.Day, calendar: Calendar) -> Text {
        day.wakeDay.startDate(in: calendar).map { date in Text(date, format: .dateTime.weekday(.wide)) } ?? Text(verbatim: "–")
    }

    /// Why one of the last seven days looked as it did, named by the weekday the person woke on: "Tuesday: you slept less".
    static func dayReason(_ day: FigureAgePage.Day, calendar: Calendar) -> Text {
        let name: Text = day.isToday ? Text("home.today.label.today") : weekday(day, calendar: calendar)
        guard let recorded = day.recorded else { return Text("detail.figureAge.day.none \(name)") }
        switch (recorded.level, recorded.shownReason) {
        case (.child, .sleepLength): return Text("detail.figureAge.day.sleptMore \(name)")
        case (.child, .nightHeart): return Text("detail.figureAge.day.goodRest \(name)")
        case (.child, .movement): return Text("detail.figureAge.day.movedMore \(name)")
        case (.child, _): return Text("detail.figureAge.day.better \(name)")
        case (.middle, .travel): return Text("detail.figureAge.day.travelling \(name)")
        case (.middle, _): return Text("detail.figureAge.day.usual \(name)")
        case (.old, .sleepLength): return Text("detail.figureAge.day.sleptLess \(name)")
        case (.old, .nightHeart): return Text("detail.figureAge.day.poorRest \(name)")
        case (.old, .lateBedtime): return Text("detail.figureAge.day.lateToBed \(name)")
        case (.old, .movement): return Text("detail.figureAge.day.movedLess \(name)")
        case (.old, .strain): return Text("detail.figureAge.day.hardNights \(name)")
        case (.old, .unwell): return Text("detail.figureAge.day.unwell \(name)")
        case (.old, _): return Text("detail.figureAge.day.worse \(name)")
        }
    }

    /// What VoiceOver adds to `dayReason`: how the person looked ("Looking old"); nil on a day of the usual self, whose reason says so.
    static func dayLook(_ day: FigureAgePage.Day) -> Text? {
        guard let level = day.level, level != .middle else { return nil }
        return Text(figureAgeLook(level))
    }

    /// An answer to "And your energy?" in the words it was given in ("Very high"), 1 to 5.
    static func energyAnswer(_ value: Int) -> LocalizedStringKey {
        switch value {
        case ...1: "scene.checkIn.energy.veryLow"
        case 2: "scene.checkIn.energy.low"
        case 3: "scene.checkIn.energy.medium"
        case 4: "scene.checkIn.energy.high"
        default: "scene.checkIn.energy.veryHigh"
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

    /// The line under the sentence: until about when it holds, and on a day of strain that the picture stays at medium at most.
    static func energyContext(_ readout: SpiritReadout, at now: Date, calendar: Calendar) -> Text? {
        if readout.heldBack { return Text("home.energy.heldBack") }
        return readout.until.map { until in
            let shown: Date = ApproximateClock.quarterHour(until, after: now, calendar: calendar)
            return Text("home.energy.until \(shown, format: .dateTime.hour().minute())")
        }
    }

    /// Neither an answer nor an estimate: the expired answer's time if there was one today, else where to answer.
    static func energyUnknownContext(lastAnswerAt: Date?) -> Text {
        guard let lastAnswerAt else { return Text("home.energy.unknown.context") }
        return Text("home.energy.expired \(lastAnswerAt, format: .dateTime.hour().minute())")
    }

    // MARK: - 身体年龄

    /// The number: the body age in whole years; without a birthday the difference with its sign ("−3"). Its unit is
    /// `home.unit.years` everywhere.
    static func bodyAgeNumber(_ figures: BodyAgeFigures) -> Text {
        if let years = figures.point { return Text(years, format: .number) }
        return Text(figures.delta, format: .number.sign(strategy: .always(includingZero: false)))
    }

    /// The line beside the number where the real age is not named (the classic Home's entry; the Notebook's card without a
    /// birthday): "3 years younger than your real age". It says the difference the number shows, to the year
    /// (`BodyAgeFigures.comparison`).
    static func bodyAgeTitle(_ figures: BodyAgeFigures) -> Text {
        switch figures.comparison {
        case .younger(let years):
            years == 1 ? Text("home.bodyAge.younger.one \(years)") : Text("home.bodyAge.younger \(years)")
        case .older(let years):
            years == 1 ? Text("home.bodyAge.older.one \(years)") : Text("home.bodyAge.older \(years)")
        case .same:
            Text("home.bodyAge.same")
        }
    }

    /// The page's line over the number; without a birthday the number is a difference, and the line says so.
    static func bodyAgeLead(_ figures: BodyAgeFigures) -> LocalizedStringKey {
        figures.point == nil ? "detail.bodyAge.lead.difference" : "detail.bodyAge.lead"
    }

    /// The line under the number, with the real age in it (the page, the Notebook's card): "3 years younger than your real age,
    /// 36". Nil without a birthday.
    static func bodyAgeLine(_ figures: BodyAgeFigures) -> Text? {
        guard let age = figures.actualAge else { return nil }
        switch figures.comparison {
        case .younger(let years):
            return years == 1 ? Text("detail.bodyAge.younger.one \(years) \(age)") : Text("detail.bodyAge.younger \(years) \(age)")
        case .older(let years):
            return years == 1 ? Text("detail.bodyAge.older.one \(years) \(age)") : Text("detail.bodyAge.older \(years) \(age)")
        case .same:
            return Text("home.bodyAge.same")
        }
    }

    /// The page's three lines as VoiceOver reads them, in one sentence: "By our formula, your body age is 33. 3 years younger than
    /// your real age, 36."
    static func bodyAgeSpoken(_ figures: BodyAgeFigures) -> Text {
        let lead: Text = Text(bodyAgeLead(figures))
        guard let line = bodyAgeLine(figures) else {
            let number: Text = Text("home.notebook.valueUnit \(bodyAgeNumber(figures)) \(Text("home.unit.years"))")
            return Text("detail.bodyAge.a11y.difference \(lead) \(number)")
        }
        return Text("detail.bodyAge.a11y \(lead) \(bodyAgeNumber(figures)) \(line)")
    }

    /// "Week of Oct 6": the week the number is from, by its Monday. Not the day it was worked out: a first number comes on any day
    /// of the week, and so does a new formula's (`WeeklyAgeRhythm`).
    static func bodyAgeWeek(_ figures: BodyAgeFigures, calendar: Calendar) -> Text? {
        WeekIndexDate.mondayStart(ofWeek: figures.weekIndex, calendar: calendar).map { monday in
            Text("detail.bodyAge.week \(monday, format: .dateTime.month(.abbreviated).day())")
        }
    }

    /// What stands in the number's place while there is none.
    static func bodyAgeWait(_ wait: BodyAgeFigures.Wait) -> LocalizedStringKey {
        switch wait {
        case .profile: "home.bodyAge.wait.profile"
        case .nights: "home.bodyAge.wait.nights"
        case .cardioFitness: "home.bodyAge.wait.cardioFitness"
        case .notRead: "home.entry.pending"
        }
    }

    /// The name of a signal body age is worked out from.
    static func ageMetric(_ metric: AgeMetric) -> LocalizedStringKey {
        switch metric {
        case .vo2Max: "detail.bodyAge.metric.vo2Max"
        case .sleepRHR: "detail.bodyAge.metric.sleepRHR"
        case .sleepRegularity: "detail.bodyAge.metric.sleepRegularity"
        case .walkingSpeed: "detail.bodyAge.metric.walkingSpeed"
        }
    }

    /// What that signal does to the number.
    static func ageEffect(_ effect: BodyAgeFigures.Effect) -> LocalizedStringKey {
        switch effect {
        case .younger: "detail.bodyAge.effect.younger"
        case .older: "detail.bodyAge.effect.older"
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

    /// A length of time as VoiceOver says it, the units in full: "7 hours, 20 minutes".
    static func spokenDuration(_ parts: DurationParts) -> Text {
        let seconds: Int = parts.hours * 3_600 + parts.minutes * 60
        return Text(Duration.seconds(seconds), format: .units(allowed: [.hours, .minutes], width: .wide))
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
