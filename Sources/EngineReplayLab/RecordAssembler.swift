import Foundation
import VitalsCore

/// 逐夜观测 → WHOOP 周期 / 睡眠 / recovery 与 Apple 日聚合记录（WHOOP 周期模型，`FeatureRow` 顶部的对齐图）。
///
/// - 只有 WHOOP 记录到的夜才开一个周期；没戴的夜不产生周期，前一周期一直延到下一次记录到的入睡（WHOOP 的真实行为，
///   实机第 0 项待核的假设），生产的 `FeatureRowBuilder` 据此插占位行。被跨过的白天的 strain 按「最大值 + 每多一天 1.5」合并（上限 21）。
/// - Apple 窗与生产同一规则（`DayBoundary.daytimeWindow`，2026-09-24 起）：[sleepEnd, min(cycle.end, sleepEnd + 18 h))，
///   只含起床那一个白天——步数、站立、步速、VO2 max 都取那一天的；被截掉的白天不归任何行（占位行不承接）。
///   `.legacyAppleWindows` 复现 2026-09-24 之前的**行值**：延长的周期覆盖几个白天就累计几个白天的步数与站立、步速取均值、
///   VO2 max 取最后一次估计（建出的行与第 8 节那次回放逐位相同，供对照）。步数、站立与当时的生产路径同口径；VO2 max 当时的
///   生产路径取的是窗起点那天的估计（`HealthKitSource.appleDaily`），「最后一次」是那次回放的模拟偏差，照原样保留才对得上。
///   窗口字段仍取现行的截短窗：
///   生产建行对 > 18 h 的窗按缺失步数与站立（那是真机上旧口径记录的处理），若窗口也照旧，对照量到的就成了「旧记录 + 缺失」，
///   不是修正前的行为。
/// - 前 4 个记录到的夜 `user_calibrating`（WHOOP 首几天的校准期，规格 5.7）。
/// - 最后一个周期按闭合处理（结束 = 起床后 16 小时）：回放的是历史，不是进行中的一天。
/// - 周期号 `sim-<用户>-<夜>`，与占位行的 `missing-` 前缀不会撞。
public enum RecordAssembler {

    /// WHOOP 校准期的夜数。
    static let calibratingNights = 4
    /// 小睡：起床后 6 小时开始、30 分钟（`SleepTruth` 用同一组常量记真值）。
    static let napOffset: TimeInterval = 6 * 3600
    static let napDuration: TimeInterval = 1_800
    /// 热的白天记下的锻炼气温，°C（阶段 7 Task 18：≥ 30 °C 即高温日；取 32 只为过阈）。
    static let hotDayWorkoutTemperature: Double = 32

    /// `data == .legacyAppleWindows` 时 Apple 窗按旧口径跨多个白天累加（对照：修正前的生产行为）。
    /// `daytime` / `cardio`（阶段 7 Task 2）：给了就按它写 Apple 日间 RHR（`AppleDailyRecord.restingHeartRate`）、心率桶数
    ///（手表那天没记白天心率 → 0 桶）与 `SyntheticAppleDay`；没给（阶段 6 人群）与改动前逐位相同。日间 RHR 与心率桶不进引擎；零步心率（T13）
    /// 与两个心肺通道（T18，连同热白天的锻炼气温）经生产的 `FeatureRowBuilder` 进引擎行。
    public static func assemble(
        user: SyntheticUser, observations: [NightObservation], data: ReplayScenario.DataVariant = .production,
        daytime: DaytimeHeartModel? = nil, cardio: CardioChannels? = nil
    ) -> SyntheticRecords {
        let recordedNights = observations.indices.filter { observations[$0].isRecorded }
        var cycles: [CycleRecord] = []
        var sleeps: [SleepRecord] = []
        var recoveries: [CycleID: RecoveryRecord] = [:]
        var dailies: [CycleID: AppleDailyRecord] = [:]
        var nightByCycle: [CycleID: Int] = [:]
        var appleDays: [CycleID: SyntheticAppleDay] = [:]
        let sleepNeeded = (user.traits.sleep.totalSleepMean + 30) * 60

        for (ordinal, night) in recordedNights.enumerated() {
            let observation = observations[night]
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
                timezoneOffset: TimeInterval(observation.timezoneOffsetSeconds), strain: strain, scoreState: .scored,
                updatedAt: cycleEnd.addingTimeInterval(1_800)
            ))

            sleeps.append(SleepRecord(
                sleepID: sleepID, start: observation.onset, end: observation.sleepEnd,
                timezoneOffset: TimeInterval(observation.timezoneOffsetSeconds), isNap: false, scoreState: .scored,
                totalSleepTime: observation.totalSleepMinutes * 60,
                remTime: observation.remMinutes * 60,
                slowWaveTime: observation.slowWaveMinutes * 60,
                awakeTime: observation.awakeMinutes * 60,
                respiratoryRate: observation.respiratoryRate,
                sleepNeeded: sleepNeeded,
                updatedAt: observation.sleepEnd.addingTimeInterval(600)
            ))
            if observation.hasNap {
                let napStart = observation.sleepEnd.addingTimeInterval(napOffset)
                sleeps.append(SleepRecord(
                    sleepID: SleepID("sim-nap-\(user.traits.userIndex)-\(night)"), start: napStart,
                    end: napStart.addingTimeInterval(napDuration), timezoneOffset: TimeInterval(observation.timezoneOffsetSeconds),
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

            // 生产口径只含起床那一天（窗长 ≤ 18 h）；旧口径的行值覆盖到 cycle.end 的全部白天（窗口字段见类型注释）。
            let covered = data == .legacyAppleWindows ? coveredDays.map { observations[$0] } : [observation]
            let windowEnd = min(cycleEnd, observation.sleepEnd.addingTimeInterval(DayBoundary.maximumDaytimeLength))
            let steps = covered.compactMap(\.steps)
            let speeds = covered.compactMap(\.walkingSpeed)
            let stands = covered.compactMap(\.standHours)
            dailies[cycleID] = AppleDailyRecord(
                cycleID: cycleID, windowStart: observation.sleepEnd, windowEnd: windowEnd,
                steps: steps.isEmpty ? nil : steps.reduce(0, +),
                walkingSpeed: speeds.isEmpty ? nil : speeds.reduce(0, +) / Double(speeds.count),
                vo2Max: covered.compactMap(\.vo2Max).last,
                standHours: stands.isEmpty ? nil : stands.reduce(0, +),
                heartSampleCount: 120 * (daytime.map { model in
                    (data == .legacyAppleWindows ? Array(coveredDays) : [night]).filter(model.hasHeartRate(day:)).count
                } ?? covered.count),
                fetchedAt: cycleEnd.addingTimeInterval(3_600),
                restingHeartRate: daytime?.appleRestingHeartRate(day: night),
                // 阶段 7 Task 13：白天零步心率进 Apple 日聚合（生产的 `HealthKitSource` 同一字段），建行时成为下一行的夜前白天值。
                zeroStepHeartRate: daytime?.zeroStepHeartRate(day: night),
                // 阶段 7 Task 18：两个心肺通道进 Apple 日聚合（生产同一字段），建行时进长期层；这个白天热（下一夜是热夜，`CardioChannels`
                // 的步行心率上抬同一判据）时记锻炼气温 32 °C，生产的高温日规则把步行心率剔掉。
                walkingHeartRateAverage: cardio.flatMap { $0.walkingHeartRate.indices.contains(night) ? $0.walkingHeartRate[night] : nil },
                heartRateRecovery: cardio.flatMap { $0.heartRateRecovery.indices.contains(night) ? $0.heartRateRecovery[night] : nil },
                maxWorkoutTemperatureCelsius: cardio != nil && night + 1 < user.nights.count && user.nights[night + 1].isHotNight
                    ? Self.hotDayWorkoutTemperature : nil
            )
            if daytime != nil || cardio != nil {
                appleDays[cycleID] = SyntheticAppleDay(
                    zeroStepHeartRate: daytime?.zeroStepHeartRate(day: night),
                    walkingHeartRateAverage: cardio.flatMap { $0.walkingHeartRate.indices.contains(night) ? $0.walkingHeartRate[night] : nil },
                    heartRateRecoveryOneMinute: cardio.flatMap {
                        $0.heartRateRecovery.indices.contains(night) ? $0.heartRateRecovery[night] : nil
                    }
                )
            }
        }
        return SyntheticRecords(
            cycles: cycles, sleeps: sleeps, recoveries: recoveries, appleDailies: dailies, nightByCycle: nightByCycle,
            appleDays: appleDays
        )
    }
}
