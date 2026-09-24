import Foundation

/// `ExperimentUnitRecord` 的值类型镜像，用于跨隔离域传递（`VitalsStore` 读写这个值类型，不是 `@Model` 引用）。
/// `Codable`：阶段 4 计划接口契约字面要求（Mac 分析工具与 AppCore 可能整份序列化传递）。
public struct ExperimentUnitSnapshot: Sendable, Equatable, Codable {
    public var unitID: String
    public var sessionID: String
    public var readingIndex: Int
    public var cycleID: String
    public var plannedStart: Date
    /// `Experiment.ExperimentUnit` 的 JSON，只经 `ExperimentCodec`。
    public var payload: Data
    public var updatedAt: Date

    public init(
        unitID: String, sessionID: String, readingIndex: Int, cycleID: String,
        plannedStart: Date, payload: Data, updatedAt: Date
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

extension ExperimentUnitSnapshot {
    /// 从模型镜像。`internal`：只给同模块内的 `VitalsStore`（实时读写与导入导出）用，读取映射只写这一份。
    init(_ record: ExperimentUnitRecord) {
        self.init(
            unitID: record.unitID, sessionID: record.sessionID, readingIndex: record.readingIndex,
            cycleID: record.cycleID, plannedStart: record.plannedStart, payload: record.payload,
            updatedAt: record.updatedAt
        )
    }
}
