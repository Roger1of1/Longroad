import Foundation
import SwiftData

/// 第四层（阶段 4 Task 8）：规格 9.2 个人随机化实验的一个单元 = 读书专注里的一个读段（「逐段入库」；规格 13
/// 「随机化日志：每个单位恰好一条」）。从 `VitalsSchema.V4` 起出现（V4、V4_1、V5 共用这个类），普通顶层 `@Model` 类，不需要按版本嵌套。
///
/// Storage 不 import `Experiment` 包：单元的全部字段（臂、p、结局、自评、心率补填状态）在 `payload` 里，是
/// `Experiment.ExperimentUnit` 的 JSON，编解码**只经** `Experiment.ExperimentCodec`（`.sortedKeys` + 日期 `.secondsSince1970`）。
/// 列只放查询要用的键：`unitID`（upsert 主键）、`sessionID` + `readingIndex`（按会话取）、`plannedStart`（按区间取、排序）、
/// `cycleID`（按周期对标签与引擎输出）；它们都是 payload 里同名字段的副本，写入方（AppCore `ExperimentUnitService`）保证一致。
@Model
public final class ExperimentUnitRecord {
    /// `"<sessionID>#<readingIndex>"`（`ExperimentUnit.unitID`）。`VitalsStore.upsertExperimentUnits` 按它先查后写，一个读段只有一行。
    public var unitID: String = ""
    /// 会话 id（`FocusSessionState.id.uuidString`），与 `FocusSessionRecord.sessionID` 同一口径。
    public var sessionID: String = ""
    /// 读段序号 k（0 起，只数读段）。
    public var readingIndex: Int = 0
    /// 会话所在的 WHOOP 周期号（分析时按它查最新标签与引擎输出）。
    public var cycleID: String = ""
    /// 预排读段的起点（`VitalsStore.experimentUnits(from:to:)` 按它取区间、升序）。
    public var plannedStart: Date = Date(timeIntervalSince1970: 0)
    /// `ExperimentUnit` 的 JSON（不透明字节，Storage 不解码）。
    public var payload: Data = Data()
    /// 最近一次写入的时刻（计划、结束、自评、迟到补填各写一次）；导入按它判新旧。
    public var updatedAt: Date = Date(timeIntervalSince1970: 0)

    public init(
        unitID: String = "",
        sessionID: String = "",
        readingIndex: Int = 0,
        cycleID: String = "",
        plannedStart: Date = Date(timeIntervalSince1970: 0),
        payload: Data = Data(),
        updatedAt: Date = Date(timeIntervalSince1970: 0)
    ) {
        self.unitID = unitID
        self.sessionID = sessionID
        self.readingIndex = readingIndex
        self.cycleID = cycleID
        self.plannedStart = plannedStart
        self.payload = payload
        self.updatedAt = updatedAt
    }
}
