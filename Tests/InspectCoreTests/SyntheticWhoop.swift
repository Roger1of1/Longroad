import Foundation
import ModelEngine
import Storage
import VitalsCore

/// 合成的 WHOOP + Apple 历史，两种周期方向各一份，用来喂核对报告。固定种子，逐位可复现。
///
/// 睡眠两份一样：第 d 夜在 `epoch + d 天` 的 22:40–00:10 之间入睡、睡 6.0–8.6 小时（偶有短觉，让欠觉日存在）。
/// - **文档模型**（`documented`）：周期 d = [第 d 夜入睡, 第 d+1 夜入睡)，最后一个进行中；recovery d 指向第 d 夜（周期首那一觉）；
///   闭合周期带 strain，Apple 日聚合窗 = [第 d 夜醒来, min(周期 end, 醒来 + 18 h))，步数与 strain 同向。
/// - **相反模型**（`reversed`）：周期 d = [第 d−1 夜醒来, 第 d 夜醒来)，最后一个从最后一次醒来开始、进行中且没有 recovery；
///   recovery d 指向第 d 夜（周期末那一觉）。按实现的配对，白天窗是空的，所以不落 Apple 日聚合。
struct SyntheticWhoop {
    let cycles: [CycleRecord]
    let sleeps: [SleepRecord]
    let recoveries: [RecoveryRecord]
    let appleDailies: [AppleDailyRecord]

    /// 2026-09-01 00:00 UTC。
    static let epoch: TimeInterval = 1_788_220_800
    /// 东八区。
    static let offset: TimeInterval = 8 * 3_600

    private struct Night {
        let index: Int
        let start: Date
        let end: Date
        let rhr: Double
        let hrv: Double
        let strain: Double
        let steps: Double

        var sleepID: SleepID { SleepID("s\(index)") }
    }

    private static func nights(_ count: Int, seed: UInt64) -> [Night] {
        var generator = SeededGenerator(seed: seed)
        return (0..<count).map { index in
            // 当地 22:40–00:10 入睡（UTC = 当地 − 8 h）。
            let onsetHour = 22.67 + 1.5 * generator.nextUnitOpen()
            let start = Date(timeIntervalSince1970: epoch + Double(index) * 86_400 + onsetHour * 3_600 - offset)
            let hours = index % 9 == 4 ? 5.6 : 6.6 + 2.0 * generator.nextUnitOpen()
            let noise = generator.nextGaussian()
            let strain = 6 + 12 * generator.nextUnitOpen()
            return Night(
                index: index, start: start, end: start.addingTimeInterval(hours * 3_600),
                rhr: 54 + 2 * noise, hrv: exp(log(62) - 0.1 * noise), strain: strain,
                steps: 4_000 + strain * 600 + 800 * generator.nextGaussian()
            )
        }
    }

    private static func sleep(_ night: Night) -> SleepRecord {
        let duration = night.end.timeIntervalSince(night.start)
        return SleepRecord(
            sleepID: night.sleepID, start: night.start, end: night.end, timezoneOffset: offset,
            isNap: false, scoreState: .scored, totalSleepTime: duration * 0.9, remTime: duration * 0.22,
            slowWaveTime: duration * 0.18, awakeTime: duration * 0.1, respiratoryRate: 14.5 + (night.rhr - 54) * 0.05,
            sleepNeeded: 28_800, updatedAt: night.end
        )
    }

    private static func recovery(cycleID: CycleID, night: Night) -> RecoveryRecord {
        RecoveryRecord(
            cycleID: cycleID, sleepID: night.sleepID, scoreState: .scored, userCalibrating: false,
            restingHeartRate: night.rhr, hrvRMSSD: night.hrv, spo2Percentage: 96.5,
            skinTempCelsius: 33.4 + (night.rhr - 54) * 0.02, updatedAt: night.end
        )
    }

    /// 文档模型：周期从入睡开始。
    static func documented(days: Int, seed: UInt64 = 11) -> SyntheticWhoop {
        let nights = nights(days, seed: seed)
        var cycles: [CycleRecord] = []
        var recoveries: [RecoveryRecord] = []
        var dailies: [AppleDailyRecord] = []
        for (position, night) in nights.enumerated() {
            let cycleID = CycleID("c\(night.index)")
            let next = position + 1 < nights.count ? nights[position + 1] : nil
            cycles.append(CycleRecord(
                cycleID: cycleID, start: night.start, end: next?.start, timezoneOffset: offset,
                strain: next == nil ? nil : night.strain, scoreState: next == nil ? .pendingScore : .scored,
                updatedAt: next?.start ?? night.end
            ))
            recoveries.append(recovery(cycleID: cycleID, night: night))
            if let next {
                // 白天窗与生产同一规则（`DayBoundary.daytimeWindow`：起床后最长 18 h）：短觉之后的长白天会被截在 18 h。
                dailies.append(AppleDailyRecord(
                    cycleID: cycleID, windowStart: night.end,
                    windowEnd: min(next.start, night.end.addingTimeInterval(DayBoundary.maximumDaytimeLength)),
                    steps: night.steps, walkingSpeed: 1.25 + (night.steps - 9_000) / 40_000,
                    vo2Max: night.index % 10 == 3 ? 44 : nil, standHours: 10, heartSampleCount: 160,
                    fetchedAt: next.start
                ))
            }
        }
        return SyntheticWhoop(cycles: cycles, sleeps: nights.map(sleep), recoveries: recoveries, appleDailies: dailies)
    }

    /// 相反模型：周期从醒来开始，recovery 属周期末那一觉。
    static func reversed(days: Int, seed: UInt64 = 11) -> SyntheticWhoop {
        let nights = nights(days, seed: seed)
        var cycles: [CycleRecord] = []
        var recoveries: [RecoveryRecord] = []
        for position in 1..<nights.count {
            let previous = nights[position - 1]
            let night = nights[position]
            let cycleID = CycleID("c\(night.index)")
            cycles.append(CycleRecord(
                cycleID: cycleID, start: previous.end, end: night.end, timezoneOffset: offset,
                strain: night.strain, scoreState: .scored, updatedAt: night.end
            ))
            recoveries.append(recovery(cycleID: cycleID, night: night))
        }
        if let last = nights.last {
            cycles.append(CycleRecord(
                cycleID: CycleID("c\(last.index + 1)"), start: last.end, end: nil, timezoneOffset: offset,
                strain: nil, scoreState: .pendingScore, updatedAt: last.end
            ))
        }
        return SyntheticWhoop(cycles: cycles, sleeps: nights.map(sleep), recoveries: recoveries, appleDailies: [])
    }

    /// 把整份历史写进一个库。
    func ingest(into store: VitalsStore) async throws {
        let fetchedAt = Date(timeIntervalSince1970: Self.epoch)
        for cycle in cycles { _ = try await store.ingest(cycle: cycle, fetchedAt: fetchedAt) }
        for sleep in sleeps { _ = try await store.ingest(sleep: sleep, fetchedAt: fetchedAt) }
        for recovery in recoveries { _ = try await store.ingest(recovery: recovery, fetchedAt: fetchedAt) }
        for daily in appleDailies { _ = try await store.ingest(appleDaily: daily, fetchedAt: fetchedAt) }
    }

    /// 在 `directory/default.store` 建一个生产 schema 的落盘库并灌入这段历史。返回库，调用方控制它的生命周期。
    func writeStore(in directory: URL) async throws -> VitalsStore {
        let url = directory.appendingPathComponent(VitalsStoreLocation.storeFileName)
        let store = VitalsStore(modelContainer: try VitalsSchema.container(at: url))
        try await ingest(into: store)
        return store
    }

    /// 测试用的临时目录（`InspectCoreTests-<label>-<UUID>`），已建好。
    static func temporaryDirectory(_ label: String) throws -> URL {
        let directory = FileManager.default.temporaryDirectory
            .appendingPathComponent("InspectCoreTests-\(label)-\(UUID().uuidString)", isDirectory: true)
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        return directory
    }
}
