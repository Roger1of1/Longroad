import Foundation
import VitalsCore

/// 逐夜观测 → WHOOP 周期 / 睡眠 / recovery 与 Apple 日聚合记录（WHOOP 周期模型，`FeatureRow` 顶部的对齐图）。
///
/// - 只有 WHOOP 记录到的夜才开一个周期；没戴的夜不产生周期，前一周期一直延到下一次记录到的入睡（WHOOP 的真实行为，
///   实机第 0 项待核的假设），生产的 `FeatureRowBuilder` 据此插占位行。被跨过的白天的 strain 按「最大值 + 每多一天 1.5」合并（上限 21）。
/// - Apple 窗与生产同一规则（`DayBoundary.daytimeWindow`，2026-09-24 起）：[sleepEnd, min(cycle.end, sleepEnd + 18 h))，
///   只含起床那一个白天——步数、站立、步速、VO2 max 都取那一天的；被截掉的白天不归任何行（占位行不承接）。
///   `.legacyAppleWindows` 复现 2026-09-24 之前的口径：窗到 cycle.end，覆盖几个白天就累计几个白天的步数与站立、
///   步速取均值、VO2 max 取最后一次估计（与旧版回放逐位相同，供对照）。
/// - 前 4 个记录到的夜 `user_calibrating`（WHOOP 首几天的校准期，规格 5.7）。
/// - 最后一个周期按闭合处理（结束 = 起床后 16 小时）：回放的是历史，不是进行中的一天。
/// - 周期号 `sim-<用户>-<夜>`，与占位行的 `missing-` 前缀不会撞。
public enum RecordAssembler {

    /// WHOOP 校准期的夜数。
    static let calibratingNights = 4

    /// `data == .legacyAppleWindows` 时 Apple 窗按旧口径跨多个白天累加（对照：修正前的生产行为）。
    public static func assemble(
        user: SyntheticUser, observations: [NightObservation], data: ReplayScenario.DataVariant = .production
    ) -> SyntheticRecords {
        let recordedNights = observations.indices.filter { observations[$0].isRecorded }
        var cycles: [CycleRecord] = []
        var sleeps: [SleepRecord] = []
        var recoveries: [CycleID: RecoveryRecord] = [:]
        var dailies: [CycleID: AppleDailyRecord] = [:]
        var nightByCycle: [CycleID: Int] = [:]
        let sleepNeeded = (user.traits.sleep.totalSleepMean + 30) * 60

        for (ordinal, night) in recordedNights.enumerated() {
            let observation = observations[night]
            let plan = user.nights[night]
            let nextNight = ordinal + 1 < recordedNights.count ? recordedNights[ordinal + 1] : nil
            let coveredDays = night..<(nextNight ?? night + 1)
            let cycleEnd = nextNight.map { observations[$0].onset } ?? observation.sleepEnd.addingTimeInterval(16 * 3600)
            let cycleID = CycleID("sim-\(user.traits.userIndex)-\(night)")
            let sleepID = SleepID("sim-sleep-\(user.traits.userIndex)-\(night)")
            nightByCycle[cycleID] = night

            let strains = coveredDays.map { observations[$0].strain }
            let strain = min(21, (strains.max() ?? 0) + 1.5 * Double(strains.count - 1))
            cycles.append(CycleRecord(
                cycleID: cycleID, start: observation.onset, end: cycleEnd,
                timezoneOffset: TimeInterval(plan.offsetSeconds), strain: strain, scoreState: .scored,
                updatedAt: cycleEnd.addingTimeInterval(1_800)
            ))

            sleeps.append(SleepRecord(
                sleepID: sleepID, start: observation.onset, end: observation.sleepEnd,
                timezoneOffset: TimeInterval(plan.offsetSeconds), isNap: false, scoreState: .scored,
                totalSleepTime: observation.totalSleepMinutes * 60,
                remTime: observation.remMinutes * 60,
                slowWaveTime: observation.slowWaveMinutes * 60,
                awakeTime: observation.awakeMinutes * 60,
                respiratoryRate: observation.respiratoryRate,
                sleepNeeded: sleepNeeded,
                updatedAt: observation.sleepEnd.addingTimeInterval(600)
            ))
            if observation.hasNap {
                let napStart = observation.sleepEnd.addingTimeInterval(6 * 3600)
                sleeps.append(SleepRecord(
                    sleepID: SleepID("sim-nap-\(user.traits.userIndex)-\(night)"), start: napStart,
                    end: napStart.addingTimeInterval(1_800), timezoneOffset: TimeInterval(plan.offsetSeconds),
                    isNap: true, scoreState: .scored, totalSleepTime: 1_500, remTime: 0, slowWaveTime: 300,
                    awakeTime: 300, respiratoryRate: observation.respiratoryRate, sleepNeeded: nil,
                    updatedAt: napStart.addingTimeInterval(2_400)
                ))
            }

            recoveries[cycleID] = observation.isRecoveryUnscored
                ? RecoveryRecord(
                    cycleID: cycleID, sleepID: sleepID, scoreState: .unscorable, userCalibrating: false,
                    restingHeartRate: nil, hrvRMSSD: nil, spo2Percentage: nil, skinTempCelsius: nil,
                    updatedAt: observation.sleepEnd.addingTimeInterval(300)
                )
                : RecoveryRecord(
                    cycleID: cycleID, sleepID: sleepID, scoreState: .scored,
                    userCalibrating: ordinal < calibratingNights,
                    restingHeartRate: observation.restingHeartRate, hrvRMSSD: observation.hrvRMSSD,
                    spo2Percentage: observation.spo2, skinTempCelsius: observation.skinTemp,
                    updatedAt: observation.sleepEnd.addingTimeInterval(300)
                )

            // 生产口径只含起床那一天（窗长 ≤ 18 h）；旧口径覆盖到 cycle.end 的全部白天。
            let legacy = data == .legacyAppleWindows
            let covered = legacy ? coveredDays.map { observations[$0] } : [observation]
            let windowEnd = legacy
                ? cycleEnd
                : min(cycleEnd, observation.sleepEnd.addingTimeInterval(DayBoundary.maximumDaytimeLength))
            let steps = covered.compactMap(\.steps)
            let speeds = covered.compactMap(\.walkingSpeed)
            let stands = covered.compactMap(\.standHours)
            dailies[cycleID] = AppleDailyRecord(
                cycleID: cycleID, windowStart: observation.sleepEnd, windowEnd: windowEnd,
                steps: steps.isEmpty ? nil : steps.reduce(0, +),
                walkingSpeed: speeds.isEmpty ? nil : speeds.reduce(0, +) / Double(speeds.count),
                vo2Max: covered.compactMap(\.vo2Max).last,
                standHours: stands.isEmpty ? nil : stands.reduce(0, +),
                heartSampleCount: 120 * covered.count,
                fetchedAt: cycleEnd.addingTimeInterval(3_600)
            )
        }
        return SyntheticRecords(
            cycles: cycles, sleeps: sleeps, recoveries: recoveries, appleDailies: dailies, nightByCycle: nightByCycle
        )
    }
}
