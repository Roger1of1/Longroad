import Foundation
import VitalsCore

/// `AppleNightAssembler.assemble` 的产出：与 WHOOP 同形的记录，下游（建行、配主睡眠、白天窗、结算、年龄、报告）照 WHOOP 的读。
public struct AssembledNights: Sendable, Equatable {
    /// 按开始时刻升序；相邻首尾相接，最新一条开放（`end == nil`）。
    public let cycles: [CycleRecord]
    /// 主睡眠与小睡，按开始时刻升序。
    public let sleeps: [SleepRecord]
    public let recoveries: [CycleID: RecoveryRecord]
    /// 自动检测到的换表时刻（换表那一夜的入睡时刻，裁定 R-P7-I16），升序；调用方与档案里登记的更换时刻合并后交给 `FeatureRowBuilder`。
    public let deviceChanges: [Date]

    public init(cycles: [CycleRecord], sleeps: [SleepRecord], recoveries: [CycleID: RecoveryRecord], deviceChanges: [Date]) {
        self.cycles = cycles
        self.sleeps = sleeps
        self.recoveries = recoveries
        self.deviceChanges = deviceChanges
    }

    public static let empty = AssembledNights(cycles: [], sleeps: [], recoveries: [:], deviceChanges: [])
}
