import Foundation
import ModelEngine
import VitalsCore
@testable import Insights

/// 报告组装的样本输入（Task 19）：一夜 = 周期 + 主睡眠 + recovery + 引擎输出 + 上一白天的 Apple 日聚合，逐项可改。
/// 缺省是「一切正常、带内、数据扎实」的一天：打分、非校准、慢波 90 分、带层激活且在带内、7 日窗 7 夜、累计 60 夜、手表 150 桶。
enum ReportFixtures {

    static let start = Date(timeIntervalSince1970: 1_790_000_000)
    static let settledAt = start.addingTimeInterval(8.5 * 3_600)

    static func cycle(id: String = "c1", offset: TimeInterval = 0) -> CycleRecord {
        CycleRecord(
            cycleID: CycleID(id), start: start, end: nil, timezoneOffset: offset, strain: nil, scoreState: .pendingScore,
            updatedAt: start
        )
    }

    static func sleep(slowWave: TimeInterval? = 5_400, offset: TimeInterval = 0) -> SleepRecord {
        SleepRecord(
            sleepID: SleepID("s1"), start: start, end: start.addingTimeInterval(8 * 3_600), timezoneOffset: offset, isNap: false,
            scoreState: .scored, totalSleepTime: 7 * 3_600, remTime: 5_400, slowWaveTime: slowWave, awakeTime: 1_800,
            respiratoryRate: 14.5, sleepNeeded: 28_800, updatedAt: start
        )
    }

    static func recovery(scored: Bool = true, calibrating: Bool = false, hrv: Double? = 60, sdnn: Double? = nil) -> RecoveryRecord {
        RecoveryRecord(
            cycleID: CycleID("c1"), sleepID: SleepID("s1"), scoreState: scored ? .scored : .pendingScore, userCalibrating: calibrating,
            restingHeartRate: scored ? 52 : nil, hrvRMSSD: scored ? hrv : nil, spo2Percentage: scored ? 96 : nil,
            skinTempCelsius: scored ? 33.2 : nil, updatedAt: start, hrvSDNN: scored ? sdnn : nil
        )
    }

    static func apple(buckets: Int? = 150) -> AppleDailyRecord {
        AppleDailyRecord(
            cycleID: CycleID("c0"), windowStart: start.addingTimeInterval(-16 * 3_600), windowEnd: start,
            steps: 8_000, walkingSpeed: nil, vo2Max: nil, standHours: nil, heartSampleCount: buckets, fetchedAt: start
        )
    }

    static func output(
        band: BandPosition = .within, sustainedBand: BandPosition? = nil, swcBand: Bool = true, rolling: Double? = 4.1,
        labels: Set<ContextLabel> = [], yellow: Bool = false, red: Bool = false, id: String = "c1"
    ) -> DailyEngineOutput {
        DailyEngineOutput(
            cycleID: CycleID(id), dayIndex: 90,
            activeLayers: ActiveLayers(acuteRules: true, acuteCUSUM: true, longTerm: false, behavior: true, swcBand: swcBand),
            labels: labels, features: [:], baselineZ: [:], acute: yellow ? .illnessCandidate : .none, acuteIsYellow: yellow,
            cusumStatistic: 0, cusumIsRed: red, band: band, sustainedBand: sustainedBand, swcRolling7Mean: rolling,
            longTermFindings: [], behaviorFindings: [],
            degradations: []
        )
    }

    static let versions = EngineVersions(model: "2.11.0", age: "3.3.0", scene: "3.3.0", action: "", insights: Insights.version)

    static func inputs(
        kind: SettlementKind = .final, output: DailyEngineOutput = output(), recovery: RecoveryRecord? = recovery(),
        mainSleep: SleepRecord? = sleep(), apple: AppleDailyRecord? = apple(), calibrating: Bool = false,
        hrvNights: Int = 60, weekNights: Int = 7, offSignal: OffSignalSummary = .none,
        versions: EngineVersions = versions, generatedAt: Date = settledAt, offset: TimeInterval = 0
    ) -> ReportInputs {
        let row = FeatureRow(cycle: cycle(offset: offset), mainSleep: mainSleep, recovery: recovery, labels: output.labels)
        return ReportInputs(
            settlementKind: kind, generatedAt: generatedAt, versions: versions, row: row, output: output, mainSleep: mainSleep,
            apple: apple, isAgeCalibrating: calibrating, validHRVNights: hrvNights, validNightsInWeek: weekNights, offSignal: offSignal
        )
    }

    /// 一份按 `band` 给出显示档的报告（数据扎实，显示档 = 持续档）。
    static func report(
        tier band: BandPosition, kind: SettlementKind = .final, generatedAt: Date = settledAt, versions: EngineVersions = versions
    ) -> DailyReport {
        DailyReportBuilder.build(inputs(kind: kind, output: output(band: band), versions: versions, generatedAt: generatedAt))
    }
}
