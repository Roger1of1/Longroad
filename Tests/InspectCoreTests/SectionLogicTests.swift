import AgeEngine
import Foundation
import Ingestion
import ModelEngine
import SceneEngine
import Testing
import VitalsCore
@testable import InspectCore

/// 各节里自己的判定逻辑（不依赖建库）：红色事件合并、预报「雨过多 / 从不出现」、先验偏离标记、直方图排序、秩相关与格式。
@Suite("报告各节的判定逻辑")
struct SectionLogicTests {

    // MARK: - 档案：夜间来源与负荷用法（车道 I）

    @Test("重放的档案：夜间来源取快照的、没有快照看最新周期是否 aw-；负荷用法按 UserProfileBuilder 的规则；WHOOP 档案逐位同前")
    func profileKeepsNightSource() throws {
        let options = InspectOptions(sex: .female, ageYears: 41, includesForecastSweep: false)
        let whoop = try #require(InspectAnalysis.resolveProfile(options: options, snapshotProfile: nil).profile)
        #expect(whoop == UserProfile(sex: .female, ageYears: 41, isRegularlyTrained: false, menstrualCycleLengthDays: nil))

        let inferred = try #require(
            InspectAnalysis.resolveProfile(options: options, snapshotProfile: nil, latestCycleIsAppleNight: true).profile
        )
        #expect(inferred.nightSource == .appleWatch && inferred.appleLoad == EngineParameters.Covariates.appleLoadProduction)

        // 快照是 2.19.0 之前的 Apple 档案（负荷 .off）：夜间来源沿用，负荷用法按当前引擎的生产值。
        let oldApple = UserProfile(sex: .male, ageYears: 30, isRegularlyTrained: true, menstrualCycleLengthDays: nil, nightSource: .appleWatch)
        let fromSnapshot = try #require(
            InspectAnalysis.resolveProfile(options: InspectOptions(includesForecastSweep: false), snapshotProfile: oldApple).profile
        )
        #expect(fromSnapshot == oldApple.with(appleLoad: EngineParameters.Covariates.appleLoadProduction))
        // 快照说 WHOOP 时不看最新周期。
        let whoopSnapshot = UserProfile(sex: .male, ageYears: 30, isRegularlyTrained: false, menstrualCycleLengthDays: nil)
        let kept = try #require(
            InspectAnalysis.resolveProfile(
                options: InspectOptions(includesForecastSweep: false), snapshotProfile: whoopSnapshot, latestCycleIsAppleNight: true
            ).profile
        )
        #expect(kept == whoopSnapshot)
    }

    // MARK: - 引擎重放：红色事件

    private static func day(
        _ index: Int, red: Bool, cusumActive: Bool = true, withheld: Bool = false, degradations: [Degradation] = []
    ) -> EngineReplaySection.Day {
        let row = FeatureRow.missing(
            cycleID: CycleID("c\(index)"), cycleStart: Date(timeIntervalSince1970: Double(index) * 86_400), timezoneOffset: 0
        )
        let output = DailyEngineOutput(
            cycleID: row.cycleID, dayIndex: index,
            activeLayers: ActiveLayers(acuteRules: cusumActive, acuteCUSUM: cusumActive, longTerm: false, behavior: false, swcBand: false),
            labels: [], features: [:], baselineZ: [:], acute: .none, acuteIsYellow: false,
            cusumStatistic: red || withheld ? 5 : 0, cusumIsRed: red, cusumGateWithheld: withheld, band: .unavailable,
            longTermFindings: [], behaviorFindings: [], degradations: degradations
        )
        return EngineReplaySection.Day(index: index, row: row, output: output, tier: nil)
    }

    @Test("相邻红色夜相隔 ≤ 7 天算同一事件的升级，> 7 天才算新事件")
    func redEventsMergeWithinEscalationWindow() {
        let reds: Set = [10, 11, 17, 25, 40]
        let days = (0..<60).map { Self.day($0, red: reds.contains($0)) }
        let summary = EngineReplaySection.summary(days)
        #expect(summary.redNights == 5)
        // 10、11、17 一个事件（17 − 11 = 6）；25 − 17 = 8 另起；40 另起。
        #expect(summary.redEvents == 3)
        #expect(summary.cusumActiveDays == 60)
    }

    @Test("次要通道门挡下的夜单独计数（2.2.0）；两个通道都无 z 的那几夜按降级键另计，报告里写出来")
    func gateWithheldNightsAreCounted() {
        let unassessable = Degradation(key: EngineReplaySection.gateUnassessableKey, reason: "测试")
        let days = [
            Self.day(0, red: false),
            Self.day(1, red: false, withheld: true),
            Self.day(2, red: false, withheld: true, degradations: [unassessable]),
            Self.day(3, red: true),
        ]
        let summary = EngineReplaySection.summary(days)
        #expect(summary.redNights == 1)
        #expect(summary.gateWithheldNights == 2)
        #expect(summary.gateUnassessableNights == 1)
        let text = EngineReplaySection.summaryLines(summary, days: days).joined(separator: "\n")
        #expect(text.contains("门没开"))
        #expect(text.contains("其中 1 夜两个通道都没有 z"))
    }

    @Test("第 3 节「因协变量缺失而被边缘化的夜占比」（阶段 7 Task 14）：只数入了滤波的夜，分子按降级 regressors.marginalized，只列比例")
    func marginalizedNightShareIsReported() {
        let feature = FeatureDailyOutput(
            level: 4, levelInterval: 3.9...4.1, deviationFromLevel: 0.1, standardizedInnovation: 0.5, logPredictiveDensity: -1
        )
        let missing = FeatureDailyOutput(
            level: 4, levelInterval: 3.9...4.1, deviationFromLevel: nil, standardizedInnovation: nil, logPredictiveDensity: nil
        )
        func day(_ index: Int, hrv: FeatureDailyOutput, marginalized: Bool) -> EngineReplaySection.Day {
            let base = Self.day(index, red: false, degradations: marginalized ? [Degradation.regressorsMarginalized] : [])
            let output = DailyEngineOutput(
                cycleID: base.output.cycleID, dayIndex: index, activeLayers: base.output.activeLayers, labels: [],
                features: [.lnRMSSD: hrv, .sleepRHR: feature], baselineZ: [:], acute: .none, acuteIsYellow: false,
                cusumStatistic: 0, cusumIsRed: false, band: .unavailable, longTermFindings: [], behaviorFindings: [],
                degradations: base.output.degradations
            )
            return EngineReplaySection.Day(index: index, row: base.row, output: output, tier: nil)
        }
        let days = [
            day(0, hrv: feature, marginalized: false),
            day(1, hrv: feature, marginalized: true),
            day(2, hrv: missing, marginalized: true),   // 占位行：边缘化了但没有观测，不进分子分母
            day(3, hrv: feature, marginalized: false),
        ]
        let summary = EngineReplaySection.summary(days)
        #expect(summary.hrvUpdates == 3 && summary.hrvMarginalizedUpdates == 1)
        #expect(summary.rhrUpdates == 4 && summary.rhrMarginalizedUpdates == 2)
        let text = EngineReplaySection.summaryLines(summary, days: days).joined(separator: "\n")
        #expect(text.contains("被边缘化后入滤波的夜：ln rMSSD 1 / 3（33.3%），睡眠 RHR 2 / 4（50.0%）"))
        #expect(text.contains("regressors.marginalized"))
    }

    @Test("第 3 节坡度档稳定性（阶段 7 Task 16）：只数 SWC 激活的天；持续档与逐日档各自的翻档（跳过缺档日）、每 30 天、最长 Care 段；逐日表有「持续带」列")
    func tierStabilityLineAndColumn() {
        func day(_ index: Int, band: BandPosition, sustained: BandPosition, swc: Bool = true) -> EngineReplaySection.Day {
            let base = Self.day(index, red: false)
            let row = FeatureRow(
                cycleID: base.row.cycleID, cycleStart: base.row.cycleStart, timezoneOffset: 0, labels: [], lnRMSSD: 4, sleepRHR: 52,
                spo2: nil, skinTemp: nil, isCalibrating: false, isScored: true, totalSleepTime: nil, remTime: nil, slowWaveTime: nil,
                respiratoryRate: nil, sleepOnset: nil, sleepEnd: nil, strain: nil, steps: nil, walkingSpeed: nil, vo2Max: nil,
                standHours: nil
            )
            let output = DailyEngineOutput(
                cycleID: row.cycleID, dayIndex: index,
                activeLayers: ActiveLayers(acuteRules: true, acuteCUSUM: true, longTerm: false, behavior: false, swcBand: swc),
                labels: [], features: [:], baselineZ: [:], acute: .none, acuteIsYellow: false, cusumStatistic: 0, cusumIsRed: false,
                band: band, sustainedBand: sustained, longTermFindings: [], behaviorFindings: [], degradations: []
            )
            return EngineReplaySection.Day(
                index: index, row: row, output: output, tier: StatusItem.tier(output: output, isScored: true)
            )
        }
        // 逐日：带内、带下、带内、带下、带下、（缺）、带上；持续：带内 ×2、带下 ×3、（缺）、带内。第 0 行 SWC 未激活、不数。
        let days = [
            day(0, band: .below, sustained: .below, swc: false),
            day(1, band: .within, sustained: .within), day(2, band: .below, sustained: .within), day(3, band: .within, sustained: .within),
            day(4, band: .below, sustained: .below), day(5, band: .below, sustained: .below), day(6, band: .unavailable, sustained: .unavailable),
            day(7, band: .above, sustained: .within),
        ]
        #expect(days[2].tier == .steady && days[2].rawTier == .care)
        let line = EngineReplaySection.stabilityLine(days)
        #expect(line.contains("SWC 带层激活 7 天"))
        #expect(line.contains("持续档翻档 2 次"))
        #expect(line.contains("逐日档（无滞回）4 次"))
        #expect(line.contains("最长 Care 段 2 天"))
        #expect(EngineReplaySection.stabilityLine([day(0, band: .below, sustained: .below, swc: false)]).contains("还没激活"))
        let table = EngineReplaySection.dayTable(days, settlements: []).render()
        #expect(table.contains("| SWC | 持续带 | 7 日均值 |"))
        #expect(table.contains("| 带下 | 带内 |"))
    }

    @Test("数据覆盖：窗长 > 18 h 的旧口径多日窗单独点出条数；没有就不写")
    func multiDayDailiesAreFlagged() {
        #expect(CoverageSection.multiDayNote(0).isEmpty)
        #expect(CoverageSection.multiDayNote(3).contains("旧口径多日窗 3 条"))
        #expect(CoverageSection.multiDayNote(3).contains("> 18 h"))
    }

    @Test("年化红色超过目标两倍才提示")
    func redRateVerdictThreshold() {
        let target = 365.25 / EngineParameters.CUSUM.targetARL0Days
        #expect(EngineReplaySection.redRateVerdict(perYear: 2 * target, target: target).isEmpty)
        #expect(!EngineReplaySection.redRateVerdict(perYear: 2 * target + 0.1, target: target).isEmpty)
    }

    // MARK: - 精神预报

    private static func forecastDay(wake: String, inBedHours: Double) -> ForecastCalibration.DayInput {
        // 东八区 2026-09-10 的钟点。
        let base = Date(timeIntervalSince1970: 1_788_998_400 - 8 * 3_600)   // 2026-09-10 00:00 +08:00
        func time(_ clock: String, dayOffset: Int) -> Date {
            let parts = clock.split(separator: ":").compactMap { Double($0) }
            return base.addingTimeInterval(Double(dayOffset) * 86_400 + parts[0] * 3_600 + parts[1] * 60)
        }
        let wakeTime = time(wake, dayOffset: 0)
        let bedTime = wakeTime.addingTimeInterval(-inBedHours * 3_600)
        let inputs = ForecastInputs(
            episodes: [SleepEpisode(start: bedTime, end: wakeTime)], wakeTime: wakeTime,
            habitualWakeSecondsOfDay: 7 * 3_600, lastWorkoutEnd: nil, timezoneOffset: 8 * 3_600, usesSteadyStateStart: false
        )
        let row = FeatureRow.missing(cycleID: CycleID("f"), cycleStart: bedTime, timezoneOffset: 8 * 3_600)
        return ForecastCalibration.DayInput(
            row: row, inputs: inputs, until: wakeTime.addingTimeInterval(16 * 3_600), inBed: inBedHours * 3_600
        )
    }

    @Test("规格 10.3 算例：睡 8 h（07:00 起）白天不入雨、晚上 20:00 前后入雨；睡 5 h 白天入雨")
    func specExampleDays() throws {
        let rested = ForecastCalibration.outcome(Self.forecastDay(wake: "07:00", inBedHours: 8), parameters: .initial)
        #expect(!rested.rainsInDaytime)
        #expect(!rested.rainsAtWake)
        let firstRain = try #require(rested.firstRain)
        let clock = InspectFormat.clock(firstRain, offset: 8 * 3_600)
        #expect(clock >= "19:30" && clock <= "20:30")

        let deprived = ForecastCalibration.outcome(Self.forecastDay(wake: "07:00", inBedHours: 5), parameters: .initial)
        #expect(deprived.rainsInDaytime)
        #expect(deprived.daytimeRainMinutes > rested.daytimeRainMinutes)
    }

    @Test("「雨过多 / 雨偏少 / 从不出现」的阈值与天数门槛")
    func forecastFlags() {
        func metrics(
            days: Int = 30, rested: Int = 20, deprived: Int = 5,
            restedDaytime: Double? = 0, restedWake: Double? = 0, deprivedDaytime: Double? = 0.6, any: Double? = 1
        ) -> ForecastCalibration.Metrics {
            ForecastCalibration.Metrics(
                days: days, restedDays: rested, deprivedDays: deprived,
                restedDaytimeRainRate: restedDaytime, restedWakeRainRate: restedWake,
                deprivedDaytimeRainRate: deprivedDaytime, daytimeRainRate: nil, anyRainRate: any
            )
        }
        #expect(metrics().flags.isEmpty)
        #expect(metrics(restedDaytime: 0.25).flags.isEmpty)
        #expect(metrics(restedDaytime: 0.26).tooMuchRain)
        #expect(metrics(restedWake: 0.06).tooMuchRain)
        #expect(metrics(any: 0).neverRains)
        #expect(metrics(deprivedDaytime: 0).neverRains)
        #expect(!metrics(deprived: 2, deprivedDaytime: 0).neverRains)
        #expect(metrics(deprivedDaytime: 0.49).tooLittleRain)
        #expect(metrics(deprivedDaytime: 0.5).flags.isEmpty)
        #expect(metrics(days: 6, any: 0).flags == ["天数不足（6 < 7）"])
    }

    @Test("扫描网格按下标生成、两位小数，含两端")
    func sweepGrid() {
        #expect(ForecastCalibration.grid(0.25...0.45, step: 0.02).count == 11)
        #expect(ForecastCalibration.grid(0.25...0.45, step: 0.02).last == 0.45)
        #expect(ForecastCalibration.grid(0.04...0.16, step: 0.02) == [0.04, 0.06, 0.08, 0.1, 0.12, 0.14, 0.16])
        let parameters = ForecastCalibration.sweepParameters
        #expect(parameters.map(\.name) == ["θ", "h（滞回）", "A₁₂", "W₀", "τ_r（小时）", "τ_d（小时）", "τ_W（小时）", "κ（慢性睡眠债）"])
        for parameter in parameters {
            #expect(parameter.values.contains { abs($0 - parameter.current) < 1e-9 }, "\(parameter.name) 的扫描值要含当前值")
        }
    }

    // MARK: - 特征分布

    @Test("均值偏离先验 > 2 SD 才标记；噪声比在 [0.5, 2] 之外才标记")
    func featureFlags() throws {
        let summary = try #require(InspectStatistics.summary([95, 96, 94, 95]))
        let deviant = FeatureDistributionSection.Row(
            key: .sleepRHR, summary: summary, prior: (center: 60, sd: 15), noiseSD: 2, differenceNoiseSD: 4.5, outsideFraction: 1
        )
        #expect(deviant.isDeviant)
        #expect(deviant.isNoiseOff)
        let normal = FeatureDistributionSection.Row(
            key: .sleepRHR, summary: summary, prior: (center: 66, sd: 15), noiseSD: 2, differenceNoiseSD: 3.9, outsideFraction: 0
        )
        #expect(!normal.isDeviant)
        #expect(!normal.isNoiseOff)
    }

    @Test("入睡的距正午小时换成钟点")
    func onsetClock() {
        #expect(FeatureDistributionSection.onsetClock(11.5) == "23:30")
        #expect(FeatureDistributionSection.onsetClock(12.5) == "00:30")
        #expect(FeatureDistributionSection.onsetClock(15) == "03:00")
    }

    // MARK: - 直方图、统计、格式

    @Test("直方图按次数降序、同次数按 key 升序")
    func histogramOrder() {
        let histogram = DegradationSection.histogram(["b", "a", "c", "b", "a", "d", "b"])
        #expect(histogram.map(\.key) == ["b", "a", "c", "d"])
        #expect(histogram.map(\.count) == [3, 2, 1, 1])
    }

    @Test("Spearman：并列取平均秩；单调关系为 1；配对不足为 nil")
    func spearman() throws {
        #expect(InspectStatistics.ranks([10, 20, 20, 30]) == [1, 2.5, 2.5, 4])
        let monotone = (0..<20).map { (Double($0), exp(Double($0) / 5)) }
        #expect(try #require(InspectStatistics.spearman(monotone)) == 1)
        #expect(InspectStatistics.spearman(Array(monotone.prefix(10))) == nil)
    }

    // MARK: - 年龄：周更时刻之前已有的数据

    @Test("年龄周更只看周更时刻之前已经过完的白天聚合（手机上某个白天的聚合要到次日清晨结算才入库）")
    func ageWeeksDoNotSeeUnfinishedDaytime() throws {
        let history = SyntheticWhoop.documented(days: 10)
        let dataset = InspectDataset(
            cycles: history.cycles, sleeps: history.sleeps,
            recoveries: Dictionary(uniqueKeysWithValues: history.recoveries.map { ($0.cycleID, $0) }),
            appleDailies: history.appleDailies, settlements: [], degradedEvents: [], undecodableDegradedEvents: 0,
            eventCount: 0, rawCounts: [:], storedSnapshot: nil, source: .inMemory
        )
        let analysis = InspectAnalysis(
            dataset: dataset,
            options: InspectOptions(sex: .male, ageYears: 35, seed: 1, calibrationSimulations: 100, includesForecastSweep: false)
        )
        let first = try #require(AgeSection.weeks(analysis).first)
        // 第一次周更在第 0 夜起床后 1 小时：第 0 个周期的白天刚开始，它的聚合（带步速）此刻不可能在库里。
        let firstDaily = try #require(history.appleDailies.first)
        #expect(first.settledAt < firstDaily.windowEnd)
        #expect(first.gate.walkingSpeedWeeks == 0)
    }

    @Test("数据覆盖：日聚合补充字段（阶段 7 Task 4）只数有值的天数，零步心率另记「零步桶读到」的天数，不列数值")
    func supplementaryFieldCounts() {
        func daily(_ index: Int, zeroStep: Double?, buckets: Int?, walking: Double?, recovery: Double?, pushes: Double?) -> AppleDailyRecord {
            AppleDailyRecord(
                cycleID: CycleID("\(index)"), windowStart: Date(timeIntervalSince1970: Double(index) * 86_400),
                windowEnd: Date(timeIntervalSince1970: Double(index) * 86_400 + 57_600), steps: 8_000, walkingSpeed: nil,
                vo2Max: nil, standHours: nil, heartSampleCount: 150, fetchedAt: Date(timeIntervalSince1970: 0),
                zeroStepHeartRate: zeroStep, zeroStepBucketCount: buckets, walkingHeartRateAverage: walking,
                heartRateRecovery: recovery, pushCount: pushes
            )
        }
        let dailies = [
            daily(1, zeroStep: 61.25, buckets: 40, walking: 103.5, recovery: nil, pushes: nil),
            daily(2, zeroStep: nil, buckets: 12, walking: 99.75, recovery: 27.5, pushes: nil),
            daily(3, zeroStep: nil, buckets: nil, walking: nil, recovery: nil, pushes: nil),
        ]
        let note = CoverageSection.supplementNote(dailies)
        #expect(note == "补充字段（只落库）：零步心率 1（零步桶读到 2）、步行心率 2、心率恢复 1、推动 0")
        for value in ["61.25", "103.5", "99.75", "27.5"] { #expect(!note.contains(value)) }
    }

    // MARK: - 第 11 节：跨源偏移（阶段 7 Task 5）

    /// 连续 `count` 天：WHOOP 恒 50，Apple 第 `jump` 天之前 60、起 88（D = 10 → 38）。
    private static func crossSourceDays(count: Int, jump: Int) -> [Ingestion.CrossSourceRHRDay] {
        (0..<count).map { day in
            let date = Date(timeIntervalSince1970: 1_788_220_800 + Double(day) * 86_400)   // 第 0 天 = 2026-09-01
            return CrossSourceRHRDay(date: InspectFormat.date(date, offset: 0), apple: day < jump ? 60 : 88, whoop: 50)
        }
    }

    @Test("第 11 节：学到的偏移、带宽、学习期是否结束、shifted 天数占比（与生产 CrossSourceRHRCheck 同一纯函数）")
    func crossSourceSectionListsOffsetAndShare() {
        // 偏移 10（第 55 天学完，带 [5, 15]）；第 100 天起 Apple 88：第 118–145 天 shifted（28 天），第 146 天起重学。
        let summary = CrossSourceSection.summary(days: Self.crossSourceDays(count: 150, jump: 100), restarts: [])
        #expect(summary.days == 150 && summary.differenceDays == 137)
        #expect(summary.firstLearnedDate == "2026-10-26")
        #expect(summary.shiftedDays == 28 && summary.shiftedSegments == 1 && summary.relearnings == 1)
        #expect(summary.latest?.state == .relearning(since: "2027-01-25"))
        let text = CrossSourceSection.lines(summary).joined(separator: "\n")
        #expect(text.contains("已结束（第一次学完于 2026-10-26）"))
        #expect(text.contains("重学中（自 2027-01-25，不抑制）"))
        #expect(text.contains("shifted（抑制 RHR 推送）的天：19%（1 段）；重学 1 次"))

        // 还在一致期：列出偏移与带（半宽取下限 5）。
        let consistent = CrossSourceSection.lines(
            CrossSourceSection.summary(days: Self.crossSourceDays(count: 90, jump: 200), restarts: [])
        ).joined(separator: "\n")
        #expect(consistent.contains("当前状态：一致"))
        #expect(consistent.contains("10.0 bpm；带 [5.0, 15.0]，半宽 5.0（取下限 5）；异常偏移（[-5, 25] 之外）：否"))

        // 不到 56 天：学习期未结束，不给偏移。
        let learning = CrossSourceSection.lines(
            CrossSourceSection.summary(days: Self.crossSourceDays(count: 40, jump: 200), restarts: [])
        ).joined(separator: "\n")
        #expect(learning.contains("学习期：未结束") && learning.contains("学习中（学习窗里 27 个 D_d）") && !learning.contains("bpm；带"))
        #expect(CrossSourceSection.lines(CrossSourceSection.summary(days: [], restarts: [])).contains("没有行。"))
    }

    @Test("时刻按记录自带偏移格式化，不随本机时区")
    func formatting() {
        let date = Date(timeIntervalSince1970: 1_788_220_800)   // 2026-09-01 00:00 UTC
        #expect(InspectFormat.timestamp(date, offset: 8 * 3_600) == "2026-09-01 08:00 +08:00")
        #expect(InspectFormat.timestamp(date, offset: -5.5 * 3_600) == "2026-08-31 18:30 -05:30")
        #expect(InspectFormat.dateWithWeekday(date, offset: 8 * 3_600) == "2026-09-01 周二")
        #expect(InspectFormat.duration(-(90 * 60)) == "-1:30")
        #expect(InspectFormat.number(1234.5, 1) == "1234.5")
    }
}
