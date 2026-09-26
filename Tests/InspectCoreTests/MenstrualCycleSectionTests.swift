import Foundation
import Ingestion
import ModelEngine
import Testing
import VitalsCore
@testable import InspectCore

/// 第 10 节「周期相位与门控」（阶段 7 Task 12）：相位的夜占比与「实际下次 − 预测下次」的分布，只写比例。
@Suite("lr-inspect 第 10 节：周期相位与门控")
struct MenstrualCycleSectionTests {

    private static let origin = Date(timeIntervalSince1970: 1_767_225_600)

    private static func day(_ d: Int) -> Date { origin.addingTimeInterval(Double(d) * 86_400) }

    private static func rows(_ days: Int) -> [FeatureRow] {
        (0..<days).map { FeatureRow.missing(cycleID: CycleID("\(FeatureRowBuilder.missingCycleIDPrefix)\($0)"), cycleStart: day($0).addingTimeInterval(23 * 3600), timezoneOffset: 0) }
    }

    @Test("相位占比：28 天规律周期四次（没读到区间）→ 前 84 夜已登记周期不足为未知，之后黄体 13 / 28；占位行不计")
    func phaseShares() {
        let model = CycleModel(periodStarts: [0, 28, 56, 84].map(Self.day), fallbackCycleLengthDays: 28)
        // 真实行：把 cycleID 换成不带占位前缀的。
        let real = Self.rows(112).map { row in
            FeatureRow(
                cycleID: CycleID("c\(row.cycleStart.timeIntervalSince1970)"), cycleStart: row.cycleStart, timezoneOffset: 0, labels: [],
                lnRMSSD: nil, sleepRHR: nil, spo2: nil, skinTemp: nil, isCalibrating: false, isScored: true,
                totalSleepTime: nil, remTime: nil, slowWaveTime: nil, respiratoryRate: nil, sleepOnset: nil, sleepEnd: nil,
                strain: nil, steps: nil, walkingSpeed: nil, vo2Max: nil, standHours: nil, isWorkday: nil
            )
        }
        let shares = MenstrualCycleSection.shares(rows: real, model: model)
        #expect(shares.nights == 112)
        #expect(shares.unknown[.fewLoggedCycles] == 84)
        #expect(shares.luteal == 13)
        #expect(shares.follicular == 15)
        let placeholders = MenstrualCycleSection.shares(rows: Self.rows(112), model: model)
        #expect(placeholders.nights == 0)
    }

    @Test("实际下次 − 预测下次：按时 0、晚 3 天 +3；开始当夜相位未知的周期不算")
    func overdueDistribution() {
        let model = CycleModel(periodStarts: [0, 28, 56, 84, 115].map(Self.day), fallbackCycleLengthDays: 28)
        // 第 84 天起才有相位（已登记周期 ≥ 3）：只算 84 → 115 这一个，预测 112、实际 115。
        #expect(MenstrualCycleSection.overdueDays(model: model) == [3])
    }
}
