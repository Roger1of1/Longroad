import Foundation
import Ingestion
import VitalsCore

/// 逐夜观测 → Apple Watch 单持的记录（阶段 7 车道 I Task 29）：戴表的夜按 `AppleReadingModel` 出一条 `AppleNightRecord`，
/// 再交给**生产的** `AppleNightAssembler` 合成与 WHOOP 同形的周期 / 睡眠 / 恢复（实验室与生产同一段翻译）。
///
/// - 没戴的夜不出周期（R-P7-I2），生产的 `FeatureRowBuilder` 插占位行；夜锚点相撞（跨时区时两夜落在同一当地日）时后一夜为准，
///   与 `AppleNightAssembler` 的去重同一规则（读取时刻取起床后 1 小时，后一夜更晚）。
/// - 没有小睡：合成人群的小睡只有 30 分钟，手表只记 ≥ 1 小时的（`SleepSessionBuilder.minimumNap`）。
/// - Apple 日聚合按合成周期的键与窗（[起床, min(下一夜入睡, 起床 + 18 h))，最后一夜按起床 + 16 h 收尾），
///   白天的量与 WHOOP 口径的生产窗逐项相同（同一个人同一天）；另有白天负荷（`AppleLoadModel`，车道 I T33b）。
public enum AppleRecordAssembler {

    /// 结果与每夜读数（覆盖统计 `AppleCoverageTally` 用）。
    public struct Output: Sendable {
        public let records: SyntheticRecords
        public let readings: [AppleNightReading?]
        public let profile: AppleDeviceProfile
        /// The nights handed to `AppleNightAssembler`, as the store holds them (the two-year benchmark times the reader's
        /// re-assembly on them, `TwoYearPerformanceTests`).
        public let nights: [AppleNightRecord]
    }

    /// `ablation`：测量层的消融（车道 I T33c 诊断）；缺省原 Apple 口径。
    public static func assemble(
        user: SyntheticUser, observations: [NightObservation], effects: [InjectedEffect], daytime: DaytimeHeartModel? = nil,
        ablation: AppleAblation = .baseline
    ) -> Output {
        let profile = AppleDeviceProfile.sample(user: user)
        let readings = AppleReadingModel.readings(
            user: user, observations: observations, effects: effects, profile: profile, ablation: ablation
        )
        var nights: [AppleNightRecord] = []
        var nightByCycle: [CycleID: Int] = [:]
        for (night, reading) in readings.enumerated() {
            guard let reading else { continue }
            let observation = observations[night]
            let offset = TimeInterval(observation.timezoneOffsetSeconds)
            let anchor = SleepSessionBuilder.anchorDay(start: observation.onset, offset: offset)
            let cycleID = AppleNightRecord.cycleID(anchorDay: anchor)
            let session = SleepSession(
                start: observation.onset, end: observation.sleepEnd, timezoneOffset: offset,
                asleepTime: reading.totalSleepMinutes * 60, remTime: reading.remMinutes * 60, deepTime: reading.deepMinutes * 60,
                awakeTime: observation.awakeMinutes * 60, anchorDay: anchor
            )
            nights.append(AppleNightRecord(
                cycleID: cycleID, main: session, naps: [],
                sleepRHR: reading.sleepRHR, heartBucketCount: AppleMeasurementParameters.heartBucketsPerNight,
                hrvRMSSD: reading.rmssd, rmssdSampleCount: reading.rmssdSampleCount,
                hrvSDNN: reading.sdnn, sdnnSampleCount: reading.sdnnSampleCount,
                respiratoryRate: reading.respiratoryRate, wristTemperatureCelsius: reading.wristTemperature,
                spo2Percentage: reading.spo2, watchProductType: profile.deviceClass.productType,
                isSyncedAfterWake: true, fetchedAt: observation.sleepEnd.addingTimeInterval(3_600)
            ))
            nightByCycle[cycleID] = night
        }

        let assembled = AppleNightAssembler.assemble(nights)
        // 车道 I T33b：白天负荷（活动能量）只在手表白天戴着的日子有（与心率桶数同一个佩戴判定）。
        let loads = AppleLoadModel.loads(user: user, observations: observations) { daytime?.hasHeartRate(day: $0) ?? true }
        var dailies: [CycleID: AppleDailyRecord] = [:]
        let mainSleeps = Dictionary(uniqueKeysWithValues: assembled.sleeps.filter { !$0.isNap }.map { ($0.sleepID, $0) })
        for cycle in assembled.cycles {
            guard let night = nightByCycle[cycle.cycleID],
                  let main = mainSleeps[AppleNightAssembler.mainSleepID(cycle.cycleID)] else { continue }
            let observation = observations[night]
            let cycleEnd = cycle.end ?? main.end.addingTimeInterval(16 * 3_600)
            dailies[cycle.cycleID] = AppleDailyRecord(
                cycleID: cycle.cycleID, windowStart: main.end,
                windowEnd: min(cycleEnd, main.end.addingTimeInterval(DayBoundary.maximumDaytimeLength)),
                steps: observation.steps, walkingSpeed: observation.walkingSpeed, vo2Max: observation.vo2Max,
                standHours: observation.standHours,
                heartSampleCount: 120 * ((daytime?.hasHeartRate(day: night) ?? true) ? 1 : 0),
                fetchedAt: cycleEnd.addingTimeInterval(3_600),
                restingHeartRate: daytime?.appleRestingHeartRate(day: night),
                zeroStepHeartRate: daytime?.zeroStepHeartRate(day: night),
                daytimeLoad: loads[night]
            )
        }
        let records = SyntheticRecords(
            cycles: assembled.cycles, sleeps: assembled.sleeps, recoveries: assembled.recoveries,
            appleDailies: dailies, nightByCycle: nightByCycle
        )
        return Output(records: records, readings: readings, profile: profile, nights: nights)
    }
}
