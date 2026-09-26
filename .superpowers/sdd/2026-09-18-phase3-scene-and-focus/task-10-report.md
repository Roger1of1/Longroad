# Task 10 报告：Storage V3——结算扩列、SceneSnapshot、FocusSession 表、迁移、只读容器

日期 2026-09-19。分支 `main`。测试 1137/1137（原 1109，新增 28）；
`xcodebuild build -project DualVitals.xcodeproj -scheme DualVitals -destination 'platform=iOS Simulator,name=iPhone 17 Pro'` BUILD SUCCEEDED。
`Package.swift` 未改：Storage 的依赖仍是 `["VitalsCore"]`，没有因为要存 `SceneSnapshot`/`FocusSession` 而去 import 那两个包
（按契约以 `Data` JSON 或基本列存，Storage 不解它们）。

## 做了什么

- **R-15-1 同款嵌套**：新增 `DailySettlementV2.swift`（`VitalsSchema.V2.DailySettlement`，冻结 15 列，V1 与 V2 共用），
  `DailySettlement.swift` 改为 `VitalsSchema.V3.DailySettlement`（28 列 = 原 15 + 新 13：`ageDelta`/`ageDisplayDelta`/
  `ageIsCalibrating`/`ageLine`/`ageWeekIndex`/`statusAdjustmentYears`/`microlivesSleepComponent`/`microlivesStepsComponent`/
  `microlivesIsEvaluable`/`ladderPayload`/`hasSleepRecord`/`watchWornYesterday`/`ageEngineVersion`，全部有默认值），
  顶层 `DailySettlement` 别名指向它。`VitalsSchema.V1.models`/`V2.models` 同步改成引用 `V2.DailySettlement.self`
  （此前两者都指向"裸的顶层 DailySettlement"，现在那个名字是 V3 的 28 列类，必须显式切到冻结类，否则 V1/V2 的迁移测试
  会悄悄用错布局——这是本任务里最容易踩的坑，已用 `SchemaMigrationTests`/`SchemaMigrationV3Tests` 两组测试守住）。
- `VitalsSchema.V3`：`RawObservation`/`V2.EngineStateRecord`/`EventLogEntry`/`V3.DailySettlement`/`JournalTag`/
  `SceneSnapshotRecord`/`FocusSessionRecord`，`MigrationPlan.schemas = [V1, V2, V3]`，`stages` 加一段 V2→V3 轻量迁移；
  `schema` 指向 V3。`VitalsSchema.readOnlyContainer(at:)`：先 `ReadOnlyVitalsStore.canOpen(storeDirectory:)` 比对 schema
  标记，不等/缺失抛 `VitalsSchemaError.needsMigrationByApp`；相等才用 `allowsSave: false` 的配置打开，且不传
  `migrationPlan`。私有的 `container(configuration:)` 在磁盘容器建成后调用 `VitalsStoreLocation.writeSchemaMarker`
  （`try?`，写失败不影响容器创建）。
- `SceneSnapshotRecord`/`SceneSnapshotSnapshot`、`FocusSessionRecord`/`FocusSessionSnapshot`：新文件，字段逐字按简报。
  `VitalsStore` 新增 `saveSceneSnapshot`/`latestSceneSnapshot`/`keepSceneSnapshots(48)`、`upsertFocusSession`/
  `activeFocusSession`/`focusSessions(from:to:)`、`settlements(from:to:)`、`cycleIDs(withEventKind:)`；内部拆成
  `applySceneSnapshot`/`applyFocusSession`（按 generatedAt / sessionID 先查后写，不 save）+ 外层写方法（save 一次），
  与既有的 `applySettlement`/`upsertSettlement` 同一模式，`importEnvelope` 复用同一对内部方法。
- `ReadOnlyVitalsStore`（新 `@ModelActor`）：`init(container:)`（与宏合成的 `init(modelContainer:)` 并存）、
  `latestSceneSnapshot`/`activeFocusSession`/`latestSettlementFacts`（返回 `(isProvisional, needsReauth)`）、
  静态 `canOpen(storeDirectory:)`。
- `VitalsStoreLocation` 加 `schemaMarkerFileName`/`writeSchemaMarker`/`readSchemaMarker`（三段版本号存成
  `"major.minor.patch"` 文本，原子写；内容解不出三段抛 `corruptedSchemaMarker`，不当成缺失）。
- `ExportEnvelope` 加 `sceneSnapshots`（只导最近 48 行）/`focusSessions`（全量）两个数组；手写 `init(from:)`
  对这两个新键用 `decodeIfPresent(...) ?? []`，`encode(to:)` 沿用编译器合成（`Segment`/`Rhythm` 的同款先例）——
  黄金向量（旧 JSON 没有这两个键）仍然解得开。`exportEnvelope()`/`importEnvelope` 相应扩两张表，按
  generatedAt / sessionID 幂等；版本门槛沿用已有的 `schemaVersion > currentMajor` 判断，`currentMajor` 现在自动是 3。
- `needsReauth` 的来源（简报没写全，我定的，见"疑虑"第 1 条）：复用既有的 `EventLogEntry.degradedKind` +
  `recordDegradation` 机制，新增两个字符串常量 `EventLogEntry.whoopReauthKey`/`whoopReauthResolvedReason`；
  `latestSettlementFacts()` 取最近一条 `key == whoopReauthKey` 的事件，`reason` 不是"已清空"就算仍需要重新授权。

## 测试

新增 4 个文件（`SchemaMigrationV3Tests` 5、`SceneSnapshotStoreTests` 4、`FocusSessionStoreTests` 5、
`ReadOnlyStoreTests` 9）+ 既有文件补 3 条（`SettlementLookupTests` 的 `settlements(from:to:)`、`EventLogTests` 的
`cycleIDs(withEventKind:)`、`ImportTests` 的场景/会话导入幂等 + 裁剪 + rollback 不留半写），共 28 条，逐条对应简报测试清单。
`SchemaMigrationTests`（V1→V2）里两处硬编码"当前 schema 是 V2"的断言按当前生产 schema 已是 V3 改写，行为不变。

## 变异验证

1. `canOpen` 的 `==` 改 `>=`：`canOpenFalseWhenMarkerIsOlderThanCurrentSchema` 红（旧标记 2.0.0 配当前 schema
   3.0.0，错判为可以打开）——按简报操作数顺序特意写成 `VitalsSchema.schema.version >= marker`，调换顺序这条测不出来。
2. `saveSceneSnapshot` 去掉 `trimSceneSnapshots()`：`trimmedCountIsExactlyTheLimit` 红（53 行 ≠ 48）。
3.（顶层追加）`MigrationPlan.stages` 漏掉 V2→V3 那一段（`schemas` 仍是三段 `[V1,V2,V3]`）：**不是**静默自动迁移，
   而是 `ModelContainer(for:migrationPlan:configurations:)` 直接抛 `SwiftDataError.loadIssueModelContainer`
   （底层 Core Data："Cannot use staged migration with an unknown coordinator model version."）。这与 R-15
   记录的"两段式计划里 `stages` 为空也会被自动推断"不同——**三段式 `schemas`（[V1,V2,V3]）一旦中间缺一段
   `stages`，会直接建容器失败，不会静默兜底**。已把这条实测行为写进 `VitalsSchema.MigrationPlan.stages` 的注释。

三组验证后均已改回，`swift test --no-parallel` 回到 1137/1137。

## 疑虑与留给后续的

1. **`needsReauth` 的持久化没有上游任务钉死**：`WhoopSession.needsReauthorization` 是主 app 进程内存状态，widget
   进程读不到，只能读 Storage。简报只给了 `ReadOnlyVitalsStore.latestSettlementFacts()` 的签名，没定它的数据来源。
   我选了复用现成的 `degraded` 事件机制（新增两个字符串常量），而不是新开一张表或再加一个 App Group UserDefaults
   标志——事件表本来就是"追加写、按最近一条决定当前状态"的既有约定（`degradedKind` 已经是这个模式）。**Task 11/12
   若要写这个标志，请调用 `store.recordDegradation(cycleID:key: EventLogEntry.whoopReauthKey, reason:, at:)`；
   解除时再调用一次、`reason` 传 `EventLogEntry.whoopReauthResolvedReason`。** 如果 Task 12 觉得这个设计不合适
   （比如想要更强的"当前值"语义），这两个常量与 `latestNeedsReauthorization()` 私有方法都在 `ReadOnlyVitalsStore.swift`
   一处，改起来影响面很小。
2. **`readOnlyContainer`/`writeSchemaMarker` 没有实机验证**：`swift test`（macOS）与 xcodebuild（iOS 模拟器编译）
   都过，但"widget extension 进程实际打开这个只读容器"没有在真机/模拟器跑一遍——按阶段 3 计划，widget target 的
   timeline provider 要到 Task 14 才接线，届时会是第一次真正跑通这条路径，若有意外行为归 Task 14 的实机清单。
3. **`focusSessions(from:to:)`/`settlements(from:to:)` 按 `start`/`settledAt` 落在区间内**，不是按"结算所属周期"或
   "会话跨越区间"，与现有 `cycles(from:to:)` 等同款查询保持一致的语义；Task 11 若要按结算所属周期取区间需要另一个方法。
4. `ExportEnvelope.SceneSnapshot`/`.FocusSession` 两个新表结构与 Snapshot 值类型逐字段同构，但没有为它们单独定义
   `Codable` 编解码策略验证（沿用 envelope 顶层的 `.secondsSince1970`/`.base64`/非有限 Double 策略）；这两张表目前
   不会写入非有限 Double，暂不是风险点。

## 提交

`feat(storage): Storage V3——结算扩年龄与微生命列、SceneSnapshot 与 FocusSession 表、V2→V3 迁移、widget 只读路径与 schema 标记`
