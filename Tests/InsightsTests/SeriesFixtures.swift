import Foundation
import ModelEngine
import VitalsCore
@testable import Insights

/// 图表序列的样本输入（Task 23）：第 i 天的夜 = 夜锚点日为 `start + i` 的周期（UTC，当地 23:00 入睡、次日 07:00 起床）。
enum SeriesFixtures {

    static let start = LocalDay(year: 2026, month: 1, day: 1)

    static func day(_ index: Int) -> LocalDay { start.adding(days: index) }

    /// 第 i 天当地 `hour` 点（UTC）。
    static func date(_ index: Int, hour: Double) -> Date {
        Date(timeIntervalSince1970: TimeInterval(day(index).dayNumber) * 86_400 + hour * 3_600)
    }

    /// 一夜的原料。
    struct NightSpec {
        var hrv: Double? = 60
        /// 只有 SDNN 的 Apple Watch 的 SDNN（ms，车道 I T38 第二部分）；缺省 nil（WHOOP）。
        var sdnn: Double?
        var rhr: Double? = 52
        var rr: Double? = 14.5
        var skin: Double? = 33.5
        var spo2: Double? = 96
        var tstHours: Double? = 7
        var needHours: Double? = 7.5
        var bedtimeHour: Double = 23
        var labels: Set<ContextLabel> = []
        var scored = true
        var calibrating = false
        var hardwareChanged = false
        var hasOutput = true
        var swcActive = true
        var innovation: [FeatureKey: Double] = [:]
        var baselineZ: [AcuteChannel: Double] = [:]
        var levelInterval: [FeatureKey: ClosedRange<Double>] = [:]
        var acute: AcuteVerdict = .none
        /// 引擎当夜的 7 日 HRV 均值（准备度的「7 日 HRV」读它）；缺省 nil。
        var rolling7: Double?
    }

    static func night(_ index: Int, _ spec: NightSpec = NightSpec()) -> SeriesInputs.Night {
        let onset = date(index, hour: spec.bedtimeHour)
        let cycle = CycleRecord(
            cycleID: CycleID("c\(index)"), start: onset, end: onset.addingTimeInterval(86_400), timezoneOffset: 0, strain: 10,
            scoreState: .scored, updatedAt: onset
        )
        let sleep = SleepRecord(
            sleepID: SleepID("s\(index)"), start: onset, end: onset.addingTimeInterval(8 * 3_600), timezoneOffset: 0, isNap: false,
            scoreState: .scored, totalSleepTime: spec.tstHours.map { $0 * 3_600 }, remTime: 5_400, slowWaveTime: 5_400, awakeTime: 1_800,
            respiratoryRate: spec.rr, sleepNeeded: spec.needHours.map { $0 * 3_600 }, updatedAt: onset
        )
        let recovery = RecoveryRecord(
            cycleID: cycle.cycleID, sleepID: sleep.sleepID, scoreState: spec.scored ? .scored : .pendingScore,
            userCalibrating: spec.calibrating, restingHeartRate: spec.rhr, hrvRMSSD: spec.hrv, spo2Percentage: spec.spo2,
            skinTempCelsius: spec.skin, updatedAt: onset, hrvSDNN: spec.sdnn
        )
        let row = FeatureRow(cycle: cycle, mainSleep: sleep, recovery: recovery, labels: spec.labels)
            .withHardwareChanged(spec.hardwareChanged)
        var features: [FeatureKey: FeatureDailyOutput] = [:]
        for key in Set(spec.innovation.keys).union(spec.levelInterval.keys) {
            let interval = spec.levelInterval[key] ?? 0...0
            features[key] = FeatureDailyOutput(
                level: (interval.lowerBound + interval.upperBound) / 2, levelInterval: interval, deviationFromLevel: 0,
                standardizedInnovation: spec.innovation[key], logPredictiveDensity: nil
            )
        }
        let output = DailyEngineOutput(
            cycleID: cycle.cycleID, dayIndex: index,
            activeLayers: ActiveLayers(acuteRules: true, acuteCUSUM: true, longTerm: false, behavior: false, swcBand: spec.swcActive),
            labels: spec.labels, features: features, baselineZ: spec.baselineZ, acute: spec.acute, acuteIsYellow: false,
            cusumStatistic: 0, cusumIsRed: false, band: .within, swcRolling7Mean: spec.rolling7, longTermFindings: [], behaviorFindings: [],
            degradations: []
        )
        return SeriesInputs.Night(
            day: day(index), row: row, output: spec.hasOutput ? output : nil, sleepNeedHours: spec.needHours,
            bedtimeMinute: (spec.bedtimeHour.truncatingRemainder(dividingBy: 24)) * 60
        )
    }

    /// `count` 夜，第 i 夜按 `configure(i, &spec)`。
    static func nights(_ count: Int, _ configure: (Int, inout NightSpec) -> Void = { _, _ in }) -> [SeriesInputs.Night] {
        (0..<count).map { index in
            var spec = NightSpec()
            configure(index, &spec)
            return night(index, spec)
        }
    }

    static func inputs(
        nights: [SeriesInputs.Night] = [], appleDays: [SeriesInputs.AppleDay] = [], vo2: [SeriesInputs.Sample] = [],
        recovery: [SeriesInputs.Sample] = [], sri: [SeriesInputs.Weekly] = [], bodyAge: [SeriesInputs.Weekly] = [],
        bodyAgeFormulaStart: LocalDay? = nil,
        whoopChanges: [LocalDay] = [], appleChanges: [LocalDay] = [], holidays: Set<LocalDay> = [], revisions: Set<LocalDay> = [],
        userTagged: [ClosedRange<LocalDay>] = [], appleData: Bool = true, nightSource: NightSource = .whoop
    ) -> SeriesInputs {
        SeriesInputs(
            nights: nights, appleDays: appleDays, vo2Samples: vo2, heartRateRecoverySamples: recovery, sleepRegularity: sri,
            bodyAge: bodyAge, bodyAgeFormulaStart: bodyAgeFormulaStart, vo2SampleSD: 1.2, whoopDeviceChanges: whoopChanges, appleDeviceChanges: appleChanges, holidays: holidays,
            revisionDays: revisions, userTagged: userTagged, appleDataAvailable: appleData, nightSource: nightSource
        )
    }

    /// 第 i 天的 Apple 白天。
    static func appleDay(
        _ index: Int, steps: Double? = 8_000, equivalents: Double? = 9_000, speed: Double? = 1.3, walkingHR: Double? = 100,
        zeroStep: Double? = 62, hot: Bool = false
    ) -> SeriesInputs.AppleDay {
        SeriesInputs.AppleDay(
            day: day(index), steps: steps, activityEquivalents: equivalents, walkingSpeed: speed, walkingHeartRate: walkingHR,
            zeroStepHeartRate: zeroStep, isHot: hot
        )
    }

    /// 整个窗。
    static func range(_ first: Int, _ last: Int) -> ClosedRange<LocalDay> { day(first)...day(last) }
}
