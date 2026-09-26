## Task 8：实验数据通路——Storage V4、每对节奏的会话、单元入库、自评归属、迟到心率补填

**目标**：规格 9.2「逐段入库」与 13「随机化日志：每个单位恰好一条」。会话开始时把计划的单元写库；结束填有效时长、段心率、走动步数；自评按归属写进单元；手表心率迟到（规格 18 实测项）时 48 小时内补填。

**Files**
- Storage：`ExperimentUnitRecord.swift`（新）、`ExperimentUnitSnapshot.swift`（新）、`VitalsSchema.swift`（V4 + `.lightweight(V3 → V4)`）、`VitalsStore.swift`、`VitalsStoreLocation.swift`（标记 4.0.0）、`ReadOnlyVitalsStore.swift`（认 V4）、`VitalsExport.swift` / `VitalsImport.swift` / `ExportEnvelope.swift`（`experimentUnits`，decodeIfPresent）
- FocusSession：`FocusEvent.swift`、`FocusSessionMachine.swift`、`FocusSessionState.swift`、`FocusSession.swift`（3.2.0）
- AppCore：`ExperimentUnitService.swift`（新）、`ExperimentContextBuilder.swift`（新）、`FocusSessionService.swift`、`NotificationPlan.swift`、`FocusSessionRecordMapper.swift`、`TriggerHub.swift`（结算后调补填）、`AppPreferences.swift`（`experimentEnabled`）
- `Package.swift`（AppCore 依赖 Experiment）

**Interfaces**

Consumes：Task 7 全部；`VitalsStore.{upsertFocusSession, activeFocusSession, focusSessions(from:to:), events(kind:from:to:)}`、`HealthKitSource.{heartRateBuckets(...), intradayBuckets(...)}`、`HeartRateBaselineResolver.resolve(...)`、`EngineSeed`、`AppPreferences.{rhythmOverrides, selfRatingEnabled}`、`EngineService` 的 `engineRun` 事件（`DailyEngineOutput.{acuteIsYellow, labels}`）、Task 3 `HolidayCalendar`。

Produces：
```swift
// Storage（不 import Experiment：payload 是不透明 JSON）
@Model public final class ExperimentUnitRecord {
    public var unitID: String = ""
    public var sessionID: String = ""
    public var readingIndex: Int = 0
    public var cycleID: String = ""
    public var plannedStart: Date = Date(timeIntervalSince1970: 0)
    public var payload: Data = Data()             // ExperimentUnit 的 JSON，只经 ExperimentCodec
    public var updatedAt: Date = Date(timeIntervalSince1970: 0)
}
public struct ExperimentUnitSnapshot: Sendable, Equatable, Codable { unitID, sessionID, readingIndex, cycleID, plannedStart, payload, updatedAt }
extension VitalsStore {
    public func upsertExperimentUnits(_ units: [ExperimentUnitSnapshot]) throws        // 按 unitID 先查后写，一次 save
    public func experimentUnits(from: Date, to: Date) throws -> [ExperimentUnitSnapshot]   // plannedStart 升序
    public func experimentUnits(sessionID: String) throws -> [ExperimentUnitSnapshot]
}
extension VitalsSchema { public enum V4: VersionedSchema }   // V3 全部 + ExperimentUnitRecord；schema 指向 V4

// FocusSession
FocusEvent.start(kind: FocusKind, at: Date, statusTier: StatusTier?, rhythms: [Rhythm], id: UUID, experimentTag: String?)   // 替换单一 rhythm；FocusEvent 不落库
FocusSessionMachine.start(kind:at:statusTier:rhythms:id:experimentTag:) -> FocusSessionState
extension FocusSessionState {
    /// 由 plannedSegments 反推的每对节奏（截断段按预排值）；`rhythm` 保留 = pairRhythms[0]；`experimentArm` = experimentTag。
    public var pairRhythms: [Rhythm] { get }
}

// AppCore
public protocol ExperimentPlanning: Sendable {
    func plan(sessionID: UUID, start: Date, kind: FocusKind, tier: StatusTier?, explicitRhythm: Rhythm?) async -> SessionPlan
    func sessionEnded(_ state: FocusSessionState) async
    func sessionRated(_ state: FocusSessionState, rating: SelfRating, at: Date) async
}
public actor ExperimentUnitService: ExperimentPlanning {
    public init(store: VitalsStore, health: HealthKitSource, seed: UInt64, defaults: SharedDefaults,
                lifecycle: @escaping @Sendable () -> [ExperimentFactor: FactorMode],
                holidays: @escaping @Sendable () -> HolidayCalendar, now: @escaping @Sendable () -> Date)
    /// 给以后「起身时一键自评」的 UI：写读段 k 的自评（首击为准，不覆盖已有自评）。
    public func segmentRated(sessionID: UUID, readingIndex: Int, rating: SelfRating, at: Date) async
    /// 结束 ≤ 48 h 且心率覆盖 < 60% 的单元重拉心率桶；覆盖升到 ≥ 60% 即写入并定稿；超过 48 h 以当时值定稿。
    public func fillLateOutcomes() async
}
public enum ExperimentContextBuilder {
    public static func context(kind: FocusKind, tier: StatusTier?, explicitRhythm: Rhythm?, preferences: AppPreferences,
                               latestOutput: DailyEngineOutput?, cycleID: String, seed: UInt64,
                               factorModes: [ExperimentFactor: FactorMode], isRestDay: Bool?) -> ExperimentContext
}
extension AppPreferences { public var experimentEnabled: Bool }   // decodeIfPresent → true
extension FocusSessionService { /* init 末尾加 */ planner: (any ExperimentPlanning)? = nil }
```

**规则**
- `FocusSessionService.performStart`：`planner` 非 nil → `plan(...)` 得到 `rhythms` 与 `experimentTag`，写单元后再归约 `.start`；nil → `[rhythm ?? rhythmForTier(tier)]`，与 3.1.0 逐位相同。
- 结束（`end` 与超时 / 运动收尾各路径）→ `sessionEnded`：每个单元的 `effectiveMinutes`、`truncatedByTimeout`、`SegmentHeartRate.outcome`（HR_base 用 `HeartRateBaselineResolver`，不可得则心率结局留空）、前一走动段的步数与采纳（步数 ≥ 80 × 分钟）。
- 自评（`rate`）→ `sessionRated`：`RatingAttribution` 归属，写 `rating / ratingAt / ratingDelayMinutes / ratingSource = .sessionEnd`。`selfRatingEnabled == false` 时没有自评，实验只剩心率与远端结局（方法页写明）。
- `NotificationPlan` 的走动通知正文改用**该走动段自己的分钟数**。
- 迟到补填由 `TriggerHub` 在每次结算成功后调用。
- 导出 / 导入带上单元表；顺手补 `importEnvelope` 的 rollback 分支测试（承接清单第三节）。

**测试清单**
- `V3 → V4 轻量迁移保留全部旧行并新增空表`
- `upsert 按 unitID 幂等`
- `按 plannedStart 区间查询升序`
- `导出导入往返含 experimentUnits；旧导出无该键解出空表`
- `importEnvelope 中途失败回滚，库不变`
- `schema 标记 4.0.0；只读容器认 V4`
- `start 收每对节奏，段表逐对不同`
- `pairRhythms 从段表反推；重启恢复后不变`
- `只给一个节奏时 3.2.0 与 3.1.0 逐位相同`
- `走动通知正文用该段自己的分钟数`
- `开始读书会话按计划写单元：单元数 = 预排读段数，每个读段恰好一条`（规格 13）
- `显式节奏开始：不随机化、单元 skipReason = explicitRhythm`
- `急性候选日：单元 skipReason = acuteCandidate、节奏为表值`
- `结束填有效时长与段心率；覆盖不足留待补填`
- `会话自评归属到结束所在读段`
- `分段自评写对应单元且不覆盖已有自评`
- `迟到补填：48 h 内覆盖升到 ≥ 60% 写入；超过 48 h 定稿不再动`
- `走动段步数与采纳标志`
- `planner 为 nil 时会话行为与 3.1.0 相同`（AppCore 回归）

**变异验证**
1. upsert 按 sessionID 查 → 「按 unitID 幂等」红。
2. 归属在走动段结束时不退回前一读段 → 「会话自评归属」红。

**提交信息**：`feat(experiment): 实验数据通路——Storage V4 单元表、会话按每对节奏预排、开始写单元、结束填段结局、自评归属与 48 小时心率补填`

---

