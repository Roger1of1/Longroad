import Foundation
import SwiftData

/// Schema 与容器工厂。
///
/// 落盘位置用显式 `url:`（App Group 容器内 `VitalsStoreLocation` 专用子目录里的
/// `default.store`），不用 `groupContainer:`——后者只会把最终路径交给 SwiftData
/// 自己解析，调用方拿不到真实路径，也就没法对着它做目录级的 `isExcludedFromBackup`
/// （见 `VitalsStoreLocation`：目录级排除是保护 `-wal`/`-shm` 伴生文件的关键，
/// 逐文件排除做不到这一点）。这个路径现在（app target 还不存在、零生产数据）
/// 定下来是零代价的；真有数据之后再改会让 SwiftData 静默换位置、旧数据看起来
/// "消失"，所以现在一次定死，不要再改。CloudKit 必须关闭 —— App Store 5.1.3(ii)
/// 禁止把个人健康信息存进 iCloud。
public enum VitalsSchema {
    public static let appGroupIdentifier = "group.com.thinkspace.dualvitals"
    /// 阶段 1 的引擎版本常量，只剩 `exportEnvelope()` 在用。阶段 2 的引擎版本是
    /// `ModelEngine.version`；Storage 不依赖 ModelEngine，快照的版本号由调用方经
    /// `VitalsStore.saveEngineSnapshot(_:engineVersion:at:)` 传入。
    /// Task 18 废弃这个常量（R-18-1：`exportEnvelope()` 改为从 `_snapshot` 行读版本）。
    public static let engineVersion = "1.0.0"

    /// 阶段 1 定稿的布局，**冻结**。
    ///
    /// `EngineStateRecord` 指向嵌套的冻结类 `V1.EngineStateRecord`
    /// （`EngineStateRecordV1.swift`，7 列，没有 `payload`）。同一个 `@Model` 类不能
    /// 同时列在两个版本里（`Duplicate version checksums detected`，R-15-1），所以每个
    /// 版本各自嵌套一个同名类。其余四个模型 V1/V2 布局相同，直接共用顶层类。
    public enum V1: VersionedSchema {
        public static var versionIdentifier: Schema.Version { .init(1, 0, 0) }
        public static var models: [any PersistentModel.Type] {
            [
                RawObservation.self,
                V1.EngineStateRecord.self,
                EventLogEntry.self,
                DailySettlement.self,
                JournalTag.self,
            ]
        }
    }

    /// 阶段 2 布局：`EngineStateRecord` 加 `payload: Data`（引擎快照的 JSON，
    /// 见阶段 2 计划「命名与版本」表）。其它模型不变。
    /// 当前类在 `EngineState.swift`（`V2.EngineStateRecord`，顶层 `EngineStateRecord` 是它的别名）。
    public enum V2: VersionedSchema {
        public static var versionIdentifier: Schema.Version { .init(2, 0, 0) }
        public static var models: [any PersistentModel.Type] {
            [
                RawObservation.self,
                V2.EngineStateRecord.self,
                EventLogEntry.self,
                DailySettlement.self,
                JournalTag.self,
            ]
        }
    }

    public enum MigrationPlan: SchemaMigrationPlan {
        public static var schemas: [any VersionedSchema.Type] { [V1.self, V2.self] }
        /// V1 → V2 只加了一列且带默认值，轻量迁移即可：旧行的 `payload` 补成空 `Data()`。
        ///
        /// 实测（2026-09-14，Xcode 26.3 / macOS 15）：就算 `stages` 为空、甚至不传
        /// `migrationPlan`，SwiftData 也会靠 Core Data 的自动推断把这一列加上。
        /// 所以这一段的意义是把迁移写成**显式契约**——以后要加自定义阶段
        /// （`.custom(fromVersion:toVersion:willMigrate:didMigrate:)`）时有链可接，
        /// 而不是依赖隐式推断。`SchemaMigrationTests.planDeclaresV1ToV2` 断言它存在，
        /// 但没法断言它「在起作用」，测试里写明了；`v1StoreMigratesToV2` 另外断言
        /// `container.migrationPlan` 确实挂着这个类型，把「接线」本身钉住。
        public static var stages: [MigrationStage] {
            [.lightweight(fromVersion: V1.self, toVersion: V2.self)]
        }
    }

    /// 当前 schema。**永远指向最新版本**——落盘容器与内存容器都用它；
    /// `exportEnvelope()` 的 `schemaVersion` 取它的 `version.major`（R-15-3）。
    public static var schema: Schema { Schema(versionedSchema: V2.self) }

    public static func configuration(inMemory: Bool) throws -> ModelConfiguration {
        if inMemory {
            return ModelConfiguration(
                schema: schema, isStoredInMemoryOnly: true, cloudKitDatabase: .none
            )
        }
        let containerURL = try VitalsStoreLocation.appGroupContainerURL(identifier: appGroupIdentifier)
        let storeURL = try VitalsStoreLocation.prepareStoreDirectory(inContainer: containerURL)
        return configuration(at: storeURL)
    }

    /// 指向任意落盘位置的配置。生产路径经 `configuration(inMemory: false)` 走 App Group
    /// 目录；迁移测试用临时目录。两者除了 URL 完全一样，保证测试里迁移走的就是生产
    /// 的 schema 与 CloudKit 设置。
    public static func configuration(at storeURL: URL) -> ModelConfiguration {
        ModelConfiguration(schema: schema, url: storeURL, cloudKitDatabase: .none)
    }

    /// 建容器。
    ///
    /// 迁移只允许主 app 进程执行 —— widget 与主 app 同时跑迁移会有竞态。
    /// V2 起有了真正的迁移阶段，但 widget target 还不存在（app target 也还没建），
    /// 「widget 只读、不迁移」的路径推迟到阶段 3（R-15-5）。届时注意：实测不传
    /// `migrationPlan` **并不能**阻止迁移（Core Data 会自动推断轻量迁移），
    /// 只读路径不能指望「不传计划」就安全。
    public static func container(inMemory: Bool) throws -> ModelContainer {
        try container(configuration: try configuration(inMemory: inMemory))
    }

    /// 在任意落盘位置建容器（带 `MigrationPlan`）。生产路径与迁移测试共用。
    public static func container(at storeURL: URL) throws -> ModelContainer {
        try container(configuration: configuration(at: storeURL))
    }

    private static func container(configuration: ModelConfiguration) throws -> ModelContainer {
        try ModelContainer(
            for: schema,
            migrationPlan: MigrationPlan.self,
            configurations: [configuration]
        )
    }
}
