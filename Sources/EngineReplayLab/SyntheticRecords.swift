import Foundation
import VitalsCore

/// 合成用户的原始记录，形状与存储里的 WHOOP / Apple 记录相同，交给生产的建行与打标签路径。
public struct SyntheticRecords: Sendable {
    public let cycles: [CycleRecord]
    public let sleeps: [SleepRecord]
    public let recoveries: [CycleID: RecoveryRecord]
    public let appleDailies: [CycleID: AppleDailyRecord]
    /// 周期 → 开启它的那一夜（`NightPlan` 下标）。
    public let nightByCycle: [CycleID: Int]
    /// 周期 → `AppleDailyRecord` 还没有的白天字段（阶段 7 Task 2，`SyntheticAppleDay`）；阶段 6 人群为空。
    public let appleDays: [CycleID: SyntheticAppleDay]

    public init(
        cycles: [CycleRecord],
        sleeps: [SleepRecord],
        recoveries: [CycleID: RecoveryRecord],
        appleDailies: [CycleID: AppleDailyRecord],
        nightByCycle: [CycleID: Int],
        appleDays: [CycleID: SyntheticAppleDay] = [:]
    ) {
        self.cycles = cycles
        self.sleeps = sleeps
        self.recoveries = recoveries
        self.appleDailies = appleDailies
        self.nightByCycle = nightByCycle
        self.appleDays = appleDays
    }
}
