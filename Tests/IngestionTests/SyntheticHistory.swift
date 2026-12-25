import Foundation
import ModelEngine
import VitalsCore
@testable import Ingestion

/// 固定种子的「像真人」的 WHOOP + Apple 历史（检查点续跑的性质测试与临时基准共用）。
///
/// 与 `EngineFixtures` 同一个周期模型（规格 4.3 / R-1-1：周期 = 主睡眠入睡 → 下次入睡，recovery 属周期首），但每天的
/// 入睡时刻、睡长、RHR、HRV、劳损、步数都随机，偶有未打分的夜、整夜缺失（库里缺这个周期 → 引擎行插占位）与时区跳变，
/// 让急性层、校准、长期层、行为层与标签序列器都真的有东西可算。
///
/// 第 d 天的周期号 "\(d + 1)"，入睡 = 第 d 天 `onsetHour` 点（22.5…24.5，可能跨午夜）；周期结束 = 下一个**存在的**
/// 天的入睡时刻（中间缺的天在库里没有周期）。
struct SyntheticDay: Sendable {
    let day: Int
    let cycleID: CycleID
    let onset: Date
    let offset: TimeInterval
    let durationHours: Double
    let rhr: Double
    let hrv: Double
    let strain: Double
    let steps: Double
    let isScored: Bool

    var sleepID: SleepID { SleepID("s\(day + 1)") }

    func sleep(updatedAt: TimeInterval = 0, durationHours: Double? = nil, onsetShift: TimeInterval = 0) -> SleepRecord {
        let hours = durationHours ?? self.durationHours
        let start = onset.addingTimeInterval(onsetShift)
        return SleepRecord(
            sleepID: sleepID, start: start, end: start.addingTimeInterval(hours * 3600), timezoneOffset: offset,
            isNap: false, scoreState: isScored ? .scored : .pendingScore,
            totalSleepTime: hours * 3600 * 0.9, remTime: hours * 3600 * 0.22, slowWaveTime: hours * 3600 * 0.18,
            awakeTime: 1_800, respiratoryRate: 14 + (rhr - 52) * 0.05, sleepNeeded: 28_800,
            updatedAt: Date(timeIntervalSince1970: updatedAt)
        )
    }

    func recovery(updatedAt: TimeInterval = 0, scored: Bool? = nil, hrvScale: Double = 1) -> RecoveryRecord {
        let isScored = scored ?? self.isScored
        return RecoveryRecord(
            cycleID: cycleID, sleepID: sleepID, scoreState: isScored ? .scored : .pendingScore, userCalibrating: false,
            restingHeartRate: isScored ? rhr : nil, hrvRMSSD: isScored ? hrv * hrvScale : nil,
            spo2Percentage: isScored ? 96 : nil, skinTempCelsius: isScored ? 33.2 + (rhr - 52) * 0.02 : nil,
            updatedAt: Date(timeIntervalSince1970: updatedAt)
        )
    }

    /// 进行中：没有 end、没有劳损（WHOOP 的开放周期）。
    func openCycle(updatedAt: TimeInterval = 0) -> CycleRecord {
        CycleRecord(
            cycleID: cycleID, start: onset, end: nil, timezoneOffset: offset,
            strain: nil, scoreState: .pendingScore, updatedAt: Date(timeIntervalSince1970: updatedAt)
        )
    }

    /// 已闭合：end = 下一个存在的周期的开始，带最终劳损。
    func closedCycle(end: Date, updatedAt: TimeInterval = 0, strainDelta: Double = 0) -> CycleRecord {
        CycleRecord(
            cycleID: cycleID, start: onset, end: end, timezoneOffset: offset,
            strain: strain + strainDelta, scoreState: .scored, updatedAt: Date(timeIntervalSince1970: updatedAt)
        )
    }

    /// 本周期白天窗 [主睡眠 end, cycle.end) 的 Apple 日聚合。
    func appleDaily(end: Date, fetchedAt: Date) -> AppleDailyRecord {
        AppleDailyRecord(
            cycleID: cycleID, windowStart: onset.addingTimeInterval(durationHours * 3600), windowEnd: end,
            steps: steps, walkingSpeed: 1.25 + (steps - 9_000) / 40_000, vo2Max: nil, standHours: 10,
            heartSampleCount: 150, fetchedAt: fetchedAt
        )
    }
}

enum SyntheticHistory {
    static let epoch: TimeInterval = 1_788_220_800

    /// 连续 `count` 天（下标 0…count−1）里**存在**的那些天，按天序。缺失的天（约 2%）不在结果里。
    static func days(_ count: Int, seed: UInt64) -> [SyntheticDay] {
        var generator = SeededGenerator(seed: seed)
        var result: [SyntheticDay] = []
        var offset: TimeInterval = 0
        // 慢变的个人基线：让长期层与行为层的检验有真实的趋势可测。
        var rhrLevel = 52.0
        var lnHRVLevel = log(60.0)
        for day in 0..<count {
            let missing = Double.random(in: 0..<1, using: &generator) < 0.02 && day > 0 && day < count - 3
            // 约每 90 天一次三小时的时区跳变（TRAVEL 标签），一周后跳回。
            if day % 90 == 45 { offset = 3 * 3600 }
            if day % 90 == 52 { offset = 0 }
            rhrLevel += Double.random(in: -0.15...0.15, using: &generator)
            lnHRVLevel += Double.random(in: -0.01...0.01, using: &generator)
            let onsetHour = Double.random(in: 22.5...24.5, using: &generator)
            let noise = Double.random(in: -1...1, using: &generator)
            let sick = day % 61 == 30 || day % 61 == 31
            let rhr = rhrLevel + noise * 2.5 + (sick ? 7 : 0)
            let hrv = exp(lnHRVLevel + noise * 0.12 - (sick ? 0.35 : 0))
            let record = SyntheticDay(
                day: day, cycleID: CycleID("\(day + 1)"),
                onset: Date(timeIntervalSince1970: epoch + Double(day) * 86_400 + onsetHour * 3600 - offset),
                offset: offset,
                durationHours: Double.random(in: 6.2...8.6, using: &generator),
                rhr: rhr, hrv: hrv,
                strain: Double.random(in: 5...19, using: &generator),
                steps: Double.random(in: 3_500...15_000, using: &generator),
                isScored: Double.random(in: 0..<1, using: &generator) >= 0.05
            )
            if !missing { result.append(record) }
        }
        return result
    }

    /// 生产顺序建行：无标签行 → 序列器打标签 → 贴上去（与 `EngineService.run` 前半段相同）。
    static func rows(_ days: [SyntheticDay]) -> [FeatureRow] {
        var cycles: [CycleRecord] = []
        var sleeps: [SleepRecord] = []
        var recoveries: [CycleID: RecoveryRecord] = [:]
        var dailies: [CycleID: AppleDailyRecord] = [:]
        let fetchedAt = Date(timeIntervalSince1970: 1_890_000_000)
        for (index, day) in days.enumerated() {
            let end = index + 1 < days.count ? days[index + 1].onset : day.onset.addingTimeInterval(86_400)
            cycles.append(day.closedCycle(end: end))
            sleeps.append(day.sleep())
            recoveries[day.cycleID] = day.recovery()
            dailies[day.cycleID] = day.appleDaily(end: end, fetchedAt: fetchedAt)
        }
        let unlabeled = FeatureRowBuilder.rows(
            cycles: cycles, sleeps: sleeps, recoveries: recoveries, appleDailies: dailies, labels: [:]
        )
        let labels = ContextLabelSequencer.labels(cycles: cycles, sleeps: sleeps, recoveries: recoveries, rows: unlabeled)
        return unlabeled.map { $0.adding(labels: labels[$0.cycleID] ?? []) }
    }
}
