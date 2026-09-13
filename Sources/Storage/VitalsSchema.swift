import Foundation
import SwiftData

/// Schema 与容器工厂。
///
/// 从第一版就用 App Group 容器：事后再加会让 SwiftData 静默换存储路径，
/// 旧数据看起来"消失"。CloudKit 必须关闭 —— App Store 5.1.3(ii)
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

    public static func configuration(inMemory: Bool) -> ModelConfiguration {
        if inMemory {
            return ModelConfiguration(
                schema: schema, isStoredInMemoryOnly: true, cloudKitDatabase: .none
            )
        }
        return ModelConfiguration(
            schema: schema,
            isStoredInMemoryOnly: false,
            groupContainer: .identifier(appGroupIdentifier),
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
            configurations: [configuration(inMemory: inMemory)]
        )
    }
}
