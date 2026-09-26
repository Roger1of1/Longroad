import Foundation
import Ingestion
import VitalsCore

/// 手表戴足（150 桶心率 ≥ 120）、8 200 步的白天聚合；没有 VO2 样本（阶段 7 Task 19 风险名单审查的端到端测试用）。
struct WornWatchSummary: HealthSummarising {
    func appleDaily(for cycleID: CycleID, window: Range<Date>) async throws -> AppleDailyRecord {
        AppleDailyRecord(
            cycleID: cycleID, windowStart: window.lowerBound, windowEnd: window.upperBound,
            steps: 8_200, walkingSpeed: nil, vo2Max: nil, standHours: nil,
            heartSampleCount: 150, fetchedAt: window.upperBound
        )
    }

    func vo2MaxSamples(from: Date, to: Date) async throws -> [(date: Date, value: Double)] { [] }
}
