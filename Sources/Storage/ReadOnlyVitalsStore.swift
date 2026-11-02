import Foundation
import SwiftData

/// widget 用的只读存储 actor（规格 11.6：`TimelineProvider.getTimeline` 在 `@ModelActor` 内
/// 只读 `SceneSnapshot` 最新一行与进行中的 `FocusSession` 行）。容器的 schema 就是 `VitalsSchema.schema`（当前 V5）：
/// 阶段 4 的实验单元表 widget 不读，但它在 schema 里，只读容器与主 app 写的 5.0.0 标记才对得上。A store the app has not
/// migrated yet still carries the 4.0.0 marker, so the widget stays out of it (and never migrates it) until the app has opened
/// it once (`SchemaMigrationV5Tests`).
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

    /// 最新一行场景快照。与 `VitalsStore.latestSceneSnapshot()` 同一段读取（`SceneSnapshotSnapshot.latest(in:)`）。
    public func latestSceneSnapshot() throws -> SceneSnapshotSnapshot? {
        try SceneSnapshotSnapshot.latest(in: modelContext)
    }

    /// 进行中的专注会话：`end == nil` 且 `start` 最新（与 `VitalsStore.activeFocusSession()` 同一段读取）。
    public func activeFocusSession() throws -> FocusSessionSnapshot? {
        try FocusSessionSnapshot.active(in: modelContext)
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
    /// 变异验证（简报）：把下面这行的 `==` 改成 `>=` 后，用旧标记 4.0.0 配当前
    /// schema 5.0.0（V5）调用，会从"应当拒绝"错判成"可以打开"——顺序特意写成
    /// `VitalsSchema.schema.version >= marker`，让这个具体的算子替换在这个具体的
    /// 场景下真的翻出错误结果（调换操作数顺序会让这条变异测不出来）。
    public static func canOpen(storeDirectory: URL) -> Bool {
        guard let marker = try? VitalsStoreLocation.readSchemaMarker(inStoreDirectory: storeDirectory) else {
            return false
        }
        return VitalsSchema.schema.version == marker
    }
}
