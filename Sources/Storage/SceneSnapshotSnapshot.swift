import Foundation
import SwiftData

/// `SceneSnapshotRecord` 的值类型镜像，用于跨隔离域传递（`VitalsStore`/`ReadOnlyVitalsStore`
/// 都读写这个值类型，不是 `@Model` 引用）。命名沿用 `EventLogSnapshot`/`DailySettlementSnapshot`
/// 的 "Xxx 的值类型叫 XxxSnapshot" 约定——`SceneSnapshotRecord` 本身语义上已经是"一份快照"，
/// 所以这个值类型看起来是 "快照的快照"，是故意的，不是笔误。
public struct SceneSnapshotSnapshot: Sendable, Equatable {
    public var cycleID: String
    public var generatedAt: Date
    public var reason: String
    public var payload: Data

    public init(cycleID: String, generatedAt: Date, reason: String, payload: Data) {
        self.cycleID = cycleID
        self.generatedAt = generatedAt
        self.reason = reason
        self.payload = payload
    }
}

extension SceneSnapshotSnapshot {
    /// 从模型镜像。`internal`（默认访问级别）：只给同模块内的 `VitalsStore`/
    /// `ReadOnlyVitalsStore` 用，两处的读取映射只写这一份，不重复。
    init(_ record: SceneSnapshotRecord) {
        self.init(
            cycleID: record.cycleID, generatedAt: record.generatedAt,
            reason: record.reason, payload: record.payload
        )
    }

    /// 最新一行场景快照（按 `generatedAt` 降序取第一条）。两个 actor 的 `latestSceneSnapshot()` 共用这一段读取。
    static func latest(in context: ModelContext) throws -> SceneSnapshotSnapshot? {
        var descriptor = FetchDescriptor<SceneSnapshotRecord>(
            sortBy: [SortDescriptor(\.generatedAt, order: .reverse)]
        )
        descriptor.fetchLimit = 1
        guard let model = try context.fetch(descriptor).first else { return nil }
        return SceneSnapshotSnapshot(model)
    }
}
