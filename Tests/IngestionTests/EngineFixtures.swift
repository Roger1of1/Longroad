import Foundation
import ModelEngine
import VitalsCore

/// 浮点近似比较，容差显式写出（阶段 3 计划 Global Constraints「浮点断言」）。
func isApproximatelyEqual(_ a: Double, _ b: Double, tolerance: Double) -> Bool {
    abs(a - b) <= tolerance
}

/// IngestionTests 里各组测试共用的 WHOOP 形状夹具（规格 4.3 / R-1-1 的周期模型）。
///
/// 第 d 天的周期 = 第 d 天 23:00 UTC 入睡开启，第 d+1 天 23:00 结束（= 下一周期开始）；
/// 主睡眠 23:00 → 次日 07:00；recovery 由这一觉算出，`sleepID == "s\(d+1)"`；
/// 白天窗 = [次日 07:00, 次日 23:00)。
/// 纪元 2026-09-01T00:00:00Z（星期二）= 1_788_220_800；第 d 天 = 2026-09-(1+d)。
enum EngineFixtures {
    static let epoch: TimeInterval = 1_788_220_800
    static let daySeconds: TimeInterval = 86_400

    /// 第 `day` 天 `hour` 点（UTC）。`hour` 可以 ≥ 24 表示跨到次日。
    static func date(day: Int, hour: Double = 0) -> Date {
        Date(timeIntervalSince1970: epoch + Double(day) * daySeconds + hour * 3600)
    }

    /// 第 d 天的周期，cycleID = "\(d + 1)"。默认已闭合、已打分。
    static func cycle(
        day: Int, offset: TimeInterval = 0, strain: Double? = 12,
        isOpen: Bool = false, updatedAt: TimeInterval = 0, onsetHour: Double = 23
    ) -> CycleRecord {
        CycleRecord(
            cycleID: CycleID("\(day + 1)"),
            start: date(day: day, hour: onsetHour),
            end: isOpen ? nil : date(day: day + 1, hour: 23),
            timezoneOffset: offset, strain: isOpen ? nil : strain,
            scoreState: isOpen ? .pendingScore : .scored,
            updatedAt: Date(timeIntervalSince1970: updatedAt)
        )
    }

    /// 第 d 天的主睡眠，sleepID 默认 "s\(d + 1)"。`onsetHour` 相对第 d 天 00:00 UTC。
    static func sleep(
        day: Int, onsetHour: Double = 23, durationHours: Double = 8, isNap: Bool = false,
        scoreState: ScoreState = .scored, slowWave: TimeInterval = 5_400,
        updatedAt: TimeInterval = 0, id: String? = nil
    ) -> SleepRecord {
        let start = date(day: day, hour: onsetHour)
        return SleepRecord(
            sleepID: SleepID(id ?? "s\(day + 1)"), start: start,
            end: start.addingTimeInterval(durationHours * 3600), timezoneOffset: 0,
            isNap: isNap, scoreState: scoreState,
            totalSleepTime: durationHours * 3600 * 0.9, remTime: 6_600, slowWaveTime: slowWave,
            awakeTime: 1_800, respiratoryRate: 14.2, sleepNeeded: 28_800,
            updatedAt: Date(timeIntervalSince1970: updatedAt)
        )
    }

    /// 第 d 天清晨的 recovery，挂在周期 "\(d + 1)" 与睡眠 "s\(d + 1)" 上。
    static func recovery(
        day: Int, rhr: Double = 52, hrv: Double = 61, calibrating: Bool = false,
        scoreState: ScoreState = .scored, updatedAt: TimeInterval = 0, sleepID: String? = nil
    ) -> RecoveryRecord {
        RecoveryRecord(
            cycleID: CycleID("\(day + 1)"), sleepID: SleepID(sleepID ?? "s\(day + 1)"),
            scoreState: scoreState, userCalibrating: calibrating,
            restingHeartRate: rhr, hrvRMSSD: hrv, spo2Percentage: 96, skinTempCelsius: 33.2,
            updatedAt: Date(timeIntervalSince1970: updatedAt)
        )
    }

    /// 第 d 天周期的 Apple 白天聚合：[次日 07:00, 次日 23:00)。
    static func appleDaily(day: Int, steps: Double = 8_000, heartBuckets: Int? = 130) -> AppleDailyRecord {
        AppleDailyRecord(
            cycleID: CycleID("\(day + 1)"),
            windowStart: date(day: day + 1, hour: 7), windowEnd: date(day: day + 1, hour: 23),
            steps: steps, walkingSpeed: 1.3, vo2Max: nil, standHours: 11,
            heartSampleCount: heartBuckets, fetchedAt: date(day: day + 1, hour: 23)
        )
    }

    /// 最小合法的 `DailyEngineOutput`（假引擎与假编排器引擎共用）。
    static func output(
        cycleID: CycleID, dayIndex: Int, labels: Set<ContextLabel> = [],
        longTermFindings: [LongTermFinding] = [], behaviorFindings: [BehaviorFinding] = [],
        degradations: [Degradation] = []
    ) -> DailyEngineOutput {
        DailyEngineOutput(
            cycleID: cycleID, dayIndex: dayIndex,
            activeLayers: ActiveLayers(acuteRules: false, acuteCUSUM: false, longTerm: false, behavior: false, swcBand: false),
            labels: labels, features: [:], baselineZ: [:],
            acute: .none, acuteIsYellow: false, cusumStatistic: 0, cusumIsRed: false,
            band: .unavailable, longTermFindings: longTermFindings, behaviorFindings: behaviorFindings,
            degradations: degradations
        )
    }

    struct DaySet {
        var cycles: [CycleRecord]
        var sleeps: [SleepRecord]
        var recoveries: [CycleID: RecoveryRecord]

        mutating func append(_ other: DaySet) {
            cycles += other.cycles
            sleeps += other.sleeps
            recoveries.merge(other.recoveries) { _, newer in newer }
        }
    }

    /// 从 `firstDay` 起连续 `count` 天的完整三件套。`offset`、`strain`、`onsetHour` 按天给值；
    /// `onsetHour` 同时作用于周期开始与主睡眠入睡（两者在 WHOOP 模型下是同一时刻）。
    static func consecutiveDays(
        _ count: Int, from firstDay: Int = 0,
        offset: (Int) -> TimeInterval = { _ in 0 },
        strain: (Int) -> Double? = { _ in 12 },
        onsetHour: (Int) -> Double = { _ in 23 }
    ) -> DaySet {
        var set = DaySet(cycles: [], sleeps: [], recoveries: [:])
        for day in firstDay..<(firstDay + count) {
            set.cycles.append(cycle(day: day, offset: offset(day), strain: strain(day), onsetHour: onsetHour(day)))
            set.sleeps.append(sleep(day: day, onsetHour: onsetHour(day)))
            set.recoveries[CycleID("\(day + 1)")] = recovery(day: day)
        }
        return set
    }
}
