import Foundation
import ModelEngine
import VitalsCore

/// 每夜覆盖（计划 Task 3「覆盖」）：全部来自已有记录，不另测。
/// - `hrvQuality`：missing = recovery 没打分或 `lnRMSSD` 为 nil；reduced = 校准夜或慢波 < 30 分（慢波未知按不足——与
///   `FeatureRow.hrvNoiseMultiplier(nightSource:)` 同一判据、同一个常量 `EngineParameters.minimumSlowWaveForReliableHRV`）；其余 good。
///   慢波一条只对 WHOOP 的夜（阶段 7 车道 I T35，与引擎 2.14.0 同一口径）：Apple 合成的夜（`aw-` 周期号）只看校准夜。
///   只有 SDNN 的表的夜（车道 I T38 第二部分：没有 `lnRMSSD`、有 `lnSDNN`）HRV 算在场、质量恒 reduced（SDNN 的夜间误差约 29%，
///   只进坡度；低置信只让画面变暗，裁定 R-P7-I22）。Apple 的 RMSSD 夜样本 < `InsightsConstants.Coverage.minimumAppleHRVSamples`
///   （3）也记 reduced（车道 I T35，裁定 R-P7-I25；样本数不知道时不降）。
/// - `watchWearHours` = 桶 × 5 / 60；`watchWearAdequate` = 桶 ≥ 120（`InsightsConstants.Coverage.minimumHeartBuckets`）。
public enum NightCoverageAssessor {

    public static func assess(
        row: FeatureRow, mainSleep: SleepRecord?, recoveryScored: Bool, apple: AppleDailyRecord?, hrvSampleCount: Int? = nil
    ) -> NightCoverage {
        var channels: Set<NightChannel> = []
        if row.sleepRHR != nil { channels.insert(.restingHeartRate) }
        if row.swcHRV != nil { channels.insert(.hrv) }
        if row.respiratoryRate != nil { channels.insert(.respiratoryRate) }
        if row.skinTemp != nil { channels.insert(.skinTemperature) }
        if row.spo2 != nil { channels.insert(.bloodOxygen) }
        let buckets = apple?.heartSampleCount
        return NightCoverage(
            sleepDetected: mainSleep != nil,
            recoveryScored: recoveryScored,
            inBedHours: mainSleep.map { $0.end.timeIntervalSince($0.start) / 3_600 },
            asleepHours: mainSleep?.totalSleepTime.map { $0 / 3_600 },
            hrvQuality: hrvQuality(row: row, recoveryScored: recoveryScored, hrvSampleCount: hrvSampleCount),
            channelsPresent: channels,
            watchWearHours: buckets.map { Double($0) * InsightsConstants.Coverage.minutesPerHeartBucket / 60 },
            watchWearAdequate: (buckets ?? 0) >= InsightsConstants.Coverage.minimumHeartBuckets
        )
    }

    static func hrvQuality(row: FeatureRow, recoveryScored: Bool, hrvSampleCount: Int? = nil) -> SignalQuality {
        guard recoveryScored, row.isScored, row.swcHRV != nil else { return .missing }
        if row.swcHRVIsSDNN { return .reduced }
        let nightSource: NightSource = AppleNightRecord.isAppleNight(row.cycleID) ? .appleWatch : .whoop
        if row.hrvNoiseMultiplier(nightSource: nightSource) > 1 {
            return .reduced
        }
        if nightSource == .appleWatch, let count = hrvSampleCount, count < InsightsConstants.Coverage.minimumAppleHRVSamples {
            return .reduced
        }
        return .good
    }
}
