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
    public static let engineVersion = "1.0.0"

    public enum V1: VersionedSchema {
        public static var versionIdentifier: Schema.Version { .init(1, 0, 0) }
        public static var models: [any PersistentModel.Type] {
            [
                RawObservation.self,
                EngineStateRecord.self,
                EventLogEntry.self,
                DailySettlement.self,
                JournalTag.self,
            ]
        }
    }

    public enum MigrationPlan: SchemaMigrationPlan {
        public static var schemas: [any VersionedSchema.Type] { [V1.self] }
        public static var stages: [MigrationStage] { [] }
    }

    public static var schema: Schema { Schema(versionedSchema: V1.self) }

    public static func configuration(inMemory: Bool) throws -> ModelConfiguration {
        if inMemory {
            return ModelConfiguration(
                schema: schema, isStoredInMemoryOnly: true, cloudKitDatabase: .none
            )
        }
        let containerURL = try VitalsStoreLocation.appGroupContainerURL(identifier: appGroupIdentifier)
        let storeURL = try VitalsStoreLocation.prepareStoreDirectory(inContainer: containerURL)
        return ModelConfiguration(
            schema: schema,
            url: storeURL,
            cloudKitDatabase: .none
        )
    }

    /// 建容器。
    ///
    /// 迁移只允许主 app 进程执行 —— widget 与主 app 同时跑迁移会有竞态。
    /// 阶段 1 只有 V1 一个版本、`stages` 为空，实际不会发生迁移，因此暂不需要开关；
    /// 等真的加 V2 时再引入「widget 只读、不迁移」的路径。
    public static func container(inMemory: Bool) throws -> ModelContainer {
        try ModelContainer(
            for: schema,
            migrationPlan: MigrationPlan.self,
            configurations: [try configuration(inMemory: inMemory)]
        )
    }
}
