import Foundation
import VitalsCore

/// 引擎行序列里一行的身份（阶段 4 收口 R4-C-3）：真实周期，或 `FeatureRowBuilder` 在没戴 WHOOP 的夜插的占位行。
/// 与 `FeatureRowBuilder.rows` 建出的 `FeatureRow` 逐项对应（`cycleID`、`cycleStart`、`timezoneOffset`），不带观测。
/// 由 `FeatureRowLocator` 给出。
public struct FeatureRowSlot: Sendable, Equatable {
    /// 真实周期号，或占位行号 `missing-yyyy-MM-dd`（`FeatureRowBuilder.missingCycleID`）。引擎的 `engineRun` 事件按它记。
    public let cycleID: CycleID
    /// 行的开始时刻：真实周期的 `start`；占位行是名义开始（前一真实周期开始 + k × `FeatureRowBuilder.nominalCycleLength`）。
    public let start: Date
    /// 行的时区偏移（占位行沿用前一真实周期的）。
    public let timezoneOffset: TimeInterval
    /// 是否占位行（这一夜没有 WHOOP 记录）。
    public let isPlaceholder: Bool

    public init(cycleID: CycleID, start: Date, timezoneOffset: TimeInterval, isPlaceholder: Bool) {
        self.cycleID = cycleID
        self.start = start
        self.timezoneOffset = timezoneOffset
        self.isPlaceholder = isPlaceholder
    }
}
