import Foundation
import SwiftData

/// widget 用的只读存储 actor（规格 11.6：`TimelineProvider.getTimeline` 在 `@ModelActor` 内
/// 只读 `SceneSnapshot` 最新一行与进行中的 `FocusSession` 行）。容器的 schema 就是 `VitalsSchema.schema`（当前 V4）：
/// 阶段 4 的实验单元表 widget 不读，但它在 schema 里，只读容器与主 app 写的 4.0.0 标记才对得上。
///
/// 只有读方法，没有任何写入 API——即便调用方拿到的 `modelContainer` 意外配成了
/// `allowsSave: true`，这个类型自己也不提供写入口。真正的写入防线是
/// `VitalsSchema.readOnlyContainer(at:)` 给的 `ModelConfiguration(allowsSave: false)`；
/// 更前一道防线是 `canOpen(storeDirectory:)` 的 schema 标记比对（承接清单第 10 条）。
@ModelActor
public actor ReadOnlyVitalsStore {
    /// 与 `@ModelActor` 宏合成的 `init(modelContainer:)` 并存，只是换个参数名——
    /// 契约字面要求这个签名（widget 侧调用点按它写）。
    public init(container: ModelContainer) {
        self.init(modelContainer: container)
    }

    /// 最新一行场景快照。映射与 `VitalsStore.latestSceneSnapshot()` 完全一致
    /// （同一个 `SceneSnapshotSnapshot.init(_:)` 镜像初始化器）。
    public func latestSceneSnapshot() throws -> SceneSnapshotSnapshot? {
        var descriptor = FetchDescriptor<SceneSnapshotRecord>(
            sortBy: [SortDescriptor(\.generatedAt, order: .reverse)]
        )
        descriptor.fetchLimit = 1
        guard let model = try modelContext.fetch(descriptor).first else { return nil }
        return SceneSnapshotSnapshot(model)
    }

    /// 进行中的专注会话：`end == nil` 且 `start` 最新。
    public func activeFocusSession() throws -> FocusSessionSnapshot? {
        var descriptor = FetchDescriptor<FocusSessionRecord>(
            predicate: #Predicate { $0.end == nil },
            sortBy: [SortDescriptor(\.start, order: .reverse)]
        )
        descriptor.fetchLimit = 1
        guard let model = try modelContext.fetch(descriptor).first else { return nil }
        return FocusSessionSnapshot(model)
    }

    /// 字幕系统句的两项事实（阶段 3 只有这一句，规格 11.3「组件第三行显示"WHOOP 需要
    /// 重新授权"」；`AppCore.SubtitleComposer.subtitle(isProvisional:needsReauth:)` 消费它）。
    ///
    /// 没有任何结算行时（全新安装、结算还没跑过一次）返回 `nil`。
    public func latestSettlementFacts() throws -> (isProvisional: Bool, needsReauth: Bool)? {
        var descriptor = FetchDescriptor<DailySettlement>(
            sortBy: [SortDescriptor(\.settledAt, order: .reverse)]
        )
        descriptor.fetchLimit = 1
        guard let settlement = try modelContext.fetch(descriptor).first else { return nil }
        return (isProvisional: settlement.isProvisional, needsReauth: try whoopReauthorizationNeeded())
    }

    /// 是否需要重新授权（审查第三步 S1 第 4 条）：先读 `EngineStateRecord.whoopReauthFeatureKey` 那一行（fetchLimit 1，O(1)）；
    /// 没有这一行（旧库，或写入方刚加了这个 key 的事件、还没写回）或负载解不开时回退扫描事件表——见
    /// `EventLogEntry.whoopReauthKey` 的类型文档：最近一条这个 key 的 `degraded` 事件，`reason` 不是"已清空"标记就当作仍需要
    /// 重新授权；从没出现过这个 key 时按 `false`（从未失败过）。扫描与 `VitalsStore.latestDegradationReason(key:)` 共用
    /// `EventLogEntry.latestDegradationReason(key:in:)`。只读进程不写回（自愈由 app 侧的 `VitalsStore` 做），也不记忆结果：
    /// 写入方在另一个进程，这里看不到它何时改了事件或标志行。
    public func whoopReauthorizationNeeded() throws -> Bool {
        let key = EngineStateRecord.whoopReauthFeatureKey
        var descriptor = FetchDescriptor<EngineStateRecord>(predicate: #Predicate { $0.featureKey == key })
        descriptor.fetchLimit = 1
        if let row = try modelContext.fetch(descriptor).first,
           let stored = try? JSONDecoder().decode(Bool.self, from: row.payload) {
            return stored
        }
        guard let reason = try EventLogEntry.latestDegradationReason(key: EventLogEntry.whoopReauthKey, in: modelContext) else {
            return false
        }
        return reason != EventLogEntry.whoopReauthResolvedReason
    }
}

extension ReadOnlyVitalsStore {
    /// 只读路径的前置比对（承接清单第 10 条）：`storeDirectory` 下的 schema 标记必须与
    /// 当前 `VitalsSchema.schema.version` **严格相等**才允许打开；标记缺失、读取本身
    /// 出错、或版本不相等（不管是更旧还是更新）一律返回 `false`——不确定就不开。
    ///
    /// 必须是严格相等，不能放宽成"当前 schema 不早于标记"：哪怕标记版本更旧，
    /// SwiftData 打开时依然会靠 Core Data 自动推断做迁移（实测，见 `VitalsSchema` 类型
    /// 文档），只有版本完全一致才能保证「打开」这个动作本身不触发任何迁移逻辑。
    /// 变异验证（简报）：把下面这行的 `==` 改成 `>=` 后，用旧标记 3.0.0 配当前
    /// schema 4.0.0（V4，阶段 4 Task 8）调用，会从"应当拒绝"错判成"可以打开"——顺序特意写成
    /// `VitalsSchema.schema.version >= marker`，让这个具体的算子替换在这个具体的
    /// 场景下真的翻出错误结果（调换操作数顺序会让这条变异测不出来）。
    public static func canOpen(storeDirectory: URL) -> Bool {
        guard let marker = try? VitalsStoreLocation.readSchemaMarker(inStoreDirectory: storeDirectory) else {
            return false
        }
        return VitalsSchema.schema.version == marker
    }
}
