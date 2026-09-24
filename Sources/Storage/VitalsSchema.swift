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

    /// 阶段 1 定稿的布局，**冻结**。
    ///
    /// `EngineStateRecord` 指向嵌套的冻结类 `V1.EngineStateRecord`
    /// （`EngineStateRecordV1.swift`，7 列，没有 `payload`）。同一个 `@Model` 类的**布局**
    /// 一旦跨版本变化就不能同时列在两个版本里（`Duplicate version checksums detected`，
    /// R-15-1），所以布局变了的模型每个版本各自嵌套一个同名类；布局没变的模型直接
    /// 共用同一个类型（哪怕它嵌套在别的版本里）——`RawObservation`、`EventLogEntry`、
    /// `JournalTag` 三个从 V1 到 V3 都没变过，直接共用顶层类；`DailySettlement` 从 V1 到
    /// V2 没变，V2 → V3 才加列，所以 V1 与 V2 共用同一个冻结类 `V2.DailySettlement`
    /// （`DailySettlementV2.swift`），V3 才切到自己的 `V3.DailySettlement`
    /// （`DailySettlement.swift`）。
    public enum V1: VersionedSchema {
        public static var versionIdentifier: Schema.Version { .init(1, 0, 0) }
        public static var models: [any PersistentModel.Type] {
            [
                RawObservation.self,
                V1.EngineStateRecord.self,
                EventLogEntry.self,
                V2.DailySettlement.self,
                JournalTag.self,
            ]
        }
    }

    /// 阶段 2 布局：`EngineStateRecord` 加 `payload: Data`（引擎快照的 JSON，
    /// 见阶段 2 计划「命名与版本」表）。其它模型不变。
    /// 当前类在 `EngineState.swift`（`V2.EngineStateRecord`，顶层 `EngineStateRecord` 是它的别名）。
    /// `DailySettlement` 沿用阶段 1 的 15 列布局，冻结在 `V2.DailySettlement`
    /// （`DailySettlementV2.swift`）——阶段 3 Task 10 给它加列前，V1 与 V2 都共用这个类。
    public enum V2: VersionedSchema {
        public static var versionIdentifier: Schema.Version { .init(2, 0, 0) }
        public static var models: [any PersistentModel.Type] {
            [
                RawObservation.self,
                V2.EngineStateRecord.self,
                EventLogEntry.self,
                V2.DailySettlement.self,
                JournalTag.self,
            ]
        }
    }

    /// 阶段 3 Task 10 布局：`DailySettlement` 加 13 列年龄与微生命字段（冻结的 15 列版本
    /// 搬进 `V2.DailySettlement`，当前类在 `DailySettlement.swift` 的 `V3.DailySettlement`，
    /// 顶层 `DailySettlement` 是它的别名）；新增 `SceneSnapshotRecord`（场景快照，widget
    /// 只读最新一行）与 `FocusSessionRecord`（专注会话记录）两张表，二者只在 V3 出现，
    /// 不涉及跨版本共享问题。`EngineStateRecord`/`RawObservation`/`EventLogEntry`/
    /// `JournalTag` 布局不变，继续共用 V2 的类型。
    public enum V3: VersionedSchema {
        public static var versionIdentifier: Schema.Version { .init(3, 0, 0) }
        public static var models: [any PersistentModel.Type] {
            [
                RawObservation.self,
                V2.EngineStateRecord.self,
                EventLogEntry.self,
                V3.DailySettlement.self,
                JournalTag.self,
                SceneSnapshotRecord.self,
                FocusSessionRecord.self,
            ]
        }
    }

    /// 阶段 4 Task 8 布局：V3 全部 7 个模型原样共用（布局都没变），另加 `ExperimentUnitRecord`（规格 9.2 实验单元，
    /// 每个读段一行）。新表只在 V4 出现，是普通顶层 `@Model` 类；V3 的类都没改列，所以不需要为任何模型再嵌套一个冻结版本
    ///（R-15-1 只禁止「同一个类的**布局**跨版本变化还同时列在两版里」）。
    public enum V4: VersionedSchema {
        public static var versionIdentifier: Schema.Version { .init(4, 0, 0) }
        public static var models: [any PersistentModel.Type] {
            [
                RawObservation.self,
                V2.EngineStateRecord.self,
                EventLogEntry.self,
                V3.DailySettlement.self,
                JournalTag.self,
                SceneSnapshotRecord.self,
                FocusSessionRecord.self,
                ExperimentUnitRecord.self,
            ]
        }
    }

    public enum MigrationPlan: SchemaMigrationPlan {
        public static var schemas: [any VersionedSchema.Type] { [V1.self, V2.self, V3.self, V4.self] }

        /// V1 → V2 只加了一列且带默认值，轻量迁移即可：旧行的 `payload` 补成空 `Data()`。
        ///
        /// 实测（2026-09-14，Xcode 26.3 / macOS 15）：就算 `stages` 为空、甚至不传
        /// `migrationPlan`，SwiftData 也会靠 Core Data 的自动推断把这一列加上。
        /// 所以这一段的意义是把迁移写成**显式契约**——以后要加自定义阶段
        /// （`.custom(fromVersion:toVersion:willMigrate:didMigrate:)`）时有链可接，
        /// 而不是依赖隐式推断。`SchemaMigrationTests.planDeclaresV1ToV2` 断言它存在，
        /// 但没法断言它「在起作用」，测试里写明了；`v1StoreMigratesToV2` 另外断言
        /// `container.migrationPlan` 确实挂着这个类型，把「接线」本身钉住。
        ///
        /// V2 → V3 给 `DailySettlement` 加了 13 列，全部带默认值，同样是轻量迁移：
        /// 旧行的这 13 列补成各自的默认值（`SchemaMigrationV3Tests.v2StoreMigratesToV3` 钉住）。
        ///
        /// **实测行为差异（2026-09-19，Xcode 26.2 / macOS 15，`schemas` 已含三个版本之后）**：
        /// 上面 R-15 那条「`stages` 缺失也会被自动推断」的结论**只在两段式计划（`schemas`
        /// 只有 [V1, V2]）下成立**。这里 `schemas` 已经是 [V1, V2, V3] 三段，若这时把
        /// V2 → V3 这一条 `stages` 漏掉（只留 V1 → V2），SwiftData 的 staged migration
        /// manager 不会再"自动推断补上"，而是直接在 `ModelContainer(for:migrationPlan:configurations:)`
        /// 这一步報错退出：`Cannot use staged migration with an unknown coordinator model
        /// version.`（`SwiftDataError.loadIssueModelContainer`）——一旦声明了多段式的
        /// `schemas`，中间断的那一段就必须显式声明，不能再指望隐式推断兜底。
        ///
        /// V3 → V4（阶段 4 Task 8）只加一张新表 `ExperimentUnitRecord`，旧表一列不动，轻量迁移：旧行原样保留、新表为空
        ///（`SchemaMigrationV4Tests.v3StoreMigratesToV4` 用 V3 落盘的库钉住）。
        public static var stages: [MigrationStage] {
            [
                .lightweight(fromVersion: V1.self, toVersion: V2.self),
                .lightweight(fromVersion: V2.self, toVersion: V3.self),
                .lightweight(fromVersion: V3.self, toVersion: V4.self),
            ]
        }
    }

    /// 当前 schema。**永远指向最新版本**——落盘容器与内存容器都用它；
    /// `exportEnvelope()` 的 `schemaVersion` 取它的 `version.major`（R-15-3）。
    public static var schema: Schema { Schema(versionedSchema: V4.self) }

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
    /// 迁移只允许主 app 进程执行 —— widget 与主 app 同时跑迁移会有竞态；widget 走
    /// `readOnlyContainer(at:)`。实测不传 `migrationPlan` **并不能**阻止迁移（Core Data
    /// 会自动推断轻量迁移），只读路径不能指望「不传计划」就安全（R-15-5，见
    /// `readOnlyContainer` 与 `ReadOnlyVitalsStore.canOpen`）。
    public static func container(inMemory: Bool) throws -> ModelContainer {
        try container(configuration: try configuration(inMemory: inMemory))
    }

    /// 在任意落盘位置建容器（带 `MigrationPlan`）。生产路径与迁移测试共用。
    public static func container(at storeURL: URL) throws -> ModelContainer {
        try container(configuration: configuration(at: storeURL))
    }

    /// widget 用的只读容器（承接清单第 10 条）。
    ///
    /// 打开前必须先比对 `storeURL` 同目录下的 schema 标记文件（`ReadOnlyVitalsStore.canOpen`）：
    /// 版本不等或标记缺失一律拒绝，抛 `VitalsSchemaError.needsMigrationByApp`——widget 显示
    /// "打开 DualVitals 完成更新" 占位，不尝试打开这个容器。
    ///
    /// 版本一致时才用 `allowsSave: false` 的配置打开，且**不传 `migrationPlan`**：
    /// 版本一致意味着压根没有迁移可做，`allowsSave: false` 是即便如此仍然生效的第二道
    /// 防线——就算未来某个调用点疏忽传错了版本判断，这个容器本身也写不进去。
    public static func readOnlyContainer(at storeURL: URL) throws -> ModelContainer {
        let storeDirectory = storeURL.deletingLastPathComponent()
        guard ReadOnlyVitalsStore.canOpen(storeDirectory: storeDirectory) else {
            throw VitalsSchemaError.needsMigrationByApp
        }
        let configuration = ModelConfiguration(
            schema: schema, url: storeURL, allowsSave: false, cloudKitDatabase: .none
        )
        return try ModelContainer(for: schema, configurations: [configuration])
    }

    private static func container(configuration: ModelConfiguration) throws -> ModelContainer {
        let container = try ModelContainer(
            for: schema,
            migrationPlan: MigrationPlan.self,
            configurations: [configuration]
        )
        // 承接清单第 10 条：主 app 每次成功建容器（此刻迁移已经跑完）都要落一次标记，
        // 只读路径靠它判断「打开这个存储文件安不安全」。只在落盘容器上写（内存容器
        // 没有目录、也没有 widget 会去读它）；写失败（比如目录只读）不该让容器创建本身
        // 失败——容器已经建好了，只是下一次 widget 打开时会保守拒绝，`try?` 吞掉。
        if !configuration.isStoredInMemoryOnly {
            try? VitalsStoreLocation.writeSchemaMarker(
                inStoreDirectory: configuration.url.deletingLastPathComponent(),
                version: schema.version
            )
        }
        return container
    }
}

/// `VitalsSchema.readOnlyContainer(at:)` 的错误。
public enum VitalsSchemaError: Error, Sendable, Equatable {
    /// schema 标记版本与当前 schema 不一致（或缺失）——widget 不能打开这个存储文件，
    /// 必须等主 app 打开一次完成迁移并重新写标记。
    case needsMigrationByApp
}
