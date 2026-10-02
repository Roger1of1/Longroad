import Foundation
import ModelEngine
import Testing
import VitalsCore
@testable import Insights

/// 每夜覆盖（计划 Task 3「覆盖」）。
@Suite("NightCoverageAssessor：HRV 质量、佩戴时长、通道")
struct NightCoverageTests {

    private static let start = Date(timeIntervalSince1970: 1_790_000_000)

    private static func row(
        lnRMSSD: Double? = 4.0, isScored: Bool = true, isCalibrating: Bool = false, slowWaveMinutes: Double? = 60,
        sleepRHR: Double? = 55, spo2: Double? = 96, skinTemp: Double? = 33.5, respiratoryRate: Double? = 14.5
    ) -> FeatureRow {
        FeatureRow(
            cycleID: CycleID("1"), cycleStart: start, timezoneOffset: 0, labels: [], lnRMSSD: lnRMSSD, sleepRHR: sleepRHR, spo2: spo2,
            skinTemp: skinTemp, isCalibrating: isCalibrating, isScored: isScored, totalSleepTime: 7 * 3_600, remTime: 90 * 60,
            slowWaveTime: slowWaveMinutes.map { $0 * 60 }, respiratoryRate: respiratoryRate, sleepOnset: start, sleepEnd: start.addingTimeInterval(8 * 3_600),
            strain: 10, steps: 8_000, walkingSpeed: 1.3, vo2Max: nil, standHours: 10
        )
    }

    private static let sleep = SleepRecord(
        sleepID: SleepID("s"), start: start, end: start.addingTimeInterval(8 * 3_600), timezoneOffset: 0, isNap: false, scoreState: .scored,
        totalSleepTime: 7 * 3_600, remTime: 90 * 60, slowWaveTime: 60 * 60, awakeTime: 3_600, respiratoryRate: 14.5, sleepNeeded: nil,
        updatedAt: start
    )

    private static func apple(buckets: Int?) -> AppleDailyRecord {
        AppleDailyRecord(
            cycleID: CycleID("1"), windowStart: start, windowEnd: start.addingTimeInterval(16 * 3_600), steps: 8_000, walkingSpeed: 1.3,
            vo2Max: nil, standHours: 10, heartSampleCount: buckets, fetchedAt: start
        )
    }

    @Test("覆盖：未打分 → hrvQuality missing（recovery 没打分或 lnRMSSD 为 nil）")
    func unscoredIsMissing() {
        let apple = Self.apple(buckets: 150)
        #expect(NightCoverageAssessor.assess(row: Self.row(isScored: false), mainSleep: Self.sleep, recoveryScored: false, apple: apple).hrvQuality == .missing)
        #expect(NightCoverageAssessor.assess(row: Self.row(lnRMSSD: nil), mainSleep: Self.sleep, recoveryScored: true, apple: apple).hrvQuality == .missing)
        let full = NightCoverageAssessor.assess(row: Self.row(), mainSleep: Self.sleep, recoveryScored: true, apple: apple)
        #expect(full.hrvQuality == .good && full.channelsPresent == Set(NightChannel.allCases))
        #expect(full.sleepDetected && full.inBedHours == 8 && full.asleepHours == 7)
        let bare = NightCoverageAssessor.assess(
            row: Self.row(lnRMSSD: nil, sleepRHR: nil, spo2: nil, skinTemp: nil, respiratoryRate: nil), mainSleep: nil,
            recoveryScored: false, apple: apple
        )
        #expect(bare.channelsPresent.isEmpty && !bare.sleepDetected && bare.inBedHours == nil && bare.asleepHours == nil)
    }

    @Test("覆盖：校准夜 → reduced；SWS 29 分 → reduced；30 分 → good；慢波未知按不足（与 hrvNoiseMultiplier 同一判据）")
    func reducedQualityBoundaries() {
        func quality(_ row: FeatureRow) -> SignalQuality {
            NightCoverageAssessor.assess(row: row, mainSleep: Self.sleep, recoveryScored: true, apple: nil).hrvQuality
        }
        #expect(quality(Self.row(isCalibrating: true)) == .reduced)
        #expect(quality(Self.row(slowWaveMinutes: 29)) == .reduced)
        #expect(quality(Self.row(slowWaveMinutes: 30)) == .good)
        #expect(quality(Self.row(slowWaveMinutes: nil)) == .reduced)
        for minutes in [nil, 10, 29.9, 30, 45] as [Double?] {
            let row = Self.row(slowWaveMinutes: minutes)
            #expect((quality(row) == .reduced) == (row.hrvNoiseMultiplier > 1))
        }
    }

    @Test("覆盖（车道 I T35）：Apple 合成的夜（aw- 周期号）慢波短也是 good，校准夜照样 reduced——与引擎 2.14.0 的 HRV 噪声同一口径")
    func appleNightsIgnoreSlowWave() {
        func appleRow(slowWaveMinutes: Double?, isCalibrating: Bool = false) -> FeatureRow {
            [Self.row(isCalibrating: isCalibrating, slowWaveMinutes: slowWaveMinutes)].map { row in
                FeatureRow(
                    cycleID: CycleID("aw-2026-09-26"), cycleStart: row.cycleStart, timezoneOffset: 0, labels: [], lnRMSSD: row.lnRMSSD,
                    sleepRHR: row.sleepRHR, spo2: row.spo2, skinTemp: row.skinTemp, isCalibrating: row.isCalibrating, isScored: true,
                    totalSleepTime: row.totalSleepTime, remTime: row.remTime, slowWaveTime: row.slowWaveTime,
                    respiratoryRate: row.respiratoryRate, sleepOnset: row.sleepOnset, sleepEnd: row.sleepEnd, strain: nil,
                    steps: row.steps, walkingSpeed: row.walkingSpeed, vo2Max: nil, standHours: row.standHours
                )
            }[0]
        }
        func quality(_ row: FeatureRow) -> SignalQuality {
            NightCoverageAssessor.assess(row: row, mainSleep: Self.sleep, recoveryScored: true, apple: nil).hrvQuality
        }
        #expect(quality(appleRow(slowWaveMinutes: 10)) == .good)
        #expect(quality(appleRow(slowWaveMinutes: nil)) == .good)
        #expect(quality(appleRow(slowWaveMinutes: 10, isCalibrating: true)) == .reduced)
        #expect(quality(Self.row(slowWaveMinutes: 10)) == .reduced)

        // 车道 I T35（裁定 R-P7-I25）：Apple 的 RMSSD 夜样本 < 3 → reduced；3 起 good；不知道样本数不降；WHOOP 的夜不看样本数。
        func quality(_ row: FeatureRow, samples: Int?) -> SignalQuality {
            NightCoverageAssessor.assess(row: row, mainSleep: Self.sleep, recoveryScored: true, apple: nil, hrvSampleCount: samples).hrvQuality
        }
        #expect(InsightsConstants.Coverage.minimumAppleHRVSamples == 3)
        #expect(quality(appleRow(slowWaveMinutes: 60), samples: 2) == .reduced)
        #expect(quality(appleRow(slowWaveMinutes: 60), samples: 3) == .good)
        #expect(quality(appleRow(slowWaveMinutes: 60), samples: nil) == .good)
        #expect(quality(Self.row(slowWaveMinutes: 60), samples: 1) == .good, "WHOOP 的夜不看样本数")
    }

    @Test("覆盖（车道 I T38 第二部分）：只有 SDNN 的表的夜 HRV 在场、质量恒 reduced；两种都没有照样 missing")
    func sdnnOnlyIsReduced() {
        func sdnnRow(lnSDNN: Double?, isScored: Bool = true) -> FeatureRow {
            let row = Self.row(lnRMSSD: nil, isScored: isScored)
            return FeatureRow(
                cycleID: CycleID("aw-2026-09-26"), cycleStart: row.cycleStart, timezoneOffset: 0, labels: [], lnRMSSD: nil,
                sleepRHR: row.sleepRHR, spo2: row.spo2, skinTemp: row.skinTemp, isCalibrating: false, isScored: isScored,
                totalSleepTime: row.totalSleepTime, remTime: row.remTime, slowWaveTime: row.slowWaveTime,
                respiratoryRate: row.respiratoryRate, sleepOnset: row.sleepOnset, sleepEnd: row.sleepEnd, strain: nil,
                steps: row.steps, walkingSpeed: row.walkingSpeed, vo2Max: nil, standHours: row.standHours, lnSDNN: lnSDNN
            )
        }
        let sdnn = NightCoverageAssessor.assess(row: sdnnRow(lnSDNN: 3.9), mainSleep: Self.sleep, recoveryScored: true, apple: nil)
        #expect(sdnn.hrvQuality == .reduced && sdnn.channelsPresent.contains(.hrv))
        let none = NightCoverageAssessor.assess(row: sdnnRow(lnSDNN: nil), mainSleep: Self.sleep, recoveryScored: true, apple: nil)
        #expect(none.hrvQuality == .missing && !none.channelsPresent.contains(.hrv))
        let unscored = NightCoverageAssessor.assess(row: sdnnRow(lnSDNN: 3.9, isScored: false), mainSleep: Self.sleep, recoveryScored: false, apple: nil)
        #expect(unscored.hrvQuality == .missing)
    }

    @Test("覆盖：桶 119 → watchWearAdequate false，120 → true；佩戴时长 = 桶 × 5 / 60")
    func wearBucketBoundary() {
        let low = NightCoverageAssessor.assess(row: Self.row(), mainSleep: Self.sleep, recoveryScored: true, apple: Self.apple(buckets: 119))
        let enough = NightCoverageAssessor.assess(row: Self.row(), mainSleep: Self.sleep, recoveryScored: true, apple: Self.apple(buckets: 120))
        #expect(!low.watchWearAdequate && enough.watchWearAdequate)
        #expect(enough.watchWearHours == 10 && low.watchWearHours == 119.0 * 5 / 60)
        #expect(InsightsConstants.Coverage.minimumHeartBuckets == 120)
    }

    @Test("覆盖：没有 Apple 日聚合 → watchWearHours nil（桶字段读不到同样 nil，都不算佩戴充分）")
    func noAppleMeansNoWearHours() {
        let none = NightCoverageAssessor.assess(row: Self.row(), mainSleep: Self.sleep, recoveryScored: true, apple: nil)
        #expect(none.watchWearHours == nil && !none.watchWearAdequate)
        let unreadable = NightCoverageAssessor.assess(row: Self.row(), mainSleep: Self.sleep, recoveryScored: true, apple: Self.apple(buckets: nil))
        #expect(unreadable.watchWearHours == nil && !unreadable.watchWearAdequate)
        let zero = NightCoverageAssessor.assess(row: Self.row(), mainSleep: Self.sleep, recoveryScored: true, apple: Self.apple(buckets: 0))
        #expect(zero.watchWearHours == 0 && !zero.watchWearAdequate)
    }
}
