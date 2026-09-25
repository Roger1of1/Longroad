import Foundation
import ModelEngine
import VitalsCore

/// 每夜覆盖（计划 Task 3「覆盖」）：全部来自已有记录，不另测。
/// - `hrvQuality`：missing = recovery 没打分或 `lnRMSSD` 为 nil；reduced = WHOOP 校准夜或慢波 < 30 分（慢波未知按不足——与
///   `FeatureRow.hrvNoiseMultiplier` 同一判据、同一个常量 `EngineParameters.minimumSlowWaveForReliableHRV`）；其余 good。
/// - `watchWearHours` = 桶 × 5 / 60；`watchWearAdequate` = 桶 ≥ 120（`InsightsConstants.Coverage.minimumHeartBuckets`）。
public enum NightCoverageAssessor {

    public static func assess(row: FeatureRow, mainSleep: SleepRecord?, recoveryScored: Bool, apple: AppleDailyRecord?) -> NightCoverage {
        var channels: Set<NightChannel> = []
        if row.sleepRHR != nil { channels.insert(.restingHeartRate) }
        if row.lnRMSSD != nil { channels.insert(.hrv) }
        if row.respiratoryRate != nil { channels.insert(.respiratoryRate) }
        if row.skinTemp != nil { channels.insert(.skinTemperature) }
        if row.spo2 != nil { channels.insert(.bloodOxygen) }
        let buckets = apple?.heartSampleCount
        return NightCoverage(
            sleepDetected: mainSleep != nil,
            recoveryScored: recoveryScored,
            inBedHours: mainSleep.map { $0.end.timeIntervalSince($0.start) / 3_600 },
            asleepHours: mainSleep?.totalSleepTime.map { $0 / 3_600 },
            hrvQuality: hrvQuality(row: row, recoveryScored: recoveryScored),
            channelsPresent: channels,
            watchWearHours: buckets.map { Double($0) * InsightsConstants.Coverage.minutesPerHeartBucket / 60 },
            watchWearAdequate: (buckets ?? 0) >= InsightsConstants.Coverage.minimumHeartBuckets
        )
    }

    static func hrvQuality(row: FeatureRow, recoveryScored: Bool) -> SignalQuality {
        guard recoveryScored, row.isScored, row.lnRMSSD != nil else { return .missing }
        if row.isCalibrating || (row.slowWaveTime ?? 0) < EngineParameters.minimumSlowWaveForReliableHRV {
            return .reduced
        }
        return .good
    }
}
