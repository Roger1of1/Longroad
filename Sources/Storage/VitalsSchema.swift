import Foundation
import os
import SwiftData

/// Schema 与容器工厂。
///
/// 落盘位置用显式 `url:`（App Group 容器内 `VitalsStoreLocation` 专用子目录里的
/// `default.store`），不用 `groupContainer:`——后者只会把最终路径交给 SwiftData
/// 自己解析，调用方拿不到真实路径，也就没法对着它做目录级的 `isExcludedFromBackup`
/// （见 `VitalsStoreLocation`：目录级排除是保护 `-wal`/`-shm` 伴生文件的关键，
/// 逐文件排除做不到这一点）。这个路径在阶段 1（还没有 app、没有生产数据）定下；
/// 有数据之后再改会让 SwiftData 静默换位置、旧数据看起来"消失"，所以不要再改。
/// CloudKit 必须关闭 —— App Store 5.1.3(ii)
/// 禁止把个人健康信息存进 iCloud。
public enum VitalsSchema {
    public static let appGroupIdentifier = "group.com.longroad.app"

    // MARK: - Schema history
    //
    // | Version | Phase, date | Change |
    // |---|---|---|
    // | 1.0.0 | phase 1 | five tables |
    // | 2.0.0 | phase 2 | `EngineStateRecord.payload` |
    // | 3.0.0 | phase 3 | 13 age and microlife columns on `DailySettlement`; `SceneSnapshotRecord`, `FocusSessionRecord` |
    // | 4.0.0 | phase 4, 24 September 2026 | `ExperimentUnitRecord` |
    // | 4.1.0 | 1 November 2026 | migration bridge only (`V4_1`): 4.0.0 plus the three `Data` columns of 5.0.0 |
    // | 5.0.0 | 1 November 2026 | the three array columns stored as explicit `Data` (owner decision 10, research ST-1): |
    // |       |                 | `DailySettlement.contextLabelsPayload`, `EngineStateRecord.meanPayload` and `.covariancePayload` |
    // | (none) | 9 November 2026 | four indexes on the event log and the raw observations, created on the store file at launch |
    // |       |                 | (`VitalsStoreIndexes`; D5, Roger's "清理旧记录加索引"): not in the model, so the schema stays 5.0.0 |
    //
    // Steps up to 4.0.0 were additive and lightweight. V1–V3, the frozen classes that kept their layouts and the three
    // migration stages were removed before launch on Roger's ruling of 28 October 2026 (an exception to the additive storage
    // rule). No store below 4.0.0 can reach this app: 4.0.0 existed before the App Group moved to `group.com.longroad.app` on
    // 25 September 2026 (`79bbf1f`), a separate app whose stores start empty (`docs/field-validation.md`), and backups are
    // imported by the envelope's own `schemaVersion` (`importEnvelope`), not by SwiftData migration.
    //
    // 5.0.0 replaces the three Swift array columns, which SwiftData maps to a transformable attribute of its own choosing (the
    // mapping iOS 26.1 changed, leaving shipped stores unopenable), with `Data` columns in a format Longroad fixes
    // (`ArrayColumnCoding`); typed accessors keep the old names, so no caller changed. Every value of a 4.0.0 store is carried
    // over by the plan below (`V4 → V4_1 → V5`, crash-safe at each step: `V4_1`). After 5.0.0 the schema holds no array and no
    // transformable attribute (`SchemaV5Tests`), and new array-like values are stored as `Data` from the start.
    //
    // **V4 is the floor.** It never changes, and its classes stay frozen (`V2`, `V3`). Every later schema migrates from V4
    // through the chain: add `V6` with the next `versionIdentifier`, list it after `V5` in `MigrationPlan.schemas`, add the
    // `V5 → V6` stage, and keep the test that opens a store written with `Schema(versionedSchema: V4.self)` through
    // `container(at:)` (`SchemaV4Tests`, `SchemaMigrationV5Tests`) and the committed V4 fixture stores. Changes stay additive:
    // new tables, and new columns with defaults. (5.0.0's three replaced columns are the one exception, decided before launch,
    // and the plan carries every value across.)
    //
    // Indexes are not a schema change here. Core Data's version hash leaves an entity's indexes out, and a schema 6.0.0 that
    // added `#Index` to new classes with a hash modifier hashed exactly like 5.0.0 on Roger's Mac (9 November 2026): a plan
    // with two versions of one checksum, and 5.0.0 stores that would never migrate. So the event log's and the raw
    // observations' indexes live on the SQLite file, made at launch before the container opens (`VitalsStoreIndexes`), and
    // a later stage that rebuilds one of those tables loses them until the next launch makes them again.

    /// Namespace of the frozen 4.0.0 `EngineStateRecord` (`EngineStateRecordV4.swift`). It was the 2.0.0 `VersionedSchema`;
    /// it is now a plain namespace and keeps its name on purpose (see `V3`).
    public enum V2 {}

    /// Namespace of the frozen 4.0.0 `DailySettlement` (`DailySettlementV4.swift`). It was the 3.0.0 `VersionedSchema`; it is
    /// now a plain namespace.
    ///
    /// `V2` and `V3` keep their names because the two 4.0.0 classes, which wrote every 4.0.0 store, stay where they are and
    /// unchanged. SwiftData names an entity after the class's simple name, so the store's entities are `EngineStateRecord` and
    /// `DailySettlement` wherever the classes live, and the 4.1.0 and 5.0.0 classes (`V4_1`, `V5`) use the same simple names;
    /// but the nesting is part of each class's Swift identity (its qualified and runtime class names), and leaving the 4.0.0
    /// classes untouched means opening the 4.0.0 store on Roger's phone, to migrate it, never depends on SwiftData ignoring
    /// it. `SchemaV4Tests` pins the nesting. Do not move either class or rename either namespace.
    public enum V3 {}

    /// The 4.0.0 layout: eight tables. **Frozen**: it is the floor every store migrates from (see the history above).
    /// `SchemaV4Tests.layoutIsPinned` pins its version, entity names, columns and column types.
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

    /// The current layout, 5.0.0: the eight tables of 4.0.0, with the three array columns stored as explicit `Data`
    /// (`DailySettlement.contextLabelsPayload`, `EngineStateRecord.meanPayload` and `.covariancePayload`; `ArrayColumnCoding`).
    /// The six other models are the same classes as in V4. **Frozen** once a public build ships it: a layout change is a new
    /// version. `SchemaV5Tests` pins its layout, which has no array and no transformable attribute.
    public enum V5: VersionedSchema {
        public static var versionIdentifier: Schema.Version { .init(5, 0, 0) }
        public static var models: [any PersistentModel.Type] {
            [
                RawObservation.self,
                V5.EngineStateRecord.self,
                EventLogEntry.self,
                V5.DailySettlement.self,
                JournalTag.self,
                SceneSnapshotRecord.self,
                FocusSessionRecord.self,
                ExperimentUnitRecord.self,
            ]
        }
    }

    /// The migration plan: V4 → V4_1 → V5. It is attached to the app's container (`container(configuration:)`, pinned by
    /// `SchemaV5Tests`); SwiftData finds the store's version among `schemas` and runs the stages from there.
    ///
    /// 1. `V4 → V4_1`, lightweight: adds the three `Data` columns beside the arrays.
    /// 2. `V4_1 → V5`, custom: `willMigrate` copies each row's arrays into them (`V4_1.copyArraysIntoPayloads`), then the
    ///    stage's lightweight part drops the arrays. Why two steps, and why each is safe to interrupt: `V4_1`.
    ///
    /// Measured with the old multi-version plan (19 September 2026, Xcode 26.2 / macOS 15): once `schemas` lists more than
    /// one version, every adjacent pair needs an explicit stage. SwiftData does not infer a missing one; it fails in
    /// `ModelContainer(for:migrationPlan:configurations:)` with "Cannot use staged migration with an unknown coordinator
    /// model version." (`SwiftDataError.loadIssueModelContainer`).
    public enum MigrationPlan: SchemaMigrationPlan {
        public static var schemas: [any VersionedSchema.Type] { [V4.self, V4_1.self, V5.self] }
        public static var stages: [MigrationStage] {
            [
                .lightweight(fromVersion: V4.self, toVersion: V4_1.self),
                .custom(
                    fromVersion: V4_1.self, toVersion: V5.self,
                    willMigrate: { context in try V4_1.copyArraysIntoPayloads(in: context) },
                    didMigrate: nil
                ),
            ]
        }
    }

    /// 当前 schema。**永远指向最新版本**——落盘容器与内存容器都用它；
    /// `exportEnvelope()` 的 `schemaVersion` 取它的 `version.major`（R-15-3）。
    public static var schema: Schema { Schema(versionedSchema: V5.self) }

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

    /// 在任意落盘位置建容器（带 `MigrationPlan`）。生产路径与迁移测试共用。Before the container opens it runs the launch compaction
    /// (`VitalsStoreCompaction`) and the index step (`VitalsStoreIndexes`) on the file; neither can make it throw.
    public static func container(at storeURL: URL) throws -> ModelContainer {
        try container(configuration: configuration(at: storeURL))
    }

    /// widget 用的只读容器（承接清单第 10 条）。
    ///
    /// 打开前必须先比对 `storeURL` 同目录下的 schema 标记文件（`ReadOnlyVitalsStore.canOpen`）：
    /// 版本不等或标记缺失一律拒绝，抛 `VitalsSchemaError.needsMigrationByApp`——widget 显示
    /// "打开 Longroad 完成更新" 占位，不尝试打开这个容器。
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
        // A deletion asked for the file to be compacted ("Delete All Data", `VitalsStore.scheduleCompaction()`): do it now,
        // before this process opens the store. Bounded in time and never throws; on any failure the container opens as
        // before and the next launch tries again (`VitalsStoreCompaction`). The widget's read-only path never compacts.
        // Then the four indexes on the event log and the raw observations, on the same plain connection terms (D5, Roger,
        // 9 November 2026: "清理旧记录加索引"; `VitalsStoreIndexes`): once they exist this reads `sqlite_master` and writes
        // nothing; a new store is indexed on the next launch. Bounded in time, never throws, logged.
        if !configuration.isStoredInMemoryOnly {
            compactIfPending(storeURL: configuration.url)
            ensureIndexes(storeURL: configuration.url)
        }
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

    /// The launch step of `VitalsStoreCompaction`, with its log line. No marker = one file check, nothing logged.
    private static func compactIfPending(storeURL: URL) {
        guard let attempt = VitalsStoreCompaction.compactIfPending(storeURL: storeURL) else { return }
        let logger = Logger(subsystem: "com.longroad.app", category: "store")
        let outcome = String(describing: attempt.outcome)
        if attempt.outcome.isDone {
            logger.notice("Store compacted after a deletion: \(outcome, privacy: .public)")
        } else if attempt.stillPending {
            logger.error("Store compaction failed, next launch retries: \(outcome, privacy: .public)")
        } else {
            logger.error("Store compaction given up after repeated timeouts: \(outcome, privacy: .public)")
        }
    }

    /// The launch step of `VitalsStoreIndexes`, with its signpost and log line. Nothing is logged when the indexes were already
    /// there or wait for a new store's tables; a problem is logged as an error and the next launch tries again.
    private static func ensureIndexes(storeURL: URL) {
        let signposter = StorageSignposts.store
        let interval = signposter.beginInterval("indexes", id: signposter.makeSignpostID())
        let started = ProcessInfo.processInfo.systemUptime
        let outcome = VitalsStoreIndexes.ensure(storeURL: storeURL)
        let milliseconds = Int(((ProcessInfo.processInfo.systemUptime - started) * 1_000).rounded())
        signposter.endInterval("indexes", interval, "\(VitalsStoreIndexes.signpostLabel(outcome), privacy: .public)")
        let logger = Logger(subsystem: "com.longroad.app", category: "store")
        let created = outcome.created.joined(separator: ", ")
        if let problem = outcome.problem {
            let missing = outcome.missing.joined(separator: ", ")
            let detail = String(describing: problem)
            logger.error(
                "Store indexes: created [\(created, privacy: .public)], missing [\(missing, privacy: .public)] after \(milliseconds) ms: \(detail, privacy: .public); the next launch retries"
            )
        } else if !outcome.created.isEmpty {
            logger.notice("Store indexes created: \(created, privacy: .public) in \(milliseconds) ms")
        }
    }
}

/// `VitalsSchema.readOnlyContainer(at:)` 的错误。
public enum VitalsSchemaError: Error, Sendable, Equatable {
    /// schema 标记版本与当前 schema 不一致（或缺失）——widget 不能打开这个存储文件，
    /// 必须等主 app 打开一次完成迁移并重新写标记。
    case needsMigrationByApp
}
