import AgeEngine
import AppCore
import Foundation
import Ingestion
import Insights
import Observation
import os
import SceneEngine
import VitalsCore

/// 首页四条读数与四个详情页的模型（例外 E6；D-UI-8 读数区、D-UI-10 第 3–10 条）。现有模型都不读数据产品，这一个读：
/// `InsightsPort`（今天的报告、身体年龄周更、详情页的序列）、`ScenePort`（今天的步数细节）、`ExperimentStatusPort`（预报记分卡）、
/// `HealthAccessPort`（生日 → 实际年龄）、`SettingsPort`（关闭身体年龄、首页隐藏年龄行）、`WhoopConnectionPort`（夜间来源 → 数据来源行）、
/// `EntitlementPort`（锁定时不出数）、`CheckInPort` (the person's own mark "not feeling well"). 判定都在 `Readouts/` 的纯函数里（有单测），
/// 这里只取数、挡门、拼输入。
///
/// - **挡门**（R-P5-B6 扩到读数）：锁定、或权益未判定且预判锁定时一律不读不出——`load()` 清空、各读数为 nil。锁上时读数立即消失
///   （`admitsReadouts` 每次现算，与画面的 `drawsLastScene` 同一判据，`SceneChrome.admitsLastData`）；解锁或判定放行后要再 `load()`
///   才有数（挡住的那次什么也没读，也不记读过什么，下一次 `reloadIfChanged(drawnAt:)` 必重读）：视图在权益变化时调 `load(drawnAt:)`，
///   同 `SceneScreenContent` 的 `onChange(of: environment.entitlement)`。
/// - **One refresh, one load** (8 November 2026, UI review U2): a scene refresh reaches Home twice, as a new `sceneRevision` and as
///   a new drawn snapshot, and each load reads the report history, the weekly age event, the scorecard and today's detail. A load
///   records what it read for (`LoadKey`: the revision, the drawn snapshot's write time and the day) before it reads, and
///   `reloadIfChanged(drawnAt:)` skips a load done or under way for the same key.
/// - **首页只读轻的**（批评 G8）：今天的报告（连同「since」要的前 60 天，端口读一次全部周期再筛，窗长不影响成本）、最新一次身体年龄周更、
///   预报记分卡、今天的步数细节。**详情页的序列按页现取**（`loadDetail(_:)`）：坡度 28 夜 HRV 与睡眠心率、天气与今天的路的入睡钟点、
///   身体年龄 12 周。One exception since 25 December 2026 (D-UI-25): the sleep and steps series, read once a day after everything Home
///   draws first, for the two usuals its facts name (`loadUsuals()`).
/// - **身体年龄**：关闭身体年龄时不读周更、不读序列、什么都不给（端口也挡一次）；首页隐藏年龄行只是首页没有这一条（`HomeLayout`）。
/// - **画面同源**：跟报告有关的读数都带 `drawn`——场景屏模型此刻画的那张快照（`SceneScreenModel.drawnSnapshot`）：坡度「还没有」看它的
///   坡面虚线，天气读它的时刻表，过了午夜还没睡时只在它还是当前的时候用昨天醒来的报告（`TodayReport.pick`）。读数与画面不各读各的快照。
///
/// 后端句子（记分卡的结论，`ForecastScorecardCopy`）按注入的 `language` 渲染；其余只给语义值，视图 `switch` 成目录键。时钟与日历可注入。
@Observable @MainActor
public final class HomeReadoutsModel {

    /// 「since」往前看多少天的报告（裁定值，规格未给：两个月够覆盖一段档位，更早的仍说「since 窗头」——这一档至少从那天起，是真话）。
    public static let slopeRunLookbackDays = 60
    /// 坡度详情页的图：最近 28 夜（样稿「Last 28 nights」，与 swc28 同长）。
    public static let hrvChartNights = 28
    /// The longest range of the same chart (the "90" of its range choice), read only when it is first chosen
    /// (`loadLongHRVSeries()`); `InsightsPort.series(_:days:)` reads it from the stored nights, nothing new is computed.
    public static let hrvLongChartNights = 90
    /// 身体年龄详情页的图：最近 12 周（样稿「Last 12 weeks」）。
    public static let bodyAgeChartWeeks = 12

    /// 读过一次（之前各读数为 nil，视图画「还没有」或占位）。
    public private(set) var isLoaded = false
    private var reports: [DailyReport] = []
    private var ageWeekly: AgeWeeklyEvent?
    private var scorecard: ForecastScorecard?
    private var detail: SceneTodayDetail?
    private var loadedSeries: [MetricID: MetricSeries] = [:]
    /// The Recovery chart's longer HRV series (`hrvLongChartNights`), nil until a range over 28 nights is first chosen.
    private var longHRVSeries: MetricSeries?
    /// The longer series is being read; it was asked for and the read has come back (`longHRVSeriesState(for:)`).
    private var isReadingLongHRVSeries = false
    private var longHRVSeriesTried = false
    /// The figure's daily-age records (phase 2): Home's "You today" line and its page's week strip.
    private var figureAgeRecords: [FigureAgeShadow] = []
    private var loadedUnwellMark: UnwellMark?
    /// The person's usual night and typical day (`loadUsuals()`); nil until read.
    private var usuals: HomeUsuals?
    /// What `usuals` was read for: the day, and how many reports its history had (it grows while the first import runs).
    private struct UsualsKey: Equatable {
        let today: LocalDay
        let reportCount: Int
    }

    @ObservationIgnored private var usualsKey: UsualsKey?
    /// The Notebook hub's "Last 7 days" ledger as last read (`loadWeek()`); shown only while readouts are admitted (`notebookWeek`).
    private var week: NotebookWeek?
    /// Each week load's number: a load that finds a later one started, or its task cancelled, after an await writes nothing.
    @ObservationIgnored private var weekLoads = 0

    @ObservationIgnored private let insightsPort: any InsightsPort
    @ObservationIgnored private let scenePort: any ScenePort
    @ObservationIgnored private let experimentPort: any ExperimentStatusPort
    @ObservationIgnored private let healthPort: any HealthAccessPort
    @ObservationIgnored private let settingsPort: any SettingsPort
    @ObservationIgnored private let whoopPort: any WhoopConnectionPort
    @ObservationIgnored private let entitlementPort: any EntitlementPort
    /// Nil: nobody to ask (the example and the sample days, whose person has set no mark).
    @ObservationIgnored private let checkInPort: (any CheckInPort)?
    @ObservationIgnored private let language: CopyLanguage
    /// The zone "today", age and the sleep window are worked out in, read at each use (`calendar`).
    @ObservationIgnored private let timeZoneSource: @MainActor () -> TimeZone
    /// The Gregorian calendar of the last zone read (`calendar`), so that a read does not build one each time.
    @ObservationIgnored private var cachedCalendar: Calendar?
    @ObservationIgnored private let clock: @Sendable () -> Date
    /// What a load reads for: the port's `sceneRevision`, the drawn snapshot's write time and the day, taken as it starts.
    private struct LoadKey: Equatable {
        let revision: Int
        let drawnAt: Date?
        let today: LocalDay
    }

    /// The key of the last load that read (`load(drawnAt:)`), done or under way; nil when a load was held back or cleared (the next
    /// `reloadIfChanged(drawnAt:)` reads).
    @ObservationIgnored private var loadKey: LoadKey?
    @ObservationIgnored private let logger = Logger(subsystem: "com.longroad.app", category: "home-readouts")

    /// `timeZone`：the zone "today", actual age and the sleep window are worked out in, read at every use. The app passes the
    /// composition root's (`CheckInPort.timeZone`), which follows a time-zone change with the process alive
    /// (`AppEnvironment+TimeZone.swift`): taken once, "today" stayed on the launch zone, and after flying east Home showed
    /// yesterday's report under today's picture until relaunch (8 November 2026). 「今天」与实际年龄按这个时区里的公历算——`LocalDay`
    /// 是公历日序号，报告与序列按公历日存，HealthKit 的生日也是公历，手机设成和历、佛历时直接拿它取年月日会落到 8 年、2569 年
    ///（同 `ExperimentWiring.restDay`）。`now`：此刻（缺省真时钟）。
    public init(
        insights: any InsightsPort,
        scene: any ScenePort,
        experiment: any ExperimentStatusPort,
        health: any HealthAccessPort,
        settings: any SettingsPort,
        whoop: any WhoopConnectionPort,
        entitlement: any EntitlementPort,
        checkIn: (any CheckInPort)?,
        language: CopyLanguage,
        timeZone: @escaping @MainActor () -> TimeZone,
        now: @escaping @Sendable () -> Date = { Date() }
    ) {
        insightsPort = insights
        scenePort = scene
        experimentPort = experiment
        healthPort = health
        settingsPort = settings
        whoopPort = whoop
        entitlementPort = entitlement
        checkInPort = checkIn
        self.language = language
        timeZoneSource = timeZone
        clock = now
    }

    /// A fixed zone: `calendar`'s (only its zone is taken; the example and tests, whose zone does not change).
    public convenience init(
        insights: any InsightsPort,
        scene: any ScenePort,
        experiment: any ExperimentStatusPort,
        health: any HealthAccessPort,
        settings: any SettingsPort,
        whoop: any WhoopConnectionPort,
        entitlement: any EntitlementPort,
        checkIn: (any CheckInPort)?,
        language: CopyLanguage,
        calendar: Calendar = .current,
        now: @escaping @Sendable () -> Date = { Date() }
    ) {
        let zone: TimeZone = calendar.timeZone
        self.init(
            insights: insights, scene: scene, experiment: experiment, health: health, settings: settings, whoop: whoop,
            entitlement: entitlement, checkIn: checkIn, language: language, timeZone: { zone }, now: now
        )
    }

    /// The Gregorian calendar in the zone in use at this moment (`timeZone`, read each time; built again only when it changed).
    private var calendar: Calendar {
        let zone: TimeZone = timeZoneSource()
        if let cachedCalendar, cachedCalendar.timeZone == zone { return cachedCalendar }
        var gregorian = Calendar(identifier: .gregorian)
        gregorian.timeZone = zone
        cachedCalendar = gregorian
        return gregorian
    }

    // MARK: - 门与事实

    /// 此刻能不能出数：与画面 `drawsLastScene` 同一判据（锁定、或未判定且预判锁定时不能）。
    public var admitsReadouts: Bool {
        let state = entitlementPort.entitlement
        return SceneChrome.admitsLastData(entitlement: state, cachedEntitlement: state == nil ? entitlementPort.cachedEntitlement() : nil)
    }

    /// 今天（当地日：此刻所用时区里的公历日，`timeZone` 每次现读）。
    public var today: LocalDay {
        LocalDay(date: clock(), calendar: calendar)
    }

    /// 实际年龄（整年，与引擎同一取整 `UserProfileBuilder.ageYears`）；生日不知道为 nil。
    public var actualAge: Int? {
        healthPort.healthFacts?.dateOfBirth.flatMap { UserProfileBuilder.ageYears(dateOfBirth: $0, on: clock(), calendar: calendar) }
    }

    public var nightSource: NightSource {
        whoopPort.nightSource
    }

    /// 关闭身体年龄（首页三条、没有身体年龄详情页）。
    public var bodyAgeOptOut: Bool {
        settingsPort.homePreferences.bodyAgeOptOut
    }

    /// 首页隐藏年龄行（首页没有身体年龄这一条，D-UI-10 第 3 条）。
    public var hidesAgeLine: Bool {
        settingsPort.homePreferences.hidesAgeLine
    }

    // MARK: - 读数（`drawn` = 场景屏模型此刻画的那张快照，`SceneScreenModel.drawnSnapshot`：读数与画面同源）

    /// 画面还是当前的：有快照、坡面不是虚线（结算新鲜、睡眠记录在）。过了午夜还没睡时据它给昨天醒来的报告（`TodayReport.pick`）。
    static func pictureIsCurrent(_ drawn: SceneSnapshot?) -> Bool {
        drawn.map { !$0.base.sketch.contains(.dashedGround) } ?? false
    }

    /// 今天的报告（`TodayReport.pick`）；不能出数或还没有为 nil。
    public func todayReport(drawn: SceneSnapshot?) -> DailyReport? {
        guard admitsReadouts else { return nil }
        return TodayReport.pick(reports, today: today, pictureIsCurrent: Self.pictureIsCurrent(drawn))
    }

    /// Today's report while its night is last night (`TodayReport.ofLastNight`): what every reading of that night is taken from, and the
    /// day's advice, which its settlement gave.
    private func lastNightReport(drawn: SceneSnapshot?) -> DailyReport? {
        TodayReport.ofLastNight(todayReport(drawn: drawn), until: drawn?.lastNightUntil, at: clock())
    }

    /// The day's advice as its settlement gave it: why the pages keep the day easy, and why the walk is as long as it is (`DayCall`,
    /// `WalkReason`).
    public func action(drawn: SceneSnapshot?) -> ActionLineFact? {
        lastNightReport(drawn: drawn)?.action
    }

    /// 坡度。`firstRun` = 还没有已结算的快照（`SceneScreenModel.hasSettledSnapshot` 为假）。画面的坡面虚线（或没有画）即「还没有」。
    /// `hrv` = the slope page's 28-night series (`series(.hrv)`, read when the page opens, `loadDetail(.slope)`), or nil. With it the
    /// page falls back to the latest night's band while the report's band is not filled in yet (`InsightsService.afterSettlement`)
    /// and names nights read as SDNN. Home passes nil: it reads no slope series (critique G8), so what Home shows does not depend on
    /// whether, or how long ago, the slope page was opened.
    public func slope(drawn: SceneSnapshot?, firstRun: Bool, hrv: MetricSeries?) -> SlopeReadout.State? {
        guard admitsReadouts else { return nil }
        return SlopeReadout.make(
            report: todayReport(drawn: drawn), sceneIsDashed: !Self.pictureIsCurrent(drawn), firstRun: firstRun,
            bandFallback: SlopeReadout.latestBand(hrv), hrvMeasure: SlopeReadout.latestMeasure(hrv)
        )
    }

    /// How far the last nights' recovery stands from the person's usual, in whole per cent (`ReadinessSummary.percentOffUsual`), from
    /// the report the slope is read from: whether the week bears the Recovery page's headline out, and its row behind "See the numbers"
    /// (`RecoveryPage`). nil without the week's mean, or while its report has no usual range yet.
    public func recoveryPercent(drawn: SceneSnapshot?) -> Int? {
        todayReport(drawn: drawn)?.readiness?.percentOffUsual()
    }

    /// 这一档从哪天起（首页的「since」）。
    public func slopeSince(drawn: SceneSnapshot?) -> LocalDay? {
        guard let report = todayReport(drawn: drawn) else { return nil }
        return SlopeReadout.since(reports, current: report)
    }

    /// 天气（画面那张快照的当日时刻表）；色条右端取今天的步数细节里的预报右端。
    public func weather(drawn: SceneSnapshot?, at date: Date, stripHours: Double = WeatherReadout.defaultStripHours) -> WeatherReadout.State? {
        guard admitsReadouts else { return nil }
        return WeatherReadout.make(snapshot: drawn, at: date, forecastEnd: detail?.forecastEnd, stripHours: stripHours)
    }

    /// The Energy readout (LP4 Step C): the reading the drawn snapshot gives at `date`; nil while readouts are not admitted.
    public func energy(drawn: SceneSnapshot?, at date: Date) -> SpiritReadout.State? {
        guard admitsReadouts else { return nil }
        return SpiritReadout.make(snapshot: drawn, at: date)
    }

    /// The person's own mark "not feeling well" as it stands: the look follows it a night late (`UnwellMark`). Nil until it has been read,
    /// and while readouts are not admitted: then the pages go by the look alone.
    public var unwellMark: UnwellMark? {
        admitsReadouts ? loadedUnwellMark : nil
    }

    /// Today's age (the daily age's phase 2): the level the drawn snapshot draws and the record's reason; nil while readouts are not
    /// admitted or body age is off (one switch: the age framing goes with it, and Notes has no entry).
    public func figureAge(drawn: SceneSnapshot?) -> FigureAgeReadout.State? {
        guard admitsReadouts, !bodyAgeOptOut else { return nil }
        return FigureAgeReadout.make(drawn: drawn, records: figureAgeRecords)
    }

    /// The "You today" page: the reason, the three parts, the last seven days (read when the page opens, `loadDetail(.figureAge)`,
    /// which first records the missing ones); nil while readouts are not admitted or body age is off.
    public func figureAgePage(drawn: SceneSnapshot?) -> FigureAgePage? {
        guard admitsReadouts, !bodyAgeOptOut else { return nil }
        return FigureAgePage.make(drawn: drawn, records: figureAgeRecords, today: today)
    }

    /// 预报记分卡（< 20 条可评分的标签时 nil）。
    public var forecastScorecard: ForecastScorecard? {
        admitsReadouts ? scorecard : nil
    }

    /// 记分卡的句子（命中率与两个基线 + 结论；不够时一句「攒够 N 条后打分」，D-UI-10 第 10 条）；还没读或不能出数为 nil。
    public var forecastScorecardLines: [String]? {
        guard admitsReadouts, isLoaded else { return nil }
        return ForecastScorecardCopy.lines(scorecard, language: language)
    }

    /// 身体年龄：正式值、校准中的早期估计（A10），或者没有数时在等什么；关闭身体年龄、不能出数或还没读过为 nil。身体年龄是周更的数，
    /// 不随昨晚变：报告挑不到（新的一夜待结算）时照样按最新一次周更给。`isReadingHistory`: the first read of the person's past nights
    /// is under way (`SceneScreenModel.isReadingHistory`), so a missing number is "not read yet" and not a week of nights to go.
    /// `needsProfile`: Health gives no birthday or no sex (`SceneScreenModel.needsProfile`), without which there is never a number.
    public func bodyAge(drawn: SceneSnapshot?, isReadingHistory: Bool = false, needsProfile: Bool = false) -> BodyAgeFigures.State? {
        guard admitsReadouts, !bodyAgeOptOut, isLoaded else { return nil }
        return BodyAgeFigures.state(
            summary: todayReport(drawn: drawn)?.bodyAge, latestEstimate: ageWeekly?.estimate, actualAge: actualAge,
            isReadingHistory: isReadingHistory, needsProfile: needsProfile
        )
    }

    /// What makes the body age younger or older: the latest weekly estimate's signals that count, the biggest effect first.
    public var bodyAgeFactors: [BodyAgeFigures.Factor] {
        guard admitsReadouts, !bodyAgeOptOut, let ageWeekly else { return [] }
        return BodyAgeFigures.factors(ageWeekly.estimate.contributions)
    }

    /// 今天的步数细节（例外 E5）；不能出数或读不到为 nil。
    public var todayDetail: SceneTodayDetail? {
        admitsReadouts ? detail : nil
    }

    /// 昨晚睡着的时长（小时，TST；今天的路的睡眠项就是它）；昨晚的还没进来为 nil，也不拿前一夜的充数（`lastNightReport`）。
    public func sleptHours(drawn: SceneSnapshot?) -> Double? {
        lastNightReport(drawn: drawn)?.coverage.asleepHours
    }

    /// Last night's sleep beside the person's usual night (D-UI-25), for whoever says "less than your usual": Home's fact, the
    /// card and the page You today. nil unless both are known.
    public func sleepAgainstUsual(drawn: SceneSnapshot?) -> SleepAgainstUsual? {
        SleepAgainstUsual.make(sleptHours: sleptHours(drawn: drawn), usualHours: usuals?.sleepHours)
    }

    /// The steps of a typical day (`HomeUsuals.steps`); nil with too few days, or while readouts are not admitted.
    public var typicalSteps: Double? {
        admitsReadouts ? usuals?.steps : nil
    }

    /// 昨晚在床的时段（要入睡钟点的序列，You today 与 Energy 两页打开时读）。时区偏移取那晚入睡那一刻的（`SleepWindow` 的契约；入睡钟点按
    /// 周期的偏移记），不取此刻的：夏令时切换后的早上此刻的偏移差一小时。先按锚点日（UTC 正午）的偏移估起点，再取估出的起点那一刻的偏移重算
    ///（切换当夜两点后才睡也落对）。
    public func sleepWindow(drawn: SceneSnapshot?) -> ClosedRange<Date>? {
        guard let report = lastNightReport(drawn: drawn), let bedtimes = loadedSeries[.bedtime] else { return nil }
        let minute = bedtimes.points.last { $0.day == report.day }?.value
        let inBed = report.coverage.inBedHours
        let zone = calendar.timeZone
        let anchorNoon = Date(timeIntervalSince1970: TimeInterval(report.day.dayNumber) * 86_400 + 12 * 3_600)
        let guess = TimeInterval(zone.secondsFromGMT(for: anchorNoon))
        guard let first = SleepWindow.make(bedtimeMinute: minute, inBedHours: inBed, nightAnchorDay: report.day, timezoneOffset: guess) else {
            return nil
        }
        let offset = TimeInterval(zone.secondsFromGMT(for: first.lowerBound))
        return SleepWindow.make(bedtimeMinute: minute, inBedHours: inBed, nightAnchorDay: report.day, timezoneOffset: offset)
    }

    /// Last night's bedtime beside the usual one, where it was later (the page You today; its series is read when it opens).
    public func bedtimeAgainstUsual(drawn: SceneSnapshot?) -> BedtimeAgainstUsual? {
        BedtimeAgainstUsual.make(bedtime: sleepWindow(drawn: drawn)?.lowerBound, usual: todayDetail?.habitualBedtime, calendar: calendar)
    }

    /// The last seven nights as bars with that day's person on each (`NightBars`), the page You today's card: the page's own week, and the
    /// hours read when it opens. nil while there is no page.
    public func nightBars(drawn: SceneSnapshot?) -> NightBars? {
        figureAgePage(drawn: drawn).map { page in NightBars.make(week: page.week, sleep: series(.sleepDuration)) }
    }

    /// 昨晚的睡眠心率（坡度详情页「Sleeping heart rate · Last night」，打开时读）。
    public func sleepingHeartRate(drawn: SceneSnapshot?) -> Double? {
        guard let report = lastNightReport(drawn: drawn) else { return nil }
        return loadedSeries[.sleepingHeartRate]?.points.last { $0.day == report.day }?.value
    }

    /// Last night's sleeping heart rate beside the person's usual one, in whole beats a minute (the pages You today and Recovery, read when
    /// they open): the night the drawn picture came from, and the series' own usual, as for sleep (`NotebookWeek.usual(_:)`). nil unless both
    /// are known.
    public func heartAgainstUsual(drawn: SceneSnapshot?) -> AgainstUsual? {
        AgainstUsual.make(value: sleepingHeartRate(drawn: drawn), usual: NotebookWeek.usual(series(.sleepingHeartRate)), roundedTo: 1)
    }

    /// The steps of the day before last night beside a typical day's, both to ten and to the hundred as they are said elsewhere (the page
    /// You today, read when it opens); nil unless both are known.
    public func stepsAgainstUsual(drawn: SceneSnapshot?) -> AgainstUsual? {
        guard let report = lastNightReport(drawn: drawn) else { return nil }
        let steps: Double? = series(.steps)?.points.last { $0.day == report.day }?.value
        return AgainstUsual.make(value: steps, usual: typicalSteps, roundedTo: 100)
    }

    /// 一个指标此刻读到的序列（详情页的图）；身体年龄在关闭时永远 nil（隐私：端口的序列不按偏好过滤，这里挡）。
    public func series(_ metric: MetricID) -> MetricSeries? {
        guard admitsReadouts, metric != .bodyAge || !bodyAgeOptOut else { return nil }
        return loadedSeries[metric]
    }

    /// The HRV series for a chart range of `nights`: the 28-night series read when the page opened, or, for a longer range, the
    /// long series once it has arrived (until then the 28 nights, so the chart is never blank).
    public func hrvSeries(nights: Int) -> MetricSeries? {
        guard nights > Self.hrvChartNights else { return series(.hrv) }
        guard admitsReadouts else { return nil }
        return longHRVSeries ?? series(.hrv)
    }

    /// Reads the long HRV series, ending at the same night as the 28-night one. Called when a longer range is first chosen; the
    /// page's later reads refresh it (`loadDetail(.slope)`). A read whose task is cancelled, or that comes back locked, writes nothing.
    public func loadLongHRVSeries() async {
        guard admitsReadouts else { return }
        isReadingLongHRVSeries = true
        let series: MetricSeries? = await readLongHRVSeries()
        isReadingLongHRVSeries = false
        guard !Task.isCancelled, admitsReadouts else { return }
        longHRVSeries = series
        longHRVSeriesTried = true
    }

    /// Where the longer series stands for `range` (the Recovery chart's stamp, outside review A-4): not needed within 28 nights,
    /// reading until a read has come back, then read or unavailable.
    public func longHRVSeriesState(for range: ChartRange) -> ChartRange.LongSeries {
        guard range.needsLongerSeries(loaded: Self.hrvChartNights) else { return .notNeeded }
        guard admitsReadouts else { return .unavailable }
        if longHRVSeries != nil { return .read }
        return isReadingLongHRVSeries || !longHRVSeriesTried ? .reading : .unavailable
    }

    private func readLongHRVSeries() async -> MetricSeries? {
        let lastNight = TodayReport.lastNightAnchor(reports, today: today)
        let nights = lastNight.adding(days: -(Self.hrvLongChartNights - 1))...lastNight
        return await insightsPort.series(.hrv, days: nights)
    }

    /// 详情页底部的数据来源行（D-UI-10 第 9 条）。
    public func dataSources(for page: HomeLayout.Entry) -> [DataSourceRows.Row] {
        DataSourceRows.rows(for: page, nightSource: nightSource)
    }

    /// 这一页写不写「Data by WHOOP」（A7）。
    public func showsDataByWhoop(for page: HomeLayout.Entry) -> Bool {
        DataSourceRows.showsDataByWhoop(for: page, nightSource: nightSource)
    }

    // MARK: - 读

    /// 首页要的：今天（与前 60 天）的报告、最新一次身体年龄周更、记分卡、今天的步数细节。不能出数时清空、不调端口。Always reads
    /// (the view calls it when the entitlement or the body-age switch changes); `drawnAt`: the write time of the snapshot Home draws
    /// at the call (`SceneScreenModel.drawnSnapshot`), recorded with the revision and the day for `reloadIfChanged(drawnAt:)`.
    public func load(drawnAt: Date? = nil) async {
        guard admitsReadouts else {
            clear()
            return
        }
        // 只在真读时记；记在读之前：a second call for the same key while this one reads is skipped, and a revision that changes
        // meanwhile makes the next call read again.
        let today = self.today
        loadKey = LoadKey(revision: scenePort.sceneRevision, drawnAt: drawnAt, today: today)
        reports = await insightsPort.reports(days: today.adding(days: -Self.slopeRunLookbackDays)...today)
        if bodyAgeOptOut {
            ageWeekly = nil
        } else {
            ageWeekly = await insightsPort.latestAgeWeekly()
        }
        scorecard = await experimentPort.forecastScorecard()
        detail = await scenePort.todayDetail()
        figureAgeRecords = bodyAgeOptOut ? [] : await insightsPort.figureAgeRecords(backfilling: false)
        loadedUnwellMark = await checkInPort?.unwellMark()
        isLoaded = true
        await loadUsuals()
    }

    /// Reads the person's own mark again, alone: the check-in, where it is set and taken back, has just closed. The engine's run over the
    /// change brings a new scene, and with it a whole load, some seconds later.
    public func loadUnwellMark() async {
        guard admitsReadouts else { return }
        loadedUnwellMark = await checkInPort?.unwellMark()
    }

    /// Reads the usual night and the typical day (`HomeUsuals`), after what Home draws first (`isLoaded`): once a day, from the first
    /// report on, and again when the reports behind them have grown in number (this morning's, the first import's). Nothing is
    /// kept from a read whose task was cancelled, that a later one overtook, or that came back locked.
    private func loadUsuals() async {
        let key = UsualsKey(today: today, reportCount: reports.count)
        guard admitsReadouts, key.reportCount > 0, key != usualsKey else { return }
        usualsKey = key
        let sleep: MetricSeries? = await insightsPort.series(.sleepDuration, days: NotebookWeek.sleepRange(today: key.today))
        guard mayKeepUsuals(key) else { return }
        let steps: MetricSeries? = await insightsPort.series(.steps, days: NotebookWeek.stepsRange(today: key.today))
        guard mayKeepUsuals(key) else { return }
        usuals = HomeUsuals.make(today: key.today, sleep: sleep, steps: steps)
    }

    /// The read for `key` may still write; if not, and no later one began, the next load reads again.
    private func mayKeepUsuals(_ key: UsualsKey) -> Bool {
        guard key == usualsKey else { return false }
        if !Task.isCancelled, admitsReadouts { return true }
        usualsKey = nil
        return false
    }

    /// Reads again unless a load for the same `sceneRevision`, drawn snapshot (`drawnAt`, its write time) and day is done or under
    /// way: a scene refresh (a new revision, then the new snapshot it wrote), a snapshot the minute reload found (written by an
    /// observer or a background refresh, which do not bump the revision), a new day, or a load held back or cleared before.
    public func reloadIfChanged(drawnAt: Date?) async {
        guard LoadKey(revision: scenePort.sceneRevision, drawnAt: drawnAt, today: today) != loadKey else { return }
        await load(drawnAt: drawnAt)
    }

    /// 打开一个详情页时读它的序列（每次打开都重读；页开着时「Last night」那份报告换了，详情弹层也再调一次）；今天的路另重读步数细节。
    /// 不能出数、或关闭身体年龄时的身体年龄页，不调端口。
    public func loadDetail(_ page: HomeLayout.Entry) async {
        guard admitsReadouts else {
            clear()
            return
        }
        let today = self.today
        switch page {
        case .slope:
            // 28 夜止于「Last night」那一夜：平常是昨天，正午之后才睡的夜班是今天（`TodayReport.lastNightAnchor`，按此刻读到的报告算）。
            // The sleeping heart rate goes back the weeks its usual is taken from. 页开着时才落下的那份：序列是打开时读的、不含那一夜，
            // 详情弹层按那份报告再调一次这里（`HomeDetailSheet` 的 `DetailLoadKey`），窗与睡眠心率才跟上。
            let lastNight = TodayReport.lastNightAnchor(reports, today: today)
            let nights = lastNight.adding(days: -(Self.hrvChartNights - 1))...lastNight
            loadedSeries[.hrv] = await insightsPort.series(.hrv, days: nights)
            loadedSeries[.sleepingHeartRate] = await insightsPort.series(.sleepingHeartRate, days: heartNights(today: today))
            if longHRVSeries != nil {
                longHRVSeries = await readLongHRVSeries()
            }
        case .weather, .energy:
            // The page draws the snapshot (`weather(drawn:at:)`, `energy(drawn:at:)`) and says since when the person has been awake.
            loadedSeries[.bedtime] = await insightsPort.series(.bedtime, days: TodayReport.lookup(today: today))
        case .bodyAge:
            guard !bodyAgeOptOut else {
                loadedSeries[.bodyAge] = nil
                return
            }
            let weeks = today.adding(days: -7 * Self.bodyAgeChartWeeks)...today
            loadedSeries[.bodyAge] = await insightsPort.series(.bodyAge, days: weeks)
        case .road:
            detail = await scenePort.todayDetail()
        case .figureAge:
            guard !bodyAgeOptOut else {
                figureAgeRecords = []
                return
            }
            // Last night beside the usual one: when it began, how long the week's nights were (the page's bars), the sleeping heart rate and
            // the day before's steps, the last three far enough back for their usual.
            loadedSeries[.bedtime] = await insightsPort.series(.bedtime, days: TodayReport.lookup(today: today))
            loadedSeries[.sleepDuration] = await insightsPort.series(.sleepDuration, days: NotebookWeek.sleepRange(today: today))
            loadedSeries[.sleepingHeartRate] = await insightsPort.series(.sleepingHeartRate, days: heartNights(today: today))
            loadedSeries[.steps] = await insightsPort.series(.steps, days: NotebookWeek.stepsRange(today: today))
            // The week strip's first need: the missing records of the last seven settled cycles are written once, then read.
            figureAgeRecords = await insightsPort.figureAgeRecords(backfilling: true)
        }
    }

    /// The nights a sleeping heart rate is read over, last night's and the weeks its usual comes from: the same for both pages that say the
    /// two side by side, so that they say one usual. They end with last night's own evening, which is today for someone who fell asleep past
    /// noon; for everybody else they are the sleep's (`NotebookWeek.sleepRange(today:)`).
    private func heartNights(today: LocalDay) -> ClosedRange<LocalDay> {
        let lastNight = TodayReport.lastNightAnchor(reports, today: today)
        return lastNight.adding(days: -NotebookWeek.usualLookbackDays)...lastNight
    }

    /// The Notebook hub's "Last 7 days" ledger (`loadWeek()`): nil until read, and whenever readouts are not admitted, as every other
    /// readout is (outside review A-12, 20 November 2026: it was a stored value, still there after a lock until the next load).
    public var notebookWeek: NotebookWeek? {
        admitsReadouts ? week : nil
    }

    /// The person's last seven days for the heads of the hub's "Last 7 days": the missing records of the last seven settled cycles are
    /// recorded first, as the "You today" page does (`loadDetail(.figureAge)`). Read with the ledger; nothing while readouts are not
    /// admitted or body age is off, and nothing is written back from a read whose task was cancelled or that came back locked.
    public func loadFigureWeek() async {
        guard admitsReadouts else {
            clear()
            return
        }
        guard !bodyAgeOptOut else { return }
        let records: [FigureAgeShadow] = await insightsPort.figureAgeRecords(backfilling: true)
        guard !Task.isCancelled, admitsReadouts, !bodyAgeOptOut else { return }
        figureAgeRecords = records
    }

    /// The Notebook hub's ledger: each of the last seven days' displayed slope (the reports of those days, keyed by the day the
    /// person woke) and the sleep and steps series (the engine's own values; the usual is the series' summary). Read when the
    /// week's tab is first shown, and again on a new day (outside review A-33: Today does not read it). Nothing is read while
    /// readouts are not admitted; after each read the load stops, writing nothing, if its task was cancelled, a later load began,
    /// or readouts stopped being admitted meanwhile (outside review A-12).
    public func loadWeek() async {
        guard admitsReadouts else {
            clear()
            return
        }
        weekLoads += 1
        let load: Int = weekLoads
        let today = self.today
        let first: LocalDay = today.adding(days: -(NotebookWeek.dayCount + 1))
        let weekReports: [DailyReport] = await insightsPort.reports(days: first...today)
        guard isCurrentWeekLoad(load) else { return }
        var tiers: [LocalDay: SlopeTier] = [:]
        for report in weekReports where !report.haze.isFull {
            guard let readiness = report.readiness else { continue }
            tiers[TodayReport.wakeDay(of: report)] = SlopeTier(tier: readiness.displayTier)
        }
        let sleep: MetricSeries? = await insightsPort.series(.sleepDuration, days: NotebookWeek.sleepRange(today: today))
        guard isCurrentWeekLoad(load) else { return }
        let steps: MetricSeries? = await insightsPort.series(.steps, days: NotebookWeek.stepsRange(today: today))
        guard isCurrentWeekLoad(load) else { return }
        week = NotebookWeek.make(today: today, tiers: tiers, sleep: sleep, steps: steps)
    }

    /// The week load numbered `load` may still write: its task is not cancelled, no later load began, readouts are admitted.
    private func isCurrentWeekLoad(_ load: Int) -> Bool {
        !Task.isCancelled && load == weekLoads && admitsReadouts
    }

    private func clear() {
        week = nil
        if isLoaded { logger.notice("锁定或预判锁定：读数清空") }
        reports = []
        ageWeekly = nil
        scorecard = nil
        detail = nil
        loadedSeries = [:]
        longHRVSeries = nil
        isReadingLongHRVSeries = false
        longHRVSeriesTried = false
        figureAgeRecords = []
        loadedUnwellMark = nil
        usuals = nil
        usualsKey = nil
        isLoaded = false
        loadKey = nil
    }
}
