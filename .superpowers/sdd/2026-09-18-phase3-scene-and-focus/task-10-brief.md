## Task 10：Storage V3——结算扩列、SceneSnapshot、FocusSession 表、迁移、只读容器

**目标**：`DailySettlement` 增加年龄与微生命列，新增 `SceneSnapshotRecord` 与 `FocusSessionRecord`，V2 → V3 轻量迁移沿用 R-15-1 嵌套版本类，widget 的只读打开路径先比对 schema 版本。

**Files**
- `Sources/Storage/VitalsSchema.swift`（V3、MigrationPlan、`readOnlyContainer`）、`DailySettlementV2.swift`（新：冻结 `V2.DailySettlement`）、`DailySettlement.swift`（改为 `V3.DailySettlement` + 顶层别名）、`SceneSnapshotRecord.swift`、`FocusSessionRecord.swift`、`IngestOutcome.swift`（`DailySettlementSnapshot` 扩）、`SceneSnapshotSnapshot.swift`、`FocusSessionSnapshot.swift`、`VitalsStore.swift`（新方法）、`ReadOnlyVitalsStore.swift`、`VitalsStoreLocation.swift`（schema 标记）、`VitalsExport.swift`/`VitalsImport.swift`（schemaVersion 3、两张新表）
- `Tests/StorageTests/SchemaMigrationV3Tests.swift`、`SceneSnapshotStoreTests.swift`、`FocusSessionStoreTests.swift`、`ReadOnlyStoreTests.swift`

**Interfaces**

Consumes：`VitalsSchema.V2`、`MigrationPlan`、`VitalsStore`、`DailySettlementSnapshot`、`ExportEnvelope`、`importEnvelope`（阶段 2）；`VitalsStoreLocation`。

Produces：
```swift
extension VitalsSchema {
    public enum V3: VersionedSchema { /* RawObservation, V2.EngineStateRecord, EventLogEntry, V3.DailySettlement, JournalTag, SceneSnapshotRecord, FocusSessionRecord */ }
    // MigrationPlan.schemas = [V1, V2, V3]；stages 加 .lightweight(V2 → V3)
    public static func readOnlyContainer(at storeURL: URL) throws -> ModelContainer   // allowsSave false；不传 migrationPlan；调用前必须 schemaMarker 一致
}
public typealias DailySettlement = VitalsSchema.V3.DailySettlement   // 新列（全部有默认值）：
//   ageDelta: Double = 0, ageDisplayDelta: Int? = nil, ageIsCalibrating: Bool = true, ageLine: String = "校准中",
//   ageWeekIndex: Int = 0, statusAdjustmentYears: Double = 0,
//   microlivesSleepComponent: Double = 0, microlivesStepsComponent: Double = 0, microlivesIsEvaluable: Bool = true,
//   ladderPayload: Data = Data(), hasSleepRecord: Bool = false, watchWornYesterday: Bool = false, ageEngineVersion: String = ""
public struct DailySettlementSnapshot { /* 原 15 字段 + 上述 13 个 */ }
@Model public final class SceneSnapshotRecord { cycleID: String = ""; generatedAt: Date; reason: String = ""; payload: Data = Data() }   // payload = SceneSnapshot JSON
@Model public final class FocusSessionRecord { sessionID: String = ""; kind: String = ""; start: Date; end: Date?; endReason: String?; statusTier: Int?; readingMinutes: Int = 0; walkingMinutes: Int = 0; segmentsPayload: Data = Data(); costPayload: Data?; selfRating: Int?; experimentArm: String?; hrCoverage: Double = 0 }
public struct SceneSnapshotSnapshot: Sendable, Equatable { cycleID: String; generatedAt: Date; reason: String; payload: Data }
public struct FocusSessionSnapshot: Sendable, Equatable, Codable { /* 与 FocusSessionRecord 逐字段 */ }
extension VitalsStore {
    public func saveSceneSnapshot(_ snapshot: SceneSnapshotSnapshot) throws            // 追加一行；保留最近 keepSceneSnapshots 行，其余删除
    public func latestSceneSnapshot() throws -> SceneSnapshotSnapshot?
    public func upsertFocusSession(_ session: FocusSessionSnapshot) throws           // 按 sessionID
    public func activeFocusSession() throws -> FocusSessionSnapshot?                  // end == nil 且 start 最新
    public func focusSessions(from: Date, to: Date) throws -> [FocusSessionSnapshot]
    public func settlements(from: Date, to: Date) throws -> [DailySettlementSnapshot]   // 按 settledAt，供 28 天均值与周更输入
    public func cycleIDs(withEventKind kind: String) throws -> Set<String>           // Task 11 导入去重
    public static let keepSceneSnapshots = 48
}
public actor ReadOnlyVitalsStore {                                                     // widget 用；@ModelActor，只有读
    public init(container: ModelContainer)
    public func latestSceneSnapshot() throws -> SceneSnapshotSnapshot?
    public func activeFocusSession() throws -> FocusSessionSnapshot?
    public func latestSettlementFacts() throws -> (isProvisional: Bool, needsReauth: Bool)?   // 字幕系统句的两项
}
extension VitalsStoreLocation {
    public static let schemaMarkerFileName = "schema-version"
    public static func writeSchemaMarker(inStoreDirectory: URL, version: Schema.Version) throws
    public static func readSchemaMarker(inStoreDirectory: URL) throws -> Schema.Version?
}
```

**核心规则**
- R-15-1：`DailySettlement` 布局变了 → V1、V2 列冻结的 `V2.DailySettlement`（现有类原样搬进嵌套、不改列），V3 列 `V3.DailySettlement`；其余共用类不动。真实迁移测试：V2 落盘 → V3 打开 → 旧行在且新列为默认值。
- **只读路径（承接第 10 条）**：主 app 每次成功建容器后 `writeSchemaMarker(version: VitalsSchema.schema.version)`；widget 打开前 `readSchemaMarker`，与 `VitalsSchema.schema.version` **不等或缺失 → 不打开容器**，显示"打开 DualVitals 完成更新"占位。原因（实测，承接清单第 10 条）：SwiftData 在不传计划时仍会自动推断轻量迁移，widget 进程一旦打开就会迁移；标记文件是唯一可靠的前置比对。`readOnlyContainer` 的 `ModelConfiguration(allowsSave: false)` 是第二道防线。
- 导出 `schemaVersion = 3`，新增 `sceneSnapshots`（只导最近 48 行）与 `focusSessions`；导入按 sessionID / generatedAt 幂等；导入器拒绝 >3。
- 所有写方法内部 `modelContext.save()`（规格 10.6"写后必 save 再 reload"）。

**测试清单**
- `V2 落盘后以 V3 打开，旧结算行在且新列为默认值` —。
- `MigrationPlan 声明 V2→V3 且容器挂着它` —。
- `结算快照 28 字段往返` —。
- `场景快照追加并只保留 48 行` —。
- `最新场景快照按 generatedAt` —。
- `会话按 sessionID upsert、活跃会话取 end 为 nil 的最新` —。
- `settlements(from:to:) 按 settledAt 升序` —。
- `cycleIDs(withEventKind:) 去重` —。
- `schema 标记写读往返、缺失为 nil` —。
- `标记不一致时 ReadOnly 路径拒绝打开` — 辅助函数 `ReadOnlyVitalsStore.canOpen(storeDirectory:)`。
- `只读容器 allowsSave 为 false 且插入抛错` —。
- `导出含两张新表且 schemaVersion 3；导入幂等；拒绝版本 4` —。
- `导入后 rollback 分支不留半写` — 承接第三节 importEnvelope 顺带补。

**变异验证**
1. 把 `canOpen` 的相等比较改成 `>=` → "标记不一致拒绝"红（用旧标记 2.0.0 与新 schema）。
2. 把 `saveSceneSnapshot` 的裁剪去掉 → "只保留 48 行"红。

**提交信息**：`feat(storage): Storage V3——结算扩年龄与微生命列、SceneSnapshot 与 FocusSession 表、V2→V3 迁移、widget 只读路径与 schema 标记`

---

