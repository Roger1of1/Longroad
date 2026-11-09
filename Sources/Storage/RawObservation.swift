import Foundation
import SwiftData

/// 观测的种类。用字符串而非枚举存，避免 schema 迁移时的枚举值变更问题。
public enum ObservationKind: String, Sendable, CaseIterable {
    case cycle
    case sleep
    case recovery
    /// Phase 1's generic workout (`WorkoutRecord`). No production build ever wrote it, and its only writer, the test-only
    /// `VitalsStore.ingest(workout:)`, was removed on 27 October 2026. The case stays: the backup import writes `kind`
    /// verbatim (R-18-1), so a backup can carry a `workout` row, and the WHOOP purge (`whoopPurgedObservationKinds`) and
    /// lr-inspect's per-kind counts must still name it.
    /// WHOOP 锻炼走 `whoopWorkout`（有 `updated_at`、字段全）；Apple 锻炼不落库，用时经 HealthKit 现查。
    case workout
    /// WHOOP API v2 的锻炼（`WhoopWorkoutRecord`，阶段 4 收口）：`externalID` = WHOOP 的 workout id（UUID），`observedAt` = 开始时刻，
    /// 版本戳 = `updated_at`。按 kind 存 JSON，加这一种不升 schema 版本。
    case whoopWorkout
    /// Apple 白天聚合（`AppleDailyRecord`：步数、步速、VO2 max、站立时长、心率桶数）。
    /// 阶段 1 叫 `healthDaily`，从未写入过一行，阶段 2 落地时改名对齐类型名。
    case appleDaily
    /// Apple Watch 的一夜（`AppleNightRecord`，阶段 7 车道 I）：`externalID` = `aw-<夜锚点日>`，`observedAt` = 主睡眠入睡，
    /// 版本戳 = 内容变了的那次读取时刻（HealthKit 没有 `updated_at`，同 `appleDaily` 先比内容）。按 kind 存 JSON，不升 schema 版本。
    case appleNight
}

/// 第一层：原样保存的观测。
///
/// 保留原始 JSON 是"从原始观测重放到任意日期"的前提 —— 检测器校准与
/// 实验事后分析都依赖它。引擎版本升级后可以整段重放而不必重新拉网络。
///
/// **Frozen** (9 November 2026): this is the class that wrote every 4.0.0 and 5.0.0 store, listed in `VitalsSchema.V4` and `V5`.
/// Schema 6.0.0 has its own class, `VitalsSchema.V6.RawObservation` (with indexes), which code names as `RawObservationRecord`.
/// This one stays top level and unchanged (see `EventLogEntry`).
@Model
public final class RawObservation {
    public var kind: String = ""
    /// WHOOP 的 cycle_id / sleep_id / workout_id，或 HealthKit 的日期键。
    public var externalID: String = ""
    public var payload: Data = Data()
    /// 这条观测描述的时刻（周期开始、睡眠开始等）。
    public var observedAt: Date = Date(timeIntervalSince1970: 0)
    /// 我们把它拉下来的时刻。
    public var fetchedAt: Date = Date(timeIntervalSince1970: 0)
    /// 来源系统标记的最后修改时刻。变化即触发重放。
    public var sourceUpdatedAt: Date = Date(timeIntervalSince1970: 0)

    public init(
        kind: String = "", externalID: String = "", payload: Data = Data(),
        observedAt: Date = Date(timeIntervalSince1970: 0),
        fetchedAt: Date = Date(timeIntervalSince1970: 0),
        sourceUpdatedAt: Date = Date(timeIntervalSince1970: 0)
    ) {
        self.kind = kind
        self.externalID = externalID
        self.payload = payload
        self.observedAt = observedAt
        self.fetchedAt = fetchedAt
        self.sourceUpdatedAt = sourceUpdatedAt
    }
}
