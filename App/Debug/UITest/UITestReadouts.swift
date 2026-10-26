#if DEBUG
import ActionEngine
import AgeEngine
import AppCore
import AppPresentation
import Foundation
import Ingestion
import Insights
import SceneEngine
import VitalsCore

/// UI 测试首页场景的样例来源（Field Notebook，D-UI-10 第 22 条）：五个首页场景（`UITestScenario` 的 `home…`）下，组合根的 Insights、Scene、
/// Experiment 三个端口适配器先问它——报告、详情页的序列、身体年龄周更、预报记分卡、画面那张快照、回填进度与今天的步数细节都是这里写好的
/// 样例，截图巡览与无障碍审计看得到读数而不是「not yet」。不是任何人的数据：数值照样稿（调研地图 map-mock-home 第 2–3 节、
/// map-mock-dark-states 第 6 节）取，只在 D-UI-10 改过的地方不同（身体年龄的类别按 R-P7-33：差 3 年说持平）。
///
/// - **画面也由这里给**：T36 起前台的场景刷新没有结算也写快照（挂 `unsettled`），库里写的夹具一启动就被盖掉；这张快照不经库。
///   首页场景里开始专注不会换画面上的姿态（专注的流程测试用 `unlocked` 场景）。
/// - **时刻**都相对组合根建好的那一刻（`make` 的 `at`）：醒来在此刻之前、天气转换与习惯入睡在此刻之后，任何钟点跑测试读数都成立；
///   报告的醒来日固定是今天（`TodayReport.pick` 认得出）。
/// - 关闭身体年龄照生产的口径挡：报告去掉 `bodyAge`（`reports(days:bodyAgeOptOut:)`），周更由适配器在问它之前挡掉。
/// - 进程里一直装着：删除全部数据之后也照样答（删除流程的测试用 `lockedExpired`，不用首页场景）。
///
/// Release 编译不进（整个文件在 `#if DEBUG` 里；`tools/check-release-harness.sh` 在发布构建里找 `UITestReadouts`）。
struct UITestReadouts: Sendable {
    /// 画面此刻那张快照（`ScenePort.latestSceneSnapshot()`）。
    let snapshot: SceneSnapshot
    /// 快照挂的是 `unsettled`（首跑：还没有任何结算）。
    let snapshotIsUnsettled: Bool
    /// 各夜的报告（夜锚点日升序）。
    let reports: [DailyReport]
    /// 详情页的序列（整段，按要的日子裁）。
    let series: [MetricID: MetricSeries]
    let ageWeekly: AgeWeeklyEvent?
    let scorecard: ForecastScorecard?
    let todayDetail: SceneTodayDetail
    let backfillProgress: BackfillProgress

    /// 一段日子里的报告（夜锚点日落在其中，升序）；关闭身体年龄时去掉 `bodyAge`（与 `InsightsService` 的读口同一口径）。
    func reports(days: ClosedRange<LocalDay>, bodyAgeOptOut: Bool) -> [DailyReport] {
        reports.filter { days.contains($0.day) }.map { Self.presented($0, bodyAgeOptOut: bodyAgeOptOut) }
    }

    func report(for cycleID: CycleID, bodyAgeOptOut: Bool) -> DailyReport? {
        reports.last { $0.cycleID == cycleID }.map { Self.presented($0, bodyAgeOptOut: bodyAgeOptOut) }
    }

    /// 一个指标在一段日子里的序列；没有这个指标为 nil。
    func series(_ metric: MetricID, days: ClosedRange<LocalDay>) -> MetricSeries? {
        guard let whole = series[metric] else { return nil }
        let points = whole.points.filter { days.contains($0.day) }
        return MetricSeries(metric: whole.metric, style: whole.style, days: days, points: points, annotations: [], summary: whole.summary)
    }

    private static func presented(_ report: DailyReport, bodyAgeOptOut: Bool) -> DailyReport {
        guard bodyAgeOptOut, report.bodyAge != nil else { return report }
        return report.enriched(
            bodyAge: nil, action: report.action, feel: report.feel, dataNotes: report.dataNotes, actionVersion: report.versions.action
        )
    }
}

// MARK: - 五个场景

extension UITestReadouts {

    /// 场景的样例；不是首页场景为 nil（不装样例来源）。`language`：快照字幕的语言（app 传 `AppLanguage.current`）。
    static func make(_ scenario: UITestScenario, at now: Date, calendar: Calendar, language: CopyLanguage) -> UITestReadouts? {
        let script: Script
        switch scenario {
        case .fresh, .lockedExpired, .unlocked, .unlockedWithHistory:
            return nil
        case .homeCalibrated:
            script = .calibrated
        case .homeBodyAgeCalibrating:
            script = .bodyAgeCalibrating
        case .homeFirstRun:
            script = .firstRun
        case .homeAppleWatchOnly:
            script = .appleWatchOnly
        case .homeSteepRain:
            script = .steepRain
        }
        return Assembly(script: script, now: now, calendar: calendar, language: language).readouts()
    }

    /// 一个场景的样例数值（`Assembly` 按它组装端口要的值）。时长以此刻为原点：负数在此刻之前。
    struct Script: Sendable {
        var nightSource: NightSource = .whoop
        /// 最近几夜的显示档（旧 → 新，最后一个是昨晚）；空 = 还没有任何结算（首跑）。
        var tiers: [StatusTier] = []
        /// 昨晚的数据还没进来（只戴 Apple Watch、同步之前）：`tiers` 到前天为止，昨晚只有一份临时报告（没有睡眠与准备度）。
        var lastNightPending = false
        /// 每夜 HRV（ms，旧 → 新，最后一个是昨晚；nil = 那一夜没有）。
        var hrvNights: [Double?] = []
        /// 每夜睡眠心率（bpm，同上）。
        var sleepingHeartRates: [Double?] = []
        var asleepHours: Double = 7 + 20.0 / 60
        var inBedHours: Double = 7 + 40.0 / 60
        /// 醒来到此刻多久（小时）；首跑与昨晚待结算（库里没有今晨的睡眠）时不用：今天的步数从当地零点算。
        var hoursAwake: Double = 3.5
        /// 此刻到习惯入睡多久（小时）；首跑没有习惯入睡（nil）。
        var hoursToBedtime: Double? = 13
        var confidence: ConfidenceLevel = .high
        var bodyAge: BodyAgePlan = .none
        /// 今天到此刻的步数与其中近 120 分钟的步数（步速 = 后者 / 120）。
        var steps: Double = 0
        var stepsLast120: Double = 0
        /// 画面上的位置 u 与投影 û。
        var position: Double = 0
        var projectedPosition: Double?
        /// 天气转换（离此刻的小时数，天气）；第一条在醒来那一刻。空 = 天空空白。
        var weather: [WeatherStep] = []
        var sketch: SketchFlags = []
        /// 字幕行上的动作（没有系统状态句时）。
        var action: ActionStep?
        var hasScorecard = true
        /// 回填还在夜间历史那一步（首跑）；否则早已完成。
        var backfilling = false
    }

    struct WeatherStep: Sendable {
        let hoursFromNow: Double
        let weather: Weather
    }

    struct ActionStep: Sendable {
        let id: ActionID
        let parameters: ActionParameters
        let variant: Int
    }

    /// 身体年龄的样例。
    enum BodyAgePlan: Sendable {
        /// 还没有周更（首跑）。
        case none
        /// 已解除校准：显示整数、中心 Δ、Δ 区间。
        case released(displayed: Int, centre: Double, interval: ClosedRange<Double>)
        /// 校准中（A10 的早期估计）：中心 Δ、Δ 区间、四道门的计数。
        case calibrating(centre: Double, interval: ClosedRange<Double>, gate: CalibrationGateInputs)
    }
}

extension UITestReadouts.Script {

    /// 每夜在中心值上的起伏（固定序列，确定性）。
    static let wobble: [Double] = [2, -3, 1, 4, -2, 0, -1, 3, -4, 1]

    /// `count` 夜围绕 `centre` 起伏（× `scale`）。
    static func nights(_ count: Int, around centre: Double, scale: Double = 1) -> [Double?] {
        (0..<count).map { index -> Double? in centre + scale * wobble[index % wobble.count] }
    }

    static let releasedBodyAge = UITestReadouts.BodyAgePlan.released(displayed: -3, centre: -3.2, interval: -5.2 ... -1.1)

    /// 校准完的一天：缓坡 Steady 六天（之前是平地 Go）、HRV 46 在 41–55 里、晴到 4 小时 10 分后转多云、10 小时后下雨；
    /// 身体年龄正式值（Δ −3：持平）；走了 6 240 步，按此刻步速到睡前约 9 100；字幕「A 25-min walk will do」；有记分卡。
    static var calibrated: Self {
        var script = Self()
        script.tiers = [StatusTier](repeating: .go, count: 8) + [StatusTier](repeating: .steady, count: 6)
        script.hrvNights = nights(28, around: 46)
        script.sleepingHeartRates = nights(27, around: 54, scale: 0.5) + [54]
        script.bodyAge = releasedBodyAge
        script.steps = 6_240
        script.stepsLast120 = 440
        script.position = 0.62
        script.projectedPosition = 0.86
        script.weather = [
            UITestReadouts.WeatherStep(hoursFromNow: -3.5, weather: .clear),
            UITestReadouts.WeatherStep(hoursFromNow: 4 + 10.0 / 60, weather: .cloudy),
            UITestReadouts.WeatherStep(hoursFromNow: 10, weather: .rain),
        ]
        script.action = UITestReadouts.ActionStep(id: .walk, parameters: ActionParameters(walkMinutes: 25), variant: 1)
        return script
    }

    /// 身体年龄校准中（A10）：同校准完的一天，小人线稿、体型锁持平；周更只有早期估计（中心 Δ −2.6），四道门过两道
    ///（打分夜 21 / 21、睡眠规律 4 / 4 过；VO2 max 累计 2 / 3、步速 1 / 4 周没过；首个打分夜在 30 天前，没到 8 周豁免）。
    static var bodyAgeCalibrating: Self {
        var script = calibrated
        let gate = CalibrationGateInputs(
            vo2MaxSamples: 2, vo2MaxSamplesTotal: 2, scoredNights: 21, sriValidWeeks: 4, walkingSpeedWeeks: 1, daysSinceFirstScored: 30
        )
        script.bodyAge = .calibrating(centre: -2.6, interval: -6.1 ... 0.9, gate: gate)
        script.sketch = [.figureSketch, .lockedBody]
        return script
    }

    /// 首跑、历史还在回填（A11）：没有任何结算——未结算的画（虚线坡、空天、小人线稿、体型锁）、没有报告与周更；回填在夜间历史那一步、
    /// 细线约填到一半；只有今天的步数（7 180 步，没有习惯入睡所以不外推）。
    static var firstRun: Self {
        var script = Self()
        script.hoursToBedtime = nil
        script.steps = 7_180
        script.stepsLast120 = 900
        script.position = 0.71
        script.sketch = [.dashedGround, .emptySky, .figureSketch, .lockedBody]
        script.hasScorecard = false
        script.backfilling = true
        return script
    }

    /// 只戴 Apple Watch、昨晚的数据还没同步过来：前天之前都是缓坡 Steady；昨晚只有一份临时报告；画面虚线坡、空天，
    /// 字幕「Waiting on sleep data」（`SubtitleComposer` 的 Apple 夜那一句）；身体年龄照最新一次周更；520 步。不出现 WHOOP。
    static var appleWatchOnly: Self {
        var script = Self()
        script.nightSource = .appleWatch
        script.tiers = [StatusTier](repeating: .steady, count: 14)
        script.lastNightPending = true
        script.hrvNights = nights(27, around: 46) + [nil]
        script.sleepingHeartRates = nights(27, around: 54, scale: 0.5) + [nil]
        script.hoursToBedtime = 15
        script.bodyAge = releasedBodyAge
        script.steps = 520
        script.stepsLast120 = 380
        script.position = 0.07
        script.projectedPosition = 0.45
        script.sketch = [.dashedGround, .emptySky]
        return script
    }

    /// 陡坡加雨（Recover 的一天）：Recover 三天（之前 Steady）、HRV 7 夜均值约 34、低于 41–55；睡了 5 小时 50 分；此刻在下雨，
    /// 1 小时 50 分后转多云、5 小时 10 分后又下雨；3 410 步；字幕「Take it easy today」。
    static var steepRain: Self {
        var script = Self()
        script.tiers = [StatusTier](repeating: .steady, count: 10) + [StatusTier](repeating: .recover, count: 3)
        script.hrvNights = nights(21, around: 47) + [40, 36, 33, 32, 34, 31, 33]
        script.sleepingHeartRates = nights(25, around: 54, scale: 0.5) + [58, 60, 61]
        script.asleepHours = 5 + 50.0 / 60
        script.inBedHours = 6
        script.hoursAwake = 7.5
        script.hoursToBedtime = 8
        script.bodyAge = releasedBodyAge
        script.steps = 3_410
        script.stepsLast120 = 300
        script.position = 0.38
        script.projectedPosition = 0.6
        script.weather = [
            UITestReadouts.WeatherStep(hoursFromNow: -7.5, weather: .cloudy),
            UITestReadouts.WeatherStep(hoursFromNow: -40.0 / 60, weather: .rain),
            UITestReadouts.WeatherStep(hoursFromNow: 1 + 50.0 / 60, weather: .cloudy),
            UITestReadouts.WeatherStep(hoursFromNow: 5 + 10.0 / 60, weather: .rain),
        ]
        script.action = UITestReadouts.ActionStep(id: .easyDay, parameters: .none, variant: 0)
        return script
    }
}

// MARK: - 组装

extension UITestReadouts {

    /// 按 `Script` 组装端口要的值：日子按 `calendar`，时刻相对 `now`。
    struct Assembly {
        let script: Script
        let now: Date
        let calendar: Calendar
        let language: CopyLanguage

        static let hour: TimeInterval = 3_600
        static let day: TimeInterval = 86_400
        /// 平常范围（ms，样稿 41–55）。
        static let usualHRV: ClosedRange<Double> = 41...55
        /// 睡眠心率的平常范围（bpm）。
        static let usualSleepingHeartRate: ClosedRange<Double> = 50...58
        /// 阶梯的步数上限（60 岁以下）。
        static let stepCap: Double = 10_000
        static let bucketLength: TimeInterval = 5 * 60
        /// 样例的版本串（不是引擎写的）。
        static let versions = EngineVersions(model: "uitest", age: "uitest", scene: "uitest", action: "uitest", insights: "uitest")

        var today: LocalDay { LocalDay(date: now, calendar: calendar) }
        /// 有过结算（首跑之外）。
        var settled: Bool { !script.tiers.isEmpty }
        /// 今晨醒来；没有今晨的睡眠（首跑、昨晚待结算）为 nil。
        var wake: Date? {
            settled && !script.lastNightPending ? now.addingTimeInterval(-script.hoursAwake * Self.hour) : nil
        }
        var habitualBedtime: Date? { script.hoursToBedtime.map { now.addingTimeInterval($0 * Self.hour) } }
        var weekIndex: Int { WeekIndex.index(of: now, calendar: calendar) }

        func readouts() -> UITestReadouts {
            UITestReadouts(
                snapshot: snapshot(), snapshotIsUnsettled: !settled, reports: reports(), series: allSeries(), ageWeekly: ageWeekly(),
                scorecard: script.hasScorecard ? scorecard() : nil, todayDetail: todayDetail(), backfillProgress: backfillProgress()
            )
        }

        // MARK: 画面

        /// 画面那张快照：档、位置、天气与线稿态照 `Script`，体型持平、走路，字幕与场景服务同一个选句。
        func snapshot() -> SceneSnapshot {
            let tier: StatusTier? = script.lastNightPending ? nil : script.tiers.last
            let timeline: [WeatherTransition] = script.weather.map { step in
                WeatherTransition(at: now.addingTimeInterval(step.hoursFromNow * Self.hour), weather: step.weather)
            }
            let current: Weather? = script.weather.last { $0.hoursFromNow <= 0 }?.weather
            let parameters = SceneParameters(
                slopeTier: SlopeTier(tier: tier), position: script.position, projectedPosition: script.projectedPosition,
                weather: current, body: .level, spirit: SpiritMapper.spirit(for: tier), posture: .walking, keyframePhase: 0,
                sketch: script.sketch, figureOpacity: 1, subtitle: subtitle(), ageLine: "", sceneVersion: SceneEngine.version
            )
            return SceneSnapshot(
                base: parameters, generatedAt: now.addingTimeInterval(-5 * 60), weatherTimeline: timeline, postureTimeline: [],
                eveningEntryAt: nil, ageLineUntil: nil, eveningSubtitle: nil
            )
        }

        /// 字幕行：`SubtitleComposer`——还没有结算或昨晚待结算是等待句（只戴 Apple Watch 的夜说「等待昨晚的数据」），否则动作行。
        func subtitle() -> String {
            let action: String? = script.action.flatMap { step in
                ActionCopy.render(step.id, parameters: step.parameters, variant: step.variant, language: language)
            }
            return SubtitleComposer.subtitle(
                isProvisional: !settled || script.lastNightPending, needsReauth: false,
                appleNight: script.lastNightPending && script.nightSource == .appleWatch, action: action, language: language
            )
        }

        // MARK: 报告

        /// 各夜的报告：`tiers` 每夜一份（最后一份是昨晚，昨晚待结算时是前天），昨晚待结算时另有一份临时报告。
        func reports() -> [DailyReport] {
            let tiers = script.tiers
            guard !tiers.isEmpty else { return [] }
            let lastScored = today.adding(days: script.lastNightPending ? -2 : -1)
            var result: [DailyReport] = []
            for (offset, tier) in tiers.enumerated() {
                let day = lastScored.adding(days: offset - (tiers.count - 1))
                result.append(scoredReport(day: day, tier: tier, isLastNight: !script.lastNightPending && offset == tiers.count - 1))
            }
            if script.lastNightPending {
                result.append(pendingReport(day: today.adding(days: -1)))
            }
            return result
        }

        /// 打过分的一夜：准备度的 7 夜均值与带取 HRV 序列的那一夜（读数与图同源）；身体年龄是那一周的正式值。
        func scoredReport(day: LocalDay, tier: StatusTier, isLastNight: Bool) -> DailyReport {
            let wakeDay = day.adding(days: 1)
            let daysAgo = Double(LocalDay.days(from: wakeDay, to: today))
            let point = hrvPoints().last { $0.day == day }
            let band = point?.band
            let readiness = ReadinessSummary(
                displayTier: tier, sustainedTier: tier, rawTier: tier, displayAdjustment: nil,
                bandPosition: Self.bandPosition(point?.rolling7, band: band), rolling7LnRMSSD: point?.rolling7, band: band,
                contributors: [], driver: .noClearDriver, tierChange: nil
            )
            let coverage = NightCoverage(
                sleepDetected: true, recoveryScored: true, inBedHours: isLastNight ? script.inBedHours : 7.5,
                asleepHours: isLastNight ? script.asleepHours : 7.2, hrvQuality: .good, channelsPresent: [], watchWearHours: nil,
                watchWearAdequate: true
            )
            return DailyReport(
                cycleID: cycleID(day), day: day,
                generatedAt: now.addingTimeInterval(-daysAgo * Self.day - script.hoursAwake * Self.hour + 10 * 60),
                versions: Self.versions, settlementKind: .final, coverage: coverage,
                baseline: BaselineDepth(validHRVNights: 60, bandEstablished: true), confidence: script.confidence, haze: .clear,
                readiness: readiness, offSignal: .none, bodyAge: bodyAgeSummary(), action: nil, feel: nil, dataNotes: [], revision: nil,
                wakeDay: wakeDay
            )
        }

        /// 昨晚待结算（只戴 Apple Watch、同步之前）：临时结算、没有睡眠记录、haze 全（等打分）。
        func pendingReport(day: LocalDay) -> DailyReport {
            let coverage = NightCoverage(
                sleepDetected: false, recoveryScored: false, inBedHours: nil, asleepHours: nil, hrvQuality: .missing, channelsPresent: [],
                watchWearHours: nil, watchWearAdequate: true
            )
            return DailyReport(
                cycleID: cycleID(day), day: day, generatedAt: now.addingTimeInterval(-10 * 60), versions: Self.versions,
                settlementKind: .provisional, coverage: coverage, baseline: BaselineDepth(validHRVNights: 60, bandEstablished: true),
                confidence: nil, haze: .full([.awaitingScore]), readiness: nil, offSignal: .none, bodyAge: nil, action: nil, feel: nil,
                dataNotes: [], revision: nil, wakeDay: today
            )
        }

        /// 周期号：只戴 Apple Watch 的夜是 `aw-<夜锚点日>`（`AppleNightRecord`），其余 `uitest-<夜锚点日>`。
        func cycleID(_ day: LocalDay) -> CycleID {
            let key = String(format: "%04d-%02d-%02d", day.year, day.month, day.day)
            return script.nightSource == .appleWatch ? AppleNightRecord.cycleID(anchorDay: key) : CycleID("uitest-" + key)
        }

        /// 带位置 = (7 夜均值 − 带中心) / 半宽（ln）。
        static func bandPosition(_ rolling: Double?, band: ClosedRange<Double>?) -> Double? {
            guard let rolling, let band, band.upperBound > band.lowerBound else { return nil }
            let centre = (band.lowerBound + band.upperBound) / 2
            return (rolling - centre) / ((band.upperBound - band.lowerBound) / 2)
        }

        // MARK: 序列

        func allSeries() -> [MetricID: MetricSeries] {
            var result: [MetricID: MetricSeries] = [:]
            if !script.hrvNights.isEmpty {
                result[.hrv] = series(.hrv, points: hrvPoints())
            }
            if !script.sleepingHeartRates.isEmpty {
                result[.sleepingHeartRate] = series(.sleepingHeartRate, points: sleepingHeartRatePoints())
            }
            if settled {
                result[.bedtime] = series(.bedtime, points: bedtimePoints())
            }
            if case .released = script.bodyAge {
                result[.bodyAge] = series(.bodyAge, points: bodyAgePoints())
            }
            return result
        }

        /// 第 `index` 夜（共 `count` 夜，最后一夜是昨晚）的夜锚点日。
        func nightDay(_ index: Int, of count: Int) -> LocalDay {
            today.adding(days: index - count)
        }

        var source: SourceDevice? {
            MetricStyleCatalog.style(for: .hrv, nightSource: script.nightSource).source
        }

        /// HRV：值（ms）、7 夜均值（ln，近 7 夜里有值的 ≥ 4 夜才算）、带（ln，平常范围）。
        func hrvPoints() -> [SeriesPoint] {
            let values = script.hrvNights
            let band = log(Self.usualHRV.lowerBound)...log(Self.usualHRV.upperBound)
            return values.indices.map { index -> SeriesPoint in
                let window: [Double] = values[max(0, index - 6)...index].compactMap { $0 }
                let rolling: Double? = values[index] != nil && window.count >= 4
                    ? window.map { log($0) }.reduce(0, +) / Double(window.count) : nil
                return SeriesPoint.logarithmic(
                    day: nightDay(index, of: values.count), value: values[index], rolling7: rolling, band: band, uncertainty: nil,
                    outlier: nil, excludedFromBaseline: false, source: source, deviceEpoch: 0, annotationIDs: []
                )
            }
        }

        func sleepingHeartRatePoints() -> [SeriesPoint] {
            let values = script.sleepingHeartRates
            return values.indices.map { index -> SeriesPoint in
                SeriesPoint(
                    day: nightDay(index, of: values.count), value: values[index], rolling7: nil, lnValue: nil,
                    band: Self.usualSleepingHeartRate, uncertainty: nil, outlier: nil, excludedFromBaseline: false, source: source,
                    deviceEpoch: 0, annotationIDs: []
                )
            }
        }

        /// 入睡钟点（当地分钟数）：昨晚 = 醒来 − 在床时长；更早的夜在习惯入睡上下起伏；昨晚待结算时昨晚没有。
        func bedtimePoints() -> [SeriesPoint] {
            let count = 28
            let lastNight: Double? = wake.map { minuteOfDay($0.addingTimeInterval(-script.inBedHours * Self.hour)) }
            let usual: Double = habitualBedtime.map { minuteOfDay($0) } ?? lastNight ?? 23 * 60
            return (0..<count).map { index -> SeriesPoint in
                let earlier = (usual + 5 * Script.wobble[index % Script.wobble.count]).truncatingRemainder(dividingBy: 1_440)
                let value: Double? = index == count - 1 ? lastNight : (earlier + 1_440).truncatingRemainder(dividingBy: 1_440)
                return SeriesPoint(
                    day: nightDay(index, of: count), value: value, rolling7: nil, lnValue: nil, band: nil, uncertainty: nil, outlier: nil,
                    excludedFromBaseline: false, source: source, deviceEpoch: 0, annotationIDs: []
                )
            }
        }

        func minuteOfDay(_ date: Date) -> Double {
            date.timeIntervalSince(calendar.startOfDay(for: date)) / 60
        }

        /// 身体年龄 12 周（显示整数 Δ，与 `SeriesInputsAssembler` 同一口径）：从 Δ + 2 慢慢落到这周的数，区间随 Δ 平移。
        func bodyAgePoints() -> [SeriesPoint] {
            guard case .released(let displayed, _, let interval) = script.bodyAge else { return [] }
            return (0..<12).map { index -> SeriesPoint in
                let value = Double(displayed + (index < 4 ? 2 : index < 8 ? 1 : 0))
                let lower = value + interval.lowerBound - Double(displayed)
                let upper = value + interval.upperBound - Double(displayed)
                return SeriesPoint(
                    day: WeekIndexDate.monday(ofWeek: weekIndex - 11 + index), value: value, rolling7: nil, lnValue: nil,
                    band: BandCalculator.onParBand, uncertainty: lower...upper, outlier: nil, excludedFromBaseline: false,
                    source: .derived, deviceEpoch: 0, annotationIDs: []
                )
            }
        }

        func series(_ metric: MetricID, points: [SeriesPoint]) -> MetricSeries {
            let valid = points.filter { $0.value != nil }.count
            let days = (points.first?.day ?? today)...(points.last?.day ?? today)
            let summary = SeriesSummary(
                latestWeekMean: nil, previousFourWeekMean: nil, change: nil, verdict: .notEnoughChangeToCall, validDays: valid,
                coverage: points.isEmpty ? 0 : Double(valid) / Double(points.count)
            )
            return MetricSeries(
                metric: metric, style: MetricStyleCatalog.style(for: metric, nightSource: script.nightSource), days: days, points: points,
                annotations: [], summary: summary
            )
        }

        // MARK: 身体年龄

        /// 已解除校准的四道门（都过了）。
        static let passedGate = CalibrationGateInputs(
            vo2MaxSamples: 3, vo2MaxSamplesTotal: 14, scoredNights: 96, sriValidWeeks: 5, walkingSpeedWeeks: 7, daysSinceFirstScored: 120
        )

        /// 各项：心肺适能与睡眠心率让人更年轻、睡眠规律添一点年数、步速 50 岁以下不算（权重 0）、收缩压没有读数（灰项）。
        static func contributions(calibrating: Bool) -> [MetricContribution] {
            [
                MetricContribution(metric: .vo2Max, deviation: -0.9, years: calibrating ? -1.2 : -1.6, weight: 0.3, retention: 1, isGreyed: false),
                MetricContribution(metric: .sleepRHR, deviation: -0.6, years: calibrating ? -0.9 : -1.0, weight: 0.25, retention: 1, isGreyed: false),
                MetricContribution(metric: .sleepRegularity, deviation: 0.2, years: 0.3, weight: 0.2, retention: 1, isGreyed: false),
                MetricContribution(metric: .walkingSpeed, deviation: 0, years: 0, weight: 0, retention: 1, isGreyed: calibrating),
                MetricContribution(metric: .systolicBP, deviation: 0, years: 0, weight: 0.25, retention: 0, isGreyed: true),
            ]
        }

        func estimate(centre: Double, interval: ClosedRange<Double>, displayed: Int?) -> BaselineAgeEstimate {
            BaselineAgeEstimate(
                delta: centre,
                interval: AgeInterval(systematic: interval, statisticalHalfWidth: 0, biasHalfWidth: 0, hypertensionUpperExtension: 0),
                displayedDelta: displayed, isCalibrating: displayed == nil, contributions: Self.contributions(calibrating: displayed == nil),
                weekIndex: weekIndex
            )
        }

        func ageWeekly() -> AgeWeeklyEvent? {
            switch script.bodyAge {
            case .none:
                return nil
            case .released(let displayed, let centre, let interval):
                return AgeWeeklyEvent(
                    ageEngineVersion: AgeEngine.version, weekIndex: weekIndex,
                    estimate: estimate(centre: centre, interval: interval, displayed: displayed), gate: Self.passedGate,
                    bodyShape: BodyShapeState()
                )
            case .calibrating(let centre, let interval, let gate):
                return AgeWeeklyEvent(
                    ageEngineVersion: AgeEngine.version, weekIndex: weekIndex,
                    estimate: estimate(centre: centre, interval: interval, displayed: nil), gate: gate, bodyShape: BodyShapeState()
                )
            }
        }

        /// 报告里的身体年龄（只在已解除校准时有）。
        func bodyAgeSummary() -> BodyAgeSummary? {
            guard case .released(let displayed, _, let interval) = script.bodyAge else { return nil }
            return BodyAgeSummary(
                displayDelta: displayed, interval: interval, presentation: BodyAgePresentation.classify(displayDelta: displayed),
                weekIndex: weekIndex, lowConfidenceItems: []
            )
        }

        // MARK: 记分卡

        /// 48 条标签：预报 35 中、恒报多云 24 中、照抄前一条 28 中；比恒报多云好，与照抄前一条分不开。
        func scorecard() -> ForecastScorecard {
            ForecastScorecard(
                evaluatedAt: WeekIndexDate.mondayStart(ofWeek: weekIndex, calendar: calendar) ?? now, sceneVersion: SceneEngine.version,
                labels: 48, forecast: ForecastHitRate(hits: 35, total: 48), alwaysCloudy: ForecastHitRate(hits: 24, total: 48),
                persistence: ForecastHitRate(hits: 28, total: 48), versusAlwaysCloudy: .better, versusPersistence: .indistinguishable,
                parameters: .initial
            )
        }

        // MARK: 今天的步数

        /// 今天的步数细节：与 `SceneService.todayDetail(at:)` 同一个形状——今晨醒来起（没有时当地零点）对齐当地日的 5 分钟桶、
        /// 近 120 分钟的步速、按步速推到习惯入睡（`SceneInputsBuilder.projectedSteps` 的式子）、时刻表右端。
        func todayDetail() -> SceneTodayDetail {
            let startOfDay = calendar.startOfDay(for: now)
            let since: Date = wake ?? min(startOfDay, now.addingTimeInterval(-Self.hour))
            let rateMinutes = SceneConstants.Scene.Projection.rateWindowMinutes
            let buckets = Self.buckets(
                from: gridStart(for: since), to: now, steps: script.steps, recent: script.stepsLast120, rateMinutes: rateMinutes
            )
            let stepsNow: Double? = buckets.isEmpty ? nil : buckets.compactMap(\.steps).reduce(0, +)
            let windowStart = now.addingTimeInterval(-rateMinutes * 60)
            let recent: [Double] = buckets.filter { $0.start >= windowStart }.compactMap(\.steps)
            let rate: Double? = recent.isEmpty ? nil : recent.reduce(0, +) / rateMinutes
            var projected: Double?
            if let stepsNow, let rate, let habitualBedtime {
                projected = min(Self.stepCap, stepsNow + rate * max(0, habitualBedtime.timeIntervalSince(now) / 60))
            }
            let wakeTime = wake ?? startOfDay.addingTimeInterval(TimeInterval(AppCoreConstants.Scene.fallbackWakeHour) * Self.hour)
            let forecastEnd = habitualBedtime.flatMap { $0 > wakeTime ? $0 : nil }
                ?? wakeTime.addingTimeInterval(SceneConstants.Forecast.steadyWakeHours * Self.hour)
            return SceneTodayDetail(
                at: now, since: since, buckets: buckets, stepsNow: stepsNow, stepRatePerMinute120: rate, projectedSteps: projected,
                stepCap: Self.stepCap, habitualBedtime: habitualBedtime, forecastEnd: forecastEnd
            )
        }

        /// 5 分钟格（对齐 `since` 那个当地日的零点）里不晚于 `since` 的那一格的起点。
        func gridStart(for since: Date) -> Date {
            let midnight = calendar.startOfDay(for: since)
            let slots = (since.timeIntervalSince(midnight) / Self.bucketLength).rounded(.down)
            return midnight.addingTimeInterval(slots * Self.bucketLength)
        }

        /// 从 `start` 到此刻的 5 分钟桶：`recent` 步落在近 `rateMinutes` 分钟里，其余落在更早的桶里，按固定的起伏分（整数步）；
        /// 心率每桶都有。
        static func buckets(from start: Date, to now: Date, steps: Double, recent: Double, rateMinutes: Double) -> [ActivityBucket] {
            let count = Int((now.timeIntervalSince(start) / bucketLength).rounded(.down))
            guard count > 0 else { return [] }
            let starts: [Date] = (0..<count).map { start.addingTimeInterval(Double($0) * bucketLength) }
            let windowStart = now.addingTimeInterval(-rateMinutes * 60)
            let late: [Int] = starts.indices.filter { starts[$0] >= windowStart }
            let early: [Int] = starts.indices.filter { starts[$0] < windowStart }
            let lateTotal = early.isEmpty ? steps : min(recent, steps)
            var allocation = [Double](repeating: 0, count: count)
            allocate(lateTotal, over: late, into: &allocation)
            allocate(steps - lateTotal, over: early, into: &allocation)
            return starts.indices.map { ActivityBucket(start: starts[$0], steps: allocation[$0], heartRate: 72) }
        }

        /// 把 `total` 步按固定的起伏分到 `indices` 上：整数步，余数给最后一格。
        static func allocate(_ total: Double, over indices: [Int], into allocation: inout [Double]) {
            guard let last = indices.last else { return }
            let weights: [Double] = indices.map { 1 + 0.6 * sin(Double($0) * 0.7) }
            let sum = weights.reduce(0, +)
            var given = 0.0
            for (position, index) in indices.enumerated() where index != last {
                let share = (total * weights[position] / sum).rounded(.down)
                allocation[index] = share
                given += share
            }
            allocation[last] = total - given
        }

        // MARK: 回填

        /// 首跑：夜间历史那一步，睡眠与 recovery 拉完、周期拉到 52 天、锻炼 26 天（`BackfillFill` 约 0.5）；其余：一个月前就完成了。
        func backfillProgress() -> BackfillProgress {
            let window = TimeInterval(BackfillPlanner.windowDays) * Self.day
            guard script.backfilling else {
                let end = now.addingTimeInterval(-30 * Self.day)
                var done = BackfillProgress(window: end.addingTimeInterval(-window)..<end, startedAt: end)
                done.phase = .completed
                done.completedAt = end.addingTimeInterval(Self.hour)
                return done
            }
            var progress = BackfillProgress(window: now.addingTimeInterval(-window)..<now, startedAt: now.addingTimeInterval(-2 * Self.hour))
            progress.sleeps.isDone = true
            progress.recoveries.isDone = true
            progress.cycles.pages = 2
            progress.cycles.oldestStart = now.addingTimeInterval(-52 * Self.day)
            var workouts = BackfillResourceProgress()
            workouts.pages = 1
            workouts.oldestStart = now.addingTimeInterval(-26 * Self.day)
            progress.workouts = workouts
            progress.requestsUsed = 9
            return progress
        }
    }
}
#endif
