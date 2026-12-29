import AgeEngine
import AppCore
import Foundation
import Ingestion
import Insights
import SceneEngine
import Testing
import VitalsCore
@testable import AppPresentation

/// 首页读数模型（例外 E6）：只读轻的、详情页按页现取、锁定时连数也不出（R-P5-B6 扩到读数）、关闭身体年龄时不读不给、
/// 早期估计与校准门来自最新一次周更（A10）、记分卡句子按 `ForecastScorecardCopy`（D-UI-10 第 10 条）。全部经假端口，时钟与日历注入。
@Suite("首页读数模型 HomeReadoutsModel")
@MainActor
struct HomeReadoutsModelTests {

    /// 一套假端口 + 模型；日历缺省 UTC，此刻缺省 = `ReadoutFixtures.now`（2026-10-09 10:00）。
    @MainActor
    final class Harness {
        let insights = FakeInsightsPort()
        let scene = FakeScenePort()
        let experiment = FakeExperimentStatusPort()
        let health = FakeHealthAccessPort()
        let settings = FakeSettingsPort()
        let whoop = FakeWhoopConnectionPort(state: .connected)
        let checkIn = FakeCheckInPort()
        let entitlement: FakeEntitlementPort
        let model: HomeReadoutsModel

        init(
            entitlement state: EntitlementState? = .unlocked, timeZone: TimeZone? = nil, now: Date = ReadoutFixtures.now,
            calendarIdentifier: Calendar.Identifier = .gregorian
        ) throws {
            entitlement = FakeEntitlementPort(entitlement: state)
            var calendar = Calendar(identifier: calendarIdentifier)
            let utc = try #require(TimeZone(secondsFromGMT: 0))
            calendar.timeZone = timeZone ?? utc
            model = HomeReadoutsModel(
                insights: insights, scene: scene, experiment: experiment, health: health, settings: settings, whoop: whoop,
                entitlement: entitlement, checkIn: checkIn, language: .en, calendar: calendar, now: { now }
            )
        }

        /// The zone read from `zone` at every use, as the app reads the composition root's (`AppEnvironment.timeZone`).
        init(zone: ZoneBox, now: Date) {
            entitlement = FakeEntitlementPort(entitlement: .unlocked)
            model = HomeReadoutsModel(
                insights: insights, scene: scene, experiment: experiment, health: health, settings: settings, whoop: whoop,
                entitlement: entitlement, checkIn: checkIn, language: .en, timeZone: { zone.value }, now: { now }
            )
        }
    }

    /// The zone in use, changed by a test as `adoptCalendar` changes the composition root's.
    @MainActor
    final class ZoneBox {
        var value: TimeZone

        init(_ value: TimeZone) {
            self.value = value
        }
    }

    private static func weekly(estimate: BaselineAgeEstimate, scoredNights: Int = 21, vo2: Int = 2, walking: Int = 1) -> AgeWeeklyEvent {
        AgeWeeklyEvent(
            ageEngineVersion: AgeEngine.version, weekIndex: estimate.weekIndex, estimate: estimate,
            gate: CalibrationGateInputs(
                vo2MaxSamples: vo2, vo2MaxSamplesTotal: vo2, scoredNights: scoredNights, sriValidWeeks: 4, walkingSpeedWeeks: walking,
                daysSinceFirstScored: 30
            ),
            bodyShape: BodyShapeState()
        )
    }

    private static func scorecard() -> ForecastScorecard {
        ForecastScorecard(
            evaluatedAt: ReadoutFixtures.now, sceneVersion: SceneEngine.version, labels: 48,
            forecast: ForecastHitRate(hits: 35, total: 48), alwaysCloudy: ForecastHitRate(hits: 24, total: 48),
            persistence: ForecastHitRate(hits: 28, total: 48), versusAlwaysCloudy: .better, versusPersistence: .indistinguishable,
            parameters: .initial
        )
    }

    // Since 25 December 2026 (D-UI-25) the two series behind the usuals follow, last (`theUsualsAreReadOnceADay`).
    @Test("首页只读轻的：今天（与前 60 天）的报告、身体年龄周更、记分卡、今天的步数细节; then, last, the two series its usuals come from")
    func loadReadsOnlyTheLightThings() async throws {
        let h = try Harness()
        let today = ReadoutFixtures.report()
        h.insights.reports = [ReadoutFixtures.report(day: ReadoutFixtures.today.adding(days: -90), wakeDay: nil), today]
        await h.model.load()

        #expect(h.insights.calls == ["reports", "latestAgeWeekly", "figureAgeRecords", "series(sleepDuration)", "series(steps)"])
        #expect(h.experiment.calls == ["forecastScorecard"])
        #expect(h.scene.calls == ["todayDetail"])
        #expect(h.model.isLoaded)
        let drawn = ReadoutFixtures.snapshot()
        #expect(h.model.todayReport(drawn: drawn) == today)
        #expect(h.model.slopeSince(drawn: drawn) == ReadoutFixtures.today)
        #expect(h.model.sleptHours(drawn: drawn) == today.coverage.asleepHours)
        let slope = h.model.slope(drawn: drawn, firstRun: false, hrv: nil)
        guard case .reading(let readout)? = slope else {
            Issue.record("今天的报告有准备度应出读数")
            return
        }
        #expect(readout.tier == .steady)
    }

    @Test("A time-zone change with the process alive moves today at the next read: after flying east the report waking on the new day is read and picked, not yesterday's (8 November 2026)")
    func todayFollowsTheZoneInUse() async throws {
        // 2026-10-09 22:00 UTC: 23:00 on the 9th at +1 (London in October), 06:00 on the 10th at +8 (Shanghai).
        let instant: Date = ReadoutFixtures.now.addingTimeInterval(ReadoutFixtures.hours(12))
        let london = try #require(TimeZone(secondsFromGMT: 3_600))
        let shanghai = try #require(TimeZone(secondsFromGMT: 8 * 3_600))
        let zone = ZoneBox(london)
        let h = Harness(zone: zone, now: instant)
        let yesterdays = ReadoutFixtures.report()
        let woke = ReadoutFixtures.report(day: ReadoutFixtures.today, wakeDay: ReadoutFixtures.today.adding(days: 1))
        h.insights.reports = [yesterdays, woke]
        await h.model.load()
        #expect(h.model.today == ReadoutFixtures.today)
        #expect(h.model.todayReport(drawn: ReadoutFixtures.snapshot()) == yesterdays)

        zone.value = shanghai
        #expect(h.model.today == ReadoutFixtures.today.adding(days: 1), "the zone is read again, not kept from the launch")
        await h.model.load()
        #expect(h.model.todayReport(drawn: ReadoutFixtures.snapshot()) == woke, "the window reaches the new day")

        zone.value = london
        #expect(h.model.today == ReadoutFixtures.today, "and back")
    }

    @Test("画面同源：今天的报告还没有时，画面是当前的（过了午夜还没睡）用昨天醒来的那份；画面虚线（醒来、新的一夜待结算）不用——睡眠不冒充昨晚的")
    func yesterdaysReportOnlyWhileThePictureIsCurrent() async throws {
        let h = try Harness()
        let yesterday = ReadoutFixtures.report(day: ReadoutFixtures.today.adding(days: -2), wakeDay: ReadoutFixtures.today.adding(days: -1))
        h.insights.reports = [yesterday]
        await h.model.load()

        let current = ReadoutFixtures.snapshot()
        #expect(h.model.todayReport(drawn: current) == yesterday)
        #expect(h.model.sleptHours(drawn: current) == yesterday.coverage.asleepHours)

        let waiting = ReadoutFixtures.snapshot(weather: nil, sketch: [.dashedGround, .emptySky])
        #expect(h.model.todayReport(drawn: waiting) == nil)
        #expect(h.model.sleptHours(drawn: waiting) == nil, "Apple Watch 同步之前：sleep not in yet")
        #expect(h.model.slope(drawn: waiting, firstRun: false, hrv: nil) == .waiting(.lastNight))
        #expect(h.model.weather(drawn: waiting, at: ReadoutFixtures.now) == .waiting)
        #expect(h.model.todayReport(drawn: nil) == nil, "没有画（首跑之前）")
    }

    /// A night without the watch, or a morning whose data is not in yet: the picture is still current (its hill is read over seven
    /// nights), and the report `TodayReport.pick` hands over is the one of the night before.
    @Test("Last night's own numbers end with last night, twenty hours after its sleep: the hours, the bedtime, the heart, the steps before it and the day's advice; the hill, its percentage and body age stay")
    func theNightsNumbersEndWithTheNight() async throws {
        let h = try Harness()
        let walk = ActionLineFact(actionKey: "A", variant: 0, sourceKey: nil, parameter: 25, basisDays: nil)
        let yesterday = ReadoutFixtures.report(
            day: ReadoutFixtures.today.adding(days: -2), wakeDay: ReadoutFixtures.today.adding(days: -1), milliseconds: 42, action: walk
        )
        h.insights.reports = [yesterday]
        h.insights.ageWeekly = Self.weekly(estimate: ReadoutFixtures.estimate(delta: -2, lower: -4, upper: 0, displayed: -2))
        h.insights.seriesByMetric[.sleepDuration] = Self.series(.sleepDuration, usual: 7.6)
        h.insights.seriesByMetric[.steps] = Self.series(.steps, usual: nil, values: Array(repeating: 7_940, count: 28))
        await h.model.load()
        h.insights.seriesByMetric[.bedtime] = Self.bedtimeSeries(day: yesterday.day, minute: -30)
        h.insights.seriesByMetric[.sleepingHeartRate] = Self.lastNight(.sleepingHeartRate, day: yesterday.day, value: 58.4, usual: 53.8)
        h.insights.seriesByMetric[.steps] = Self.lastNight(.steps, day: yesterday.day, value: 4_208, usual: nil)
        await h.model.loadDetail(.figureAge)

        // Past midnight, not in bed yet: last night is the one before today.
        let before = ReadoutFixtures.snapshot(lastNightUntil: ReadoutFixtures.now.addingTimeInterval(ReadoutFixtures.hours(2)))
        #expect(h.model.sleptHours(drawn: before) == yesterday.coverage.asleepHours)
        #expect(h.model.sleepAgainstUsual(drawn: before) != nil && h.model.sleepWindow(drawn: before) != nil)
        #expect(h.model.sleepingHeartRate(drawn: before) == 58.4)
        #expect(h.model.heartAgainstUsual(drawn: before) != nil && h.model.stepsAgainstUsual(drawn: before) != nil)
        #expect(h.model.action(drawn: before) == walk)

        // The next morning, without a new night.
        let after = ReadoutFixtures.snapshot(lastNightUntil: ReadoutFixtures.now.addingTimeInterval(-ReadoutFixtures.hours(2)))
        #expect(h.model.sleptHours(drawn: after) == nil && h.model.sleepAgainstUsual(drawn: after) == nil)
        #expect(h.model.sleepWindow(drawn: after) == nil && h.model.sleepingHeartRate(drawn: after) == nil)
        #expect(h.model.heartAgainstUsual(drawn: after) == nil && h.model.stepsAgainstUsual(drawn: after) == nil)
        #expect(h.model.action(drawn: after) == nil)
        for drawn in [before, after] {
            #expect(h.model.todayReport(drawn: drawn) == yesterday && h.model.recoveryPercent(drawn: drawn) == -12)
            #expect(h.model.slopeSince(drawn: drawn) == yesterday.day.adding(days: 1))
            guard case .reading(let slope)? = h.model.slope(drawn: drawn, firstRun: false, hrv: nil) else {
                Issue.record("the hill is read over seven nights and stays")
                return
            }
            #expect(slope.tier == .steady)
        }
        #expect(h.model.bodyAge(drawn: after) == h.model.bodyAge(drawn: before) && h.model.bodyAge(drawn: after) != nil)
    }

    @Test("锁定（与未判定且预判锁定）：不调端口、读数一律为 nil；解锁之后读得到，再锁上读数立刻消失、load 清空")
    func lockedHidesReadouts() async throws {
        let h = try Harness(entitlement: .trialExpired(endedAt: ReadoutFixtures.now.addingTimeInterval(-60)))
        h.insights.reports = [ReadoutFixtures.report()]
        h.scene.detail = SceneTodayDetail(
            at: ReadoutFixtures.now, since: ReadoutFixtures.now, buckets: [], stepsNow: 520, stepRatePerMinute120: nil, projectedSteps: nil,
            stepCap: 10_000, habitualBedtime: nil, forecastEnd: ReadoutFixtures.now
        )
        await h.model.load()
        #expect(h.insights.calls.isEmpty && h.scene.calls.isEmpty && h.experiment.calls.isEmpty)
        let drawn = ReadoutFixtures.snapshot()
        #expect(!h.model.admitsReadouts && h.model.todayReport(drawn: drawn) == nil && h.model.todayDetail == nil)
        #expect(h.model.slope(drawn: drawn, firstRun: false, hrv: nil) == nil)
        #expect(h.model.weather(drawn: drawn, at: ReadoutFixtures.now) == nil)

        h.entitlement.entitlement = .unlocked
        await h.model.load()
        #expect(h.model.todayReport(drawn: drawn) != nil && h.model.todayDetail?.stepsNow == 520)

        h.entitlement.entitlement = .revoked(at: ReadoutFixtures.now)
        #expect(h.model.todayReport(drawn: drawn) == nil && h.model.todayDetail == nil, "判定一变读数即消失，不等重读")
        await h.model.load()
        #expect(!h.model.isLoaded)

        let pending = try Harness(entitlement: nil)
        pending.entitlement.cached = .trialAvailable
        await pending.model.load()
        #expect(pending.insights.calls.isEmpty, "未判定且缓存锁定：同画面一样不出")
        pending.entitlement.cached = .unlocked
        await pending.model.load()
        #expect(pending.insights.calls == ["reports", "latestAgeWeekly", "figureAgeRecords"], "未判定、缓存放行：同画面一样出")
    }

    /// The look follows the person's own mark "not feeling well" a night late, so the pages ask for the mark (`UnwellMark`).
    @Test("The person's own mark is read with the rest, again by itself when the check-in closes, and a lock hides it; with nobody to ask there is none")
    func unwellMark() async throws {
        let h = try Harness()
        h.checkIn.mark = .on
        #expect(h.model.unwellMark == nil, "not read yet")
        await h.model.load()
        #expect(h.model.unwellMark == .on)

        h.checkIn.mark = .over
        let reads: Int = h.insights.calls.count
        await h.model.loadUnwellMark()
        #expect(h.model.unwellMark == .over && h.insights.calls.count == reads, "nothing else is read again")

        h.entitlement.entitlement = .revoked(at: ReadoutFixtures.now)
        #expect(h.model.unwellMark == nil)
        await h.model.loadUnwellMark()
        h.entitlement.entitlement = .unlocked
        #expect(h.model.unwellMark == .over, "nothing was read under the lock")

        let example = HomeReadoutsModel(
            insights: h.insights, scene: h.scene, experiment: h.experiment, health: h.health, settings: h.settings, whoop: h.whoop,
            entitlement: h.entitlement, checkIn: nil, language: .en, now: { ReadoutFixtures.now }
        )
        await example.load()
        #expect(example.isLoaded && example.unwellMark == nil)
    }

    @Test("关闭身体年龄：不读周更、身体年龄页不读序列、什么都不给（端口的序列不按偏好过滤，这里挡）")
    func optedOutHidesBodyAge() async throws {
        let h = try Harness()
        h.settings.preferences.bodyAgeOptOut = true
        h.insights.ageWeekly = Self.weekly(estimate: ReadoutFixtures.estimate(delta: -2.6, lower: -6.1, upper: 0.4, displayed: nil))
        await h.model.load()
        await h.model.loadDetail(.bodyAge)
        #expect(!h.insights.calls.contains("latestAgeWeekly"))
        #expect(!h.insights.calls.contains("series(bodyAge)"))
        #expect(h.model.bodyAge(drawn: ReadoutFixtures.snapshot()) == nil)
        #expect(h.model.bodyAgeFactors.isEmpty)
        #expect(h.model.series(.bodyAge) == nil)
    }

    @Test("手机设成和历、佛历：今天与实际年龄照样按公历（只取日历的时区），读得到今天的报告；2028-02-29 也不落成非法日期")
    func nonGregorianCalendarKeepsGregorianDays() async throws {
        let leapNoon = Date(timeIntervalSince1970: TimeInterval(LocalDay(year: 2028, month: 2, day: 29).dayNumber) * 86_400 + 12 * 3_600)
        for identifier in [Calendar.Identifier.japanese, .buddhist] {
            let h = try Harness(calendarIdentifier: identifier)
            h.health.healthFacts = HealthProfileFacts(
                sex: .male, dateOfBirth: DateComponents(year: 1986, month: 3, day: 2), menstrualCycleLengthDays: nil
            )
            let today = ReadoutFixtures.report()
            h.insights.reports = [today]
            await h.model.load()

            #expect(h.model.today == ReadoutFixtures.today, "\(identifier)")
            #expect(h.model.actualAge == 40, "\(identifier)")
            #expect(h.model.todayReport(drawn: ReadoutFixtures.snapshot()) == today, "\(identifier)")
            let leap = try Harness(now: leapNoon, calendarIdentifier: identifier)
            #expect(leap.model.today == LocalDay(year: 2028, month: 2, day: 29), "\(identifier)")
        }
    }

    @Test("While it calibrates (A10): no body age in the report, a calibrating weekly estimate → an early number, and what makes it younger")
    func earlyEstimateFromLatestWeekly() async throws {
        let h = try Harness()
        h.health.healthFacts = HealthProfileFacts(
            sex: .male, dateOfBirth: DateComponents(year: 1986, month: 3, day: 2), menstrualCycleLengthDays: nil
        )
        h.insights.reports = [ReadoutFixtures.report(haze: .partial([.bodyAgeCalibrating]))]
        h.insights.ageWeekly = Self.weekly(estimate: ReadoutFixtures.estimate(delta: -2.6, lower: -6.1, upper: 0.4, displayed: nil))
        await h.model.load()

        #expect(h.model.actualAge == 40)
        guard case .early(let early)? = h.model.bodyAge(drawn: ReadoutFixtures.snapshot(sketch: [.lockedBody])) else {
            Issue.record("校准中应给早期估计")
            return
        }
        #expect(early.figures == BodyAgeFigures(actualAge: 40, delta: -3, weekIndex: 352))
        #expect(h.model.bodyAgeFactors.map(\.metric) == [.vo2Max, .sleepRHR, .sleepRegularity, .walkingSpeed])
    }

    /// Someone who already has years of nights sees them being read on the first run: "not read yet", not "a week to go".
    @Test("Without a weekly estimate: a week of nights to go, or not read yet while the past nights are being read for the first time")
    func bodyAgeWithoutAnEstimate() async throws {
        let h = try Harness()
        h.insights.reports = [ReadoutFixtures.report()]
        await h.model.load()
        #expect(h.model.bodyAge(drawn: ReadoutFixtures.snapshot()) == .waiting(.nights))
        #expect(h.model.bodyAge(drawn: ReadoutFixtures.snapshot(), isReadingHistory: true) == .waiting(.notRead))
        #expect(h.model.bodyAge(drawn: ReadoutFixtures.snapshot(), needsProfile: true) == .waiting(.profile))
    }

    @Test("正式值：报告里的身体年龄优先；身体年龄页的数据来源只列四项（AgeEngine 3.7.0 起没有血压计一行）")
    func releasedBodyAgeAndItsSources() async throws {
        let h = try Harness()
        let summary = BodyAgeSummary(displayDelta: -6, interval: -8.4...(-4.1), presentation: .youngerThanPeers, weekIndex: 352, lowConfidenceItems: [])
        h.insights.reports = [ReadoutFixtures.report(bodyAge: summary)]
        let contributions = AgeMetric.allCases.map { ReadoutFixtures.contribution($0, years: -0.5) }
        h.insights.ageWeekly = Self.weekly(
            estimate: ReadoutFixtures.estimate(delta: -6.2, lower: -8.4, upper: -4.1, displayed: -6, contributions: contributions),
            scoredNights: 60, vo2: 3, walking: 6
        )
        await h.model.load()
        guard case .released(let figures)? = h.model.bodyAge(drawn: ReadoutFixtures.snapshot()) else {
            Issue.record("报告有身体年龄应为正式值")
            return
        }
        #expect(figures == BodyAgeFigures(actualAge: nil, delta: -6, weekIndex: 352), "生日不知道：只有 Δ")
        let sources = h.model.dataSources(for: .bodyAge)
        #expect(sources.flatMap(\.inputs) == [.cardioFitness, .sleepingHeartRate, .sleepRegularity, .walkingSpeed])
        #expect(!sources.contains { $0.source == .healthApp })
    }

    @Test("详情页按页现取：坡度要 28 夜 HRV 与睡眠心率（带的退路、SDNN 标记、昨晚睡眠心率）；天气与今天的路要入睡钟点；今天的路另重读步数")
    func detailPagesLoadSeriesOnDemand() async throws {
        let h = try Harness()
        let report = ReadoutFixtures.report(band: nil, bandPosition: nil)
        h.insights.reports = [report]
        await h.model.load()

        let anchor = report.day
        h.insights.seriesByMetric[.hrv] = MetricSeries(
            metric: .hrv, style: MetricStyleCatalog.style(for: .hrv), days: anchor...anchor,
            points: [SeriesPoint.logarithmic(
                day: anchor, value: 44, rolling7: log(46.0), band: log(41.0)...log(55.0), uncertainty: nil, outlier: nil,
                excludedFromBaseline: false, source: .appleWatch, deviceEpoch: 0, annotationIDs: [], hrvMeasure: .sdnn
            )],
            annotations: [],
            summary: SeriesSummary(latestWeekMean: nil, previousFourWeekMean: nil, change: nil, verdict: .notEnoughChangeToCall, validDays: 1, coverage: 1)
        )
        h.insights.seriesByMetric[.sleepingHeartRate] = MetricSeries(
            metric: .sleepingHeartRate, style: MetricStyleCatalog.style(for: .sleepingHeartRate), days: anchor...anchor,
            points: [SeriesPoint(
                day: anchor, value: 54, rolling7: nil, lnValue: nil, band: nil, uncertainty: nil, outlier: nil, excludedFromBaseline: false,
                source: .whoop, deviceEpoch: 0, annotationIDs: []
            )],
            annotations: [],
            summary: SeriesSummary(latestWeekMean: nil, previousFourWeekMean: nil, change: nil, verdict: .notEnoughChangeToCall, validDays: 1, coverage: 1)
        )
        // Home's own two (the usuals) are read by now; the page's come after them.
        let home: Int = h.insights.seriesRequests.count
        await h.model.loadDetail(.slope)
        let requested = h.insights.seriesRequests.dropFirst(home)
        #expect(requested.map(\.metric) == [.hrv, .sleepingHeartRate])
        #expect(requested.first?.days == ReadoutFixtures.today.adding(days: -28)...ReadoutFixtures.today.adding(days: -1))
        #expect(requested.last?.days == NotebookWeek.sleepRange(today: ReadoutFixtures.today), "the weeks its usual comes from")
        let drawn = ReadoutFixtures.snapshot()
        guard case .reading(let readout)? = h.model.slope(drawn: drawn, firstRun: false, hrv: h.model.series(.hrv)) else {
            Issue.record("应出读数")
            return
        }
        #expect(readout.isSDNN && readout.usualRange != nil, "报告没补齐带：退回序列的带")
        #expect(h.model.sleepingHeartRate(drawn: drawn) == 54)
        #expect(h.model.heartAgainstUsual(drawn: drawn) == nil, "a series without a usual gives last night alone")

        // Steps reads no series. Energy says since when the person has been awake (D-UI-28), and reads the bedtime for it.
        let slopeRequests: Int = h.insights.seriesRequests.count
        await h.model.loadDetail(.road)
        #expect(h.insights.seriesRequests.count == slopeRequests)
        #expect(h.scene.calls.filter { $0 == "todayDetail" }.count == 2)
        for page in [HomeLayout.Entry.weather, .energy] {
            let before: Int = h.insights.seriesRequests.count
            await h.model.loadDetail(page)
            let requested = h.insights.seriesRequests.dropFirst(before)
            #expect(requested.map(\.metric) == [.bedtime], "\(page)")
            #expect(requested.map(\.days) == [TodayReport.lookup(today: ReadoutFixtures.today)], "\(page)")
        }
    }

    @Test("You today reads last night's bedtime, and the nights', the heart's and the steps' weeks behind last night; each number stands beside its usual or not at all")
    func youTodayAgainstTheUsual() async throws {
        let h = try Harness()
        let report = ReadoutFixtures.report()
        h.insights.reports = [report]
        h.insights.seriesByMetric[.steps] = Self.series(.steps, usual: nil, values: Array(repeating: 7_940, count: 28))
        await h.model.load()
        let drawn = ReadoutFixtures.snapshot()
        #expect(h.model.heartAgainstUsual(drawn: drawn) == nil && h.model.stepsAgainstUsual(drawn: drawn) == nil, "read when the page opens")

        h.insights.seriesByMetric[.sleepingHeartRate] = Self.lastNight(.sleepingHeartRate, day: report.day, value: 58.4, usual: 53.8)
        h.insights.seriesByMetric[.steps] = Self.lastNight(.steps, day: report.day, value: 4_208, usual: 9_999)
        let home: Int = h.insights.seriesRequests.count
        await h.model.loadDetail(.figureAge)
        let requested = h.insights.seriesRequests.dropFirst(home)
        #expect(requested.map(\.metric) == [.bedtime, .sleepDuration, .sleepingHeartRate, .steps])
        #expect(requested.map(\.days) == [
            TodayReport.lookup(today: ReadoutFixtures.today), NotebookWeek.sleepRange(today: ReadoutFixtures.today),
            NotebookWeek.sleepRange(today: ReadoutFixtures.today), NotebookWeek.stepsRange(today: ReadoutFixtures.today),
        ])
        #expect(h.model.heartAgainstUsual(drawn: drawn) == AgainstUsual(value: 58, usual: 54))
        // The typical day is the walk's (`TypicalSteps`), not the series' own four-week mean, so that every page says one usual day.
        #expect(h.model.stepsAgainstUsual(drawn: drawn) == AgainstUsual(value: 4_208, usual: 7_900))

        h.insights.seriesByMetric[.sleepingHeartRate] = Self.lastNight(.sleepingHeartRate, day: report.day, value: 58.4, usual: nil)
        await h.model.loadDetail(.figureAge)
        #expect(h.model.heartAgainstUsual(drawn: drawn) == nil, "half of the pair says nothing")
        h.entitlement.entitlement = .revoked(at: ReadoutFixtures.now)
        #expect(h.model.stepsAgainstUsual(drawn: drawn) == nil)
    }

    @Test("You today's late night and its seven bars: from the bedtime, the usual bedtime and the nights' hours, once the page has read them")
    func youTodaysBars() async throws {
        let h = try Harness()
        let report = ReadoutFixtures.report()
        h.insights.reports = [report]
        // The page's week ends on the latest record's day, last night's (without one it would end on today, whose night is to come).
        h.insights.figureAgeRecords = [FigureAgeReadoutTests.record(daysAgo: 0, level: .old, reason: .lateBedtime)]
        // The usual bedtime, 11:30 PM tonight.
        h.scene.detail = SceneTodayDetail(
            at: ReadoutFixtures.now, since: ReadoutFixtures.now, buckets: [], stepsNow: 520, stepRatePerMinute120: nil, projectedSteps: nil,
            stepCap: 10_000, habitualBedtime: ReadoutFixtures.now.addingTimeInterval(ReadoutFixtures.hours(13.5)), forecastEnd: ReadoutFixtures.now
        )
        // 1:40 AM, in minutes of the clock, and 5 hours 30 where 7 hours 36 are usual.
        h.insights.seriesByMetric[.bedtime] = Self.lastNight(.bedtime, day: report.day, value: 100, usual: nil)
        await h.model.load()
        let drawn = ReadoutFixtures.snapshot()
        #expect(h.model.bedtimeAgainstUsual(drawn: drawn) == nil, "read when the page opens")

        h.insights.seriesByMetric[.sleepDuration] = Self.lastNight(.sleepDuration, day: report.day, value: 5.5, usual: 7.6)
        await h.model.loadDetail(.figureAge)
        let late = try #require(h.model.bedtimeAgainstUsual(drawn: drawn))
        #expect(late.bedtime == h.model.sleepWindow(drawn: drawn)?.lowerBound && late.usual == h.model.todayDetail?.habitualBedtime)
        let bars = try #require(h.model.nightBars(drawn: drawn))
        #expect(bars.nights.map(\.day) == h.model.figureAgePage(drawn: drawn)?.week && bars.nights.last?.day.day == report.day)
        #expect(bars.nights.last?.height == NightBars.height(hours: 5.5) && bars.usual == DurationParts(hours: 7, minutes: 36))

        h.entitlement.entitlement = .revoked(at: ReadoutFixtures.now)
        #expect(h.model.bedtimeAgainstUsual(drawn: drawn) == nil && h.model.nightBars(drawn: drawn) == nil)
    }

    /// A series with one day's value and its own usual.
    private static func lastNight(_ metric: MetricID, day: LocalDay, value: Double, usual: Double?) -> MetricSeries {
        MetricSeries(
            metric: metric, style: MetricStyleCatalog.style(for: metric), days: day...day,
            points: [SeriesPoint(
                day: day, value: value, rolling7: nil, lnValue: nil, band: nil, uncertainty: nil, outlier: nil, excludedFromBaseline: false,
                source: .appleWatch, deviceEpoch: 0, annotationIDs: []
            )],
            annotations: [],
            summary: SeriesSummary(latestWeekMean: nil, previousFourWeekMean: usual, change: nil, verdict: .notEnoughChangeToCall, validDays: 1, coverage: 1)
        )
    }

    @Test("Home's slope reads no HRV series: opening the slope page (its series has a band and SDNN nights) does not change it")
    func homeSlopeDoesNotDependOnTheSlopePage() async throws {
        let h = try Harness()
        let report = ReadoutFixtures.report(band: nil, bandPosition: nil)
        h.insights.reports = [report]
        await h.model.load()
        let drawn = ReadoutFixtures.snapshot()
        let before = h.model.slope(drawn: drawn, firstRun: false, hrv: nil)
        guard case .reading(let home)? = before else {
            Issue.record("today's report has readiness: Home has a reading")
            return
        }
        #expect(home.usualRange == nil && !home.isSDNN, "the report has no band yet and Home reads no HRV series")

        h.insights.seriesByMetric[.hrv] = MetricSeries(
            metric: .hrv, style: MetricStyleCatalog.style(for: .hrv), days: report.day...report.day,
            points: [SeriesPoint.logarithmic(
                day: report.day, value: 44, rolling7: log(46.0), band: log(41.0)...log(55.0), uncertainty: nil, outlier: nil,
                excludedFromBaseline: false, source: .appleWatch, deviceEpoch: 0, annotationIDs: [], hrvMeasure: .sdnn
            )],
            annotations: [],
            summary: SeriesSummary(latestWeekMean: nil, previousFourWeekMean: nil, change: nil, verdict: .notEnoughChangeToCall, validDays: 1, coverage: 1)
        )
        await h.model.loadDetail(.slope)
        #expect(h.model.slope(drawn: drawn, firstRun: false, hrv: nil) == before, "the same before and after the page was opened")
        guard case .reading(let page)? = h.model.slope(drawn: drawn, firstRun: false, hrv: h.model.series(.hrv)) else {
            Issue.record("the slope page has a reading")
            return
        }
        #expect(page.usualRange != nil && page.isSDNN, "the page falls back to its series' band and names the SDNN nights")
    }

    @Test("夜班（正午之后才睡，醒来日 = 夜锚点日 = 今天）：坡度详情页的 28 夜止于今天，「Last night」的睡眠心率读得到")
    func slopeDetailIncludesTodaysAnchorNightForNightShift() async throws {
        let h = try Harness()
        let today = ReadoutFixtures.today
        h.insights.reports = [ReadoutFixtures.report(day: today, wakeDay: today)]
        h.insights.seriesByMetric[.sleepingHeartRate] = MetricSeries(
            metric: .sleepingHeartRate, style: MetricStyleCatalog.style(for: .sleepingHeartRate), days: today...today,
            points: [SeriesPoint(
                day: today, value: 57, rolling7: nil, lnValue: nil, band: nil, uncertainty: nil, outlier: nil, excludedFromBaseline: false,
                source: .whoop, deviceEpoch: 0, annotationIDs: []
            )],
            annotations: [],
            summary: SeriesSummary(latestWeekMean: nil, previousFourWeekMean: nil, change: nil, verdict: .notEnoughChangeToCall, validDays: 1, coverage: 1)
        )
        await h.model.load()
        let home: Int = h.insights.seriesRequests.count
        await h.model.loadDetail(.slope)
        let requests = h.insights.seriesRequests.dropFirst(home)
        #expect(requests.map(\.metric) == [.hrv, .sleepingHeartRate])
        #expect(requests.first?.days == today.adding(days: -27)...today, "仍是 28 夜")
        #expect(requests.last?.days.contains(today) == true)
        #expect(h.model.sleepingHeartRate(drawn: ReadoutFixtures.snapshot()) == 57)

        // You today reads the same nights, so that both pages say one heart rate beside one usual.
        await h.model.loadDetail(.figureAge)
        #expect(h.insights.seriesRequests.last { $0.metric == .sleepingHeartRate }?.days == requests.last?.days)
        #expect(h.model.sleepingHeartRate(drawn: ReadoutFixtures.snapshot()) == 57)
    }

    /// A series whose summary says `usual`, with `values` on the days before today, the latest first.
    private static func series(_ metric: MetricID, usual: Double?, values: [Double] = []) -> MetricSeries {
        let points: [SeriesPoint] = values.enumerated().reversed().map { offset, value in
            SeriesPoint(
                day: ReadoutFixtures.today.adding(days: -1 - offset), value: value, rolling7: nil, lnValue: nil, band: nil, uncertainty: nil,
                outlier: nil, excludedFromBaseline: false, source: .appleWatch, deviceEpoch: 0, annotationIDs: []
            )
        }
        return MetricSeries(
            metric: metric, style: MetricStyleCatalog.style(for: metric), days: ReadoutFixtures.today.adding(days: -40)...ReadoutFixtures.today,
            points: points, annotations: [],
            summary: SeriesSummary(
                latestWeekMean: nil, previousFourWeekMean: usual, change: nil, verdict: .notEnoughChangeToCall, validDays: points.count, coverage: 1
            )
        )
    }

    @Test("The usual night and the typical day (D-UI-25): read once a day, after what Home draws first; last night stands beside the usual, both or neither")
    func theUsualsAreReadOnceADay() async throws {
        let h = try Harness()
        await h.model.load()
        #expect(h.insights.seriesRequests.isEmpty, "no report yet: nothing to set beside a usual")

        let today = ReadoutFixtures.report()
        h.insights.reports = [today]
        h.insights.seriesByMetric[.sleepDuration] = Self.series(.sleepDuration, usual: 7.6)
        h.insights.seriesByMetric[.steps] = Self.series(.steps, usual: nil, values: Array(repeating: 6_350, count: 28))
        var loadedBefore: [Bool] = []
        h.insights.onSeries = { _ in loadedBefore.append(h.model.isLoaded) }
        await h.model.load()
        #expect(loadedBefore == [true, true], "Home has what it draws before either series is read")
        #expect(h.insights.seriesRequests.map(\.metric) == [.sleepDuration, .steps])
        #expect(h.insights.seriesRequests.first?.days == NotebookWeek.sleepRange(today: ReadoutFixtures.today), "as the week's tab reads them")
        #expect(h.insights.seriesRequests.last?.days == NotebookWeek.stepsRange(today: ReadoutFixtures.today))

        let slept = try #require(today.coverage.asleepHours)
        #expect(h.model.sleepAgainstUsual(drawn: ReadoutFixtures.snapshot()) == SleepAgainstUsual.make(sleptHours: slept, usualHours: 7.6))
        #expect(h.model.sleepAgainstUsual(drawn: ReadoutFixtures.snapshot()) != nil && h.model.typicalSteps == 6_350)

        await h.model.load()
        #expect(h.insights.seriesRequests.count == 2, "the same day, the same history: not read again")
        h.insights.reports.append(ReadoutFixtures.report(day: ReadoutFixtures.today.adding(days: -20), wakeDay: nil))
        await h.model.load()
        #expect(h.insights.seriesRequests.count == 4, "the history grew (the first import): read again")

        h.insights.reports = [ReadoutFixtures.report(day: ReadoutFixtures.today.adding(days: -2), wakeDay: nil)]
        await h.model.load()
        let waiting = ReadoutFixtures.snapshot(weather: nil, sketch: [.dashedGround, .emptySky])
        #expect(h.model.sleepAgainstUsual(drawn: waiting) == nil, "last night is not in yet: the usual alone says nothing")
    }

    @Test("The week's recovery beside the usual comes from the report the slope is read from; a lock hides it")
    func recoveryPercent() async throws {
        let h = try Harness()
        // 42 ms against a usual range of 41 to 55 ms, whose middle is 47.5 ms (the ratio's own middle).
        h.insights.reports = [ReadoutFixtures.report(milliseconds: 42)]
        #expect(h.model.recoveryPercent(drawn: ReadoutFixtures.snapshot()) == nil, "nothing read yet")
        await h.model.load()
        #expect(h.model.recoveryPercent(drawn: ReadoutFixtures.snapshot()) == -12)
        h.entitlement.entitlement = .revoked(at: ReadoutFixtures.now)
        #expect(h.model.recoveryPercent(drawn: ReadoutFixtures.snapshot()) == nil)

        // No usual range in the report yet: no number, as the slope's own page then has none on Home.
        h.entitlement.entitlement = .unlocked
        h.insights.reports = [ReadoutFixtures.report(milliseconds: 42, band: nil, bandPosition: nil)]
        await h.model.load()
        #expect(h.model.recoveryPercent(drawn: ReadoutFixtures.snapshot()) == nil)
    }

    @Test("A usual that comes back locked is not kept, and is read again after the unlock; a lock hides both at once")
    func lockedUsuals() async throws {
        let h = try Harness()
        h.insights.reports = [ReadoutFixtures.report()]
        h.insights.seriesByMetric[.sleepDuration] = Self.series(.sleepDuration, usual: 7.6)
        h.insights.seriesByMetric[.steps] = Self.series(.steps, usual: nil, values: Array(repeating: 6_350, count: 28))
        h.insights.onSeries = { _ in h.entitlement.entitlement = .revoked(at: ReadoutFixtures.now) }
        await h.model.load()
        #expect(h.insights.seriesRequests.map(\.metric) == [.sleepDuration], "the read stops at the lock")

        h.insights.onSeries = nil
        h.entitlement.entitlement = .unlocked
        #expect(h.model.sleepAgainstUsual(drawn: ReadoutFixtures.snapshot()) == nil && h.model.typicalSteps == nil)
        await h.model.load()
        #expect(h.model.sleepAgainstUsual(drawn: ReadoutFixtures.snapshot()) != nil && h.model.typicalSteps == 6_350)

        h.entitlement.entitlement = .revoked(at: ReadoutFixtures.now)
        #expect(h.model.sleepAgainstUsual(drawn: ReadoutFixtures.snapshot()) == nil && h.model.typicalSteps == nil)
    }

    /// 只有锚点日一点的入睡钟点序列。
    private static func bedtimeSeries(day: LocalDay, minute: Double) -> MetricSeries {
        MetricSeries(
            metric: .bedtime, style: MetricStyleCatalog.style(for: .bedtime), days: day...day,
            points: [SeriesPoint(
                day: day, value: minute, rolling7: nil, lnValue: nil, band: nil, uncertainty: nil, outlier: nil, excludedFromBaseline: false,
                source: .whoop, deviceEpoch: 0, annotationIDs: []
            )],
            annotations: [],
            summary: SeriesSummary(latestWeekMean: nil, previousFourWeekMean: nil, change: nil, verdict: .notEnoughChangeToCall, validDays: 1, coverage: 1)
        )
    }

    /// 洛杉矶日历、此刻 `now`：锚点日 `anchor` 那晚入睡钟点 `minute`、在床 7 小时 20 分，打开 You today 那一页读到的在床时段。
    private static func losAngelesSleepWindow(anchor: LocalDay, minute: Double, now: Date) async throws -> ClosedRange<Date>? {
        let zone = try #require(TimeZone(identifier: "America/Los_Angeles"))
        let h = try Harness(timeZone: zone, now: now)
        h.insights.reports = [ReadoutFixtures.report(day: anchor, wakeDay: anchor.adding(days: 1))]
        h.insights.seriesByMetric[.bedtime] = bedtimeSeries(day: anchor, minute: minute)
        await h.model.load()
        await h.model.loadDetail(.figureAge)
        return h.model.sleepWindow(drawn: ReadoutFixtures.snapshot())
    }

    @Test("在床时段按那晚入睡时的时区偏移，不按此刻的：夏令时结束、开始后的早上读，昨晚 23:10 入睡照样落在 23:10；切换当夜两点后才睡也落对")
    func sleepWindowUsesTheNightsOffset() async throws {
        let fallNight = LocalDay(year: 2026, month: 10, day: 31)
        let fallMorning = Date(timeIntervalSince1970: 1_793_556_000)  // 2026-11-01 10:00 PST
        let fallWindow = try await Self.losAngelesSleepWindow(anchor: fallNight, minute: 1_390, now: fallMorning)
        let fall = try #require(fallWindow)
        #expect(fall.lowerBound == Date(timeIntervalSince1970: 1_793_513_400), "23:10 PDT = 06:10Z，不是按此刻偏移的 00:10 PDT")
        #expect(abs(fall.upperBound.timeIntervalSince1970 - 1_793_539_800) < 1e-6, "05:30 PST = 13:30Z")
        let fallLateWindow = try await Self.losAngelesSleepWindow(anchor: fallNight, minute: 180, now: fallMorning)
        let fallLate = try #require(fallLateWindow)
        #expect(fallLate.lowerBound == Date(timeIntervalSince1970: 1_793_530_800), "切换之后的 03:00 PST = 11:00Z")

        let springNight = LocalDay(year: 2027, month: 3, day: 13)
        let springMorning = Date(timeIntervalSince1970: 1_805_043_600)  // 2027-03-14 10:00 PDT
        let springWindow = try await Self.losAngelesSleepWindow(anchor: springNight, minute: 1_390, now: springMorning)
        let spring = try #require(springWindow)
        #expect(spring.lowerBound == Date(timeIntervalSince1970: 1_805_008_200), "23:10 PST = 07:10Z，不是按此刻偏移的 22:10 PST")
        #expect(abs(spring.upperBound.timeIntervalSince1970 - 1_805_034_600) < 1e-6, "07:30 PDT = 14:30Z")
        let springLateWindow = try await Self.losAngelesSleepWindow(anchor: springNight, minute: 200, now: springMorning)
        let springLate = try #require(springLateWindow)
        #expect(springLate.lowerBound == Date(timeIntervalSince1970: 1_805_019_600), "切换之后的 03:20 PDT = 10:20Z")
    }

    @Test("记分卡：句子按 ForecastScorecardCopy（命中率与两个基线 + 结论）；没有记分卡时一句「攒够 N 条」；读之前没有句子")
    func scorecardLines() async throws {
        let h = try Harness()
        #expect(h.model.forecastScorecardLines == nil)
        await h.model.load()
        #expect(h.model.forecastScorecardLines == ForecastScorecardCopy.lines(nil, language: .en))
        h.experiment.scorecard = Self.scorecard()
        await h.model.load()
        #expect(h.model.forecastScorecard?.labels == 48)
        #expect(h.model.forecastScorecardLines == ForecastScorecardCopy.lines(Self.scorecard(), language: .en))
        #expect(h.model.forecastScorecardLines?.count == 2)
    }

    @Test("数据来源行跟夜间来源：只戴 Apple Watch 不出 WHOOP；WHOOP 来源的坡度页写 Data by WHOOP")
    func dataSourcesFollowNightSource() throws {
        let h = try Harness()
        #expect(h.model.showsDataByWhoop(for: .slope))
        h.whoop.nightSource = .appleWatch
        #expect(!h.model.showsDataByWhoop(for: .slope))
        #expect(HomeLayout.Entry.allCases.allSatisfy { page in !h.model.dataSources(for: page).contains { $0.source == .whoop } })
    }

    @Test("sceneRevision 没变不重读，变了才重读")
    func reloadsOnlyWhenTheSceneChanged() async throws {
        let h = try Harness()
        await h.model.load()
        await h.model.reloadIfChanged(drawnAt: nil)
        #expect(h.insights.calls.filter { $0 == "reports" }.count == 1)
        h.scene.sceneRevision += 1
        await h.model.reloadIfChanged(drawnAt: nil)
        #expect(h.insights.calls.filter { $0 == "reports" }.count == 2)
    }

    @Test("One refresh, one load: the new revision and the new snapshot it wrote read once, whichever reaches the model first; a snapshot found without a new revision, a new day and the body-age switch read again (8 November 2026)")
    func oneRefreshOneLoad() async throws {
        let first = ReadoutFixtures.now
        let second = first.addingTimeInterval(300)
        let h = try Harness()
        await h.model.load(drawnAt: first)
        #expect(h.insights.calls.filter { $0 == "reports" }.count == 1)

        // A scene refresh: the revision, then the snapshot it wrote (`SceneScreenContent`'s two triggers).
        h.scene.sceneRevision += 1
        await h.model.reloadIfChanged(drawnAt: second)
        await h.model.reloadIfChanged(drawnAt: second)
        #expect(h.insights.calls.filter { $0 == "reports" }.count == 2, "the second trigger of the same refresh does not read")
        #expect(h.experiment.calls.count == 2 && h.scene.calls.filter { $0 == "todayDetail" }.count == 2)

        // The minute reload found a snapshot an observer wrote (no new revision): read.
        let third = second.addingTimeInterval(60)
        await h.model.reloadIfChanged(drawnAt: third)
        #expect(h.insights.calls.filter { $0 == "reports" }.count == 3)

        // The body-age switch (and the entitlement) always read.
        await h.model.load(drawnAt: third)
        #expect(h.insights.calls.filter { $0 == "reports" }.count == 4)
    }

    @Test("A new day reads again with the same revision and snapshot (the window moves)")
    func aNewDayReadsAgain() async throws {
        let zone = ZoneBox(try #require(TimeZone(secondsFromGMT: 0)))
        let h = Harness(zone: zone, now: ReadoutFixtures.now)
        await h.model.load(drawnAt: ReadoutFixtures.now)
        await h.model.reloadIfChanged(drawnAt: ReadoutFixtures.now)
        #expect(h.insights.calls.filter { $0 == "reports" }.count == 1)
        zone.value = try #require(TimeZone(secondsFromGMT: 14 * 3_600))
        await h.model.reloadIfChanged(drawnAt: ReadoutFixtures.now)
        #expect(h.insights.calls.filter { $0 == "reports" }.count == 2, "10:00 UTC is the next day at +14")
    }

    @Test("挡住的读不记 sceneRevision：未判定且没有缓存时 load 什么也不读，判定放行后 sceneRevision 没变 reloadIfChanged 也重读；详情页被挡住清空过同样")
    func blockedLoadDoesNotRecordTheRevision() async throws {
        let h = try Harness(entitlement: nil)
        await h.model.load()
        #expect(h.insights.calls.isEmpty && h.scene.calls.isEmpty && h.experiment.calls.isEmpty)
        #expect(!h.model.isLoaded)

        h.entitlement.entitlement = .unlocked
        await h.model.reloadIfChanged(drawnAt: nil)
        #expect(h.insights.calls == ["reports", "latestAgeWeekly", "figureAgeRecords"])
        #expect(h.model.isLoaded)
        await h.model.reloadIfChanged(drawnAt: nil)
        #expect(h.insights.calls.filter { $0 == "reports" }.count == 1, "读过之后 sceneRevision 没变不再重读")

        h.entitlement.entitlement = .revoked(at: ReadoutFixtures.now)
        await h.model.loadDetail(.slope)
        #expect(!h.model.isLoaded && h.insights.seriesRequests.isEmpty)
        h.entitlement.entitlement = .unlocked
        await h.model.reloadIfChanged(drawnAt: nil)
        #expect(h.insights.calls.filter { $0 == "reports" }.count == 2, "详情页被挡住清空过：放行后同样重读")
    }
}

/// `Readouts/` 的纯函数不 import Ingestion，与 Ingestion 里的同一规则在这里对拍（例外 E10）。
@Suite("Readouts 与 Ingestion 对拍：周序号、回填细线")
struct ReadoutsIngestionParityTests {

    @Test("WeekIndexDate 与 WeekIndex.index 互逆：任一周的星期一回到同一个周序号，前一天是上一周")
    func weekIndexRoundTrips() throws {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = try #require(TimeZone(secondsFromGMT: 8 * 3_600))
        for index in [-3, 0, 1, 52, 300, 352, 1_000] {
            let monday = try #require(WeekIndexDate.mondayStart(ofWeek: index, calendar: calendar))
            #expect(WeekIndex.index(of: monday, calendar: calendar) == index)
            #expect(WeekIndex.index(of: monday.addingTimeInterval(-1), calendar: calendar) == index - 1)
            #expect(calendar.component(.weekday, from: monday) == 2)
        }
    }

    @Test("回填记录 → 细线：夜间一步按四类各自的覆盖天数（拉完满窗）、白天一步按处理过的日子、重放 0.95、完成与不需要不画")
    func backfillProgressMapsToFill() throws {
        let now = Date(timeIntervalSince1970: 1_791_540_000)
        var progress = BackfillProgress(window: now.addingTimeInterval(-90 * 86_400)..<now, startedAt: now)
        progress.sleeps.isDone = true
        progress.recoveries.isDone = true
        #expect(BackfillFill.fraction(progress) == 0.7 * 0.5)
        progress.phase = .health
        progress.dailiesIngested = 40
        progress.dailiesUnavailable = 3
        progress.dailiesFailed = 2
        let health = try #require(BackfillFill.fraction(progress))
        #expect(abs(health - (0.7 + 0.25 * 45.0 / 90.0)) < 1e-12)
        progress.phase = .replay
        #expect(BackfillFill.fraction(progress) == 0.95)
        progress.phase = .completed
        #expect(BackfillFill.fraction(progress) == nil)
        progress.phase = .notNeeded
        #expect(BackfillFill.fraction(progress) == nil)
    }

    @Test("The 90 nights' stamp state: not needed within 28, reading until a read comes back, then read or unavailable (A-4)")
    @MainActor
    func longSeriesState() async throws {
        let h = try HomeReadoutsModelTests.Harness()
        h.insights.reports = [ReadoutFixtures.report()]
        await h.model.load()
        #expect(h.model.longHRVSeriesState(for: .month) == .notNeeded)
        #expect(h.model.longHRVSeriesState(for: .quarter) == .reading, "asked for, not yet read: the stamp says reading")
        await h.model.loadLongHRVSeries()
        #expect(h.model.longHRVSeriesState(for: .quarter) == .unavailable, "the store had none")
        let anchor = ReadoutFixtures.today.adding(days: -1)
        h.insights.seriesByMetric[.hrv] = MetricSeries(
            metric: .hrv, style: MetricStyleCatalog.style(for: .hrv), days: anchor...anchor,
            points: [SeriesPoint.logarithmic(
                day: anchor, value: 44, rolling7: log(46.0), band: log(41.0)...log(55.0), uncertainty: nil, outlier: nil,
                excludedFromBaseline: false, source: .appleWatch, deviceEpoch: 0, annotationIDs: [], hrvMeasure: .sdnn
            )],
            annotations: [],
            summary: SeriesSummary(latestWeekMean: nil, previousFourWeekMean: nil, change: nil, verdict: .notEnoughChangeToCall, validDays: 1, coverage: 1)
        )
        await h.model.loadLongHRVSeries()
        #expect(h.model.longHRVSeriesState(for: .quarter) == .read)
    }
}
