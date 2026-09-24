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

    public init(
        cycles: [CycleRecord],
        sleeps: [SleepRecord],
        recoveries: [CycleID: RecoveryRecord],
        appleDailies: [CycleID: AppleDailyRecord],
        nightByCycle: [CycleID: Int]
    ) {
        self.cycles = cycles
        self.sleeps = sleeps
        self.recoveries = recoveries
        self.appleDailies = appleDailies
        self.nightByCycle = nightByCycle
    }
}
